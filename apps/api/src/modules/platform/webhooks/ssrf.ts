import { lookup as dnsLookup, type LookupAddress } from 'node:dns';
import http from 'node:http';
import https from 'node:https';
import { isIP } from 'node:net';

/**
 * SSRF defences for outbound webhook calls.
 *
 * - Only http(s) URLs without credentials; https only in production.
 * - At delivery time the host is resolved and EVERY returned address is
 *   checked against private, loopback, link-local, CGNAT, multicast,
 *   reserved and documentation ranges (IPv4 and IPv6, including
 *   IPv4-mapped/NAT64 forms). One bad address fails the call.
 * - The connection is pinned to an address that passed the check (via the
 *   socket `lookup` hook), so DNS rebinding between check and connect cannot
 *   redirect it. Redirects are never followed.
 */

type Cidr4 = [number, number];

const BLOCKED_V4: Array<[string, number]> = [
  ['0.0.0.0', 8], // "this" network
  ['10.0.0.0', 8], // private
  ['100.64.0.0', 10], // CGNAT
  ['127.0.0.0', 8], // loopback
  ['169.254.0.0', 16], // link-local (cloud metadata lives here)
  ['172.16.0.0', 12], // private
  ['192.0.0.0', 24], // IETF protocol assignments
  ['192.0.2.0', 24], // TEST-NET-1
  ['192.88.99.0', 24], // 6to4 relay anycast
  ['192.168.0.0', 16], // private
  ['198.18.0.0', 15], // benchmarking
  ['198.51.100.0', 24], // TEST-NET-2
  ['203.0.113.0', 24], // TEST-NET-3
  ['224.0.0.0', 4], // multicast
  ['240.0.0.0', 4], // reserved + broadcast
];

function v4ToInt(ip: string): number {
  return ip.split('.').reduce((acc, part) => (acc << 8) + Number(part), 0) >>> 0;
}

const BLOCKED_V4_RANGES: Cidr4[] = BLOCKED_V4.map(([base, bits]) => {
  const mask = bits === 0 ? 0 : (0xffffffff << (32 - bits)) >>> 0;
  return [(v4ToInt(base) & mask) >>> 0, mask];
});

function isBlockedV4(ip: string): boolean {
  const n = v4ToInt(ip);
  return BLOCKED_V4_RANGES.some(([base, mask]) => ((n & mask) >>> 0) === base);
}

/** Expands an IPv6 address to 8 16-bit groups (handles `::` and a dotted IPv4 tail). */
export function expandV6(ip: string): number[] | null {
  let addr = ip.toLowerCase();
  const zone = addr.indexOf('%');
  if (zone >= 0) addr = addr.slice(0, zone);
  const lastColon = addr.lastIndexOf(':');
  const tailPart = addr.slice(lastColon + 1);
  if (tailPart.includes('.')) {
    if (isIP(tailPart) !== 4) return null;
    const n = v4ToInt(tailPart);
    addr = `${addr.slice(0, lastColon + 1)}${((n >>> 16) & 0xffff).toString(16)}:${(n & 0xffff).toString(16)}`;
  }
  const halves = addr.split('::');
  if (halves.length > 2) return null;
  const parse = (s: string) => (s ? s.split(':').map((g) => (/^[0-9a-f]{1,4}$/.test(g) ? parseInt(g, 16) : NaN)) : []);
  const head = parse(halves[0]);
  const rest = halves.length === 2 ? parse(halves[1]) : [];
  const fill = 8 - head.length - rest.length;
  if (halves.length === 1 ? fill !== 0 : fill < 1) return null;
  const groups = [...head, ...Array(halves.length === 2 ? fill : 0).fill(0), ...rest];
  if (groups.length !== 8 || groups.some((g) => Number.isNaN(g))) return null;
  return groups;
}

function isBlockedV6(ip: string): boolean {
  const g = expandV6(ip);
  if (!g) return true; // unparseable → refuse
  const embeddedV4 = () => `${g[6] >> 8}.${g[6] & 0xff}.${g[7] >> 8}.${g[7] & 0xff}`;
  if (g.every((x) => x === 0)) return true; // ::
  if (g.slice(0, 7).every((x) => x === 0) && g[7] === 1) return true; // ::1
  // IPv4-mapped ::ffff:a.b.c.d and IPv4-compatible ::a.b.c.d
  if (g.slice(0, 5).every((x) => x === 0) && (g[5] === 0xffff || g[5] === 0)) return isBlockedV4(embeddedV4());
  // NAT64 64:ff9b::/96
  if (g[0] === 0x64 && g[1] === 0xff9b && g.slice(2, 6).every((x) => x === 0)) return isBlockedV4(embeddedV4());
  if ((g[0] & 0xfe00) === 0xfc00) return true; // fc00::/7 unique local
  if ((g[0] & 0xffc0) === 0xfe80) return true; // fe80::/10 link-local
  if ((g[0] & 0xffc0) === 0xfec0) return true; // fec0::/10 site-local (deprecated)
  if ((g[0] & 0xff00) === 0xff00) return true; // multicast
  if (g[0] === 0x2001 && g[1] === 0x0db8) return true; // documentation
  if (g[0] === 0x0100 && g.slice(1, 4).every((x) => x === 0)) return true; // discard-only 100::/64
  if (g[0] === 0x2002) return isBlockedV4(`${g[1] >> 8}.${g[1] & 0xff}.${g[2] >> 8}.${g[2] & 0xff}`); // 6to4 embeds v4
  if (g[0] === 0x2001 && g[1] === 0) return true; // Teredo
  return false;
}

/** True for any address a webhook must never reach. */
export function isBlockedAddress(ip: string): boolean {
  const family = isIP(ip);
  if (family === 4) return isBlockedV4(ip);
  if (family === 6) return isBlockedV6(ip);
  return true;
}

export class WebhookTargetError extends Error {}

export interface TargetPolicy {
  /** Require https (production). */
  httpsOnly: boolean;
  /** Dev/test escape hatch: skip the address checks. Never set in production. */
  allowPrivate: boolean;
}

/** Static checks on the URL itself (at creation and again before each delivery). */
export function validateTargetUrl(raw: string, policy: TargetPolicy): URL {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    throw new WebhookTargetError('URL must be absolute');
  }
  if (url.protocol !== 'https:' && url.protocol !== 'http:') throw new WebhookTargetError('URL must use https');
  if (policy.httpsOnly && url.protocol !== 'https:') throw new WebhookTargetError('URL must use https');
  if (url.username || url.password) throw new WebhookTargetError('URL must not contain credentials');
  const host = url.hostname.replace(/^\[|\]$/g, '');
  if (!host) throw new WebhookTargetError('URL needs a host');
  if (!policy.allowPrivate) {
    if (isIP(host) && isBlockedAddress(host)) throw new WebhookTargetError('URL points at a private or reserved address');
    if (/^localhost$|\.localhost$|\.local$|\.internal$/i.test(host)) throw new WebhookTargetError('URL points at an internal host name');
  }
  return url;
}

type LookupFn = (hostname: string, options: { all: true }, cb: (err: NodeJS.ErrnoException | null, addresses: LookupAddress[]) => void) => void;

/**
 * A socket `lookup` that resolves every address, refuses the connection if
 * any of them is blocked, and pins the socket to the first one.
 */
export function guardedLookup(policy: TargetPolicy, resolver: LookupFn = dnsLookup as unknown as LookupFn) {
  return (
    hostname: string,
    options: unknown,
    callback: (err: NodeJS.ErrnoException | null, address: string | LookupAddress[], family?: number) => void,
  ): void => {
    const wantsAll = typeof options === 'object' && options !== null && (options as { all?: boolean }).all === true;
    resolver(hostname, { all: true }, (err, addresses) => {
      if (err) return callback(err, '', 0);
      if (!addresses?.length) return callback(Object.assign(new Error(`No addresses for ${hostname}`), { code: 'ENOTFOUND' }), '', 0);
      if (!policy.allowPrivate) {
        const bad = addresses.find((a) => isBlockedAddress(a.address));
        if (bad) {
          return callback(
            Object.assign(new WebhookTargetError(`${hostname} resolves to a blocked address (${bad.address})`), { code: 'EBLOCKED' }),
            '',
            0,
          );
        }
      }
      const first = addresses[0];
      if (wantsAll) return callback(null, [first]);
      callback(null, first.address, first.family);
    });
  };
}

/** Resolves and checks a host without connecting (used to fail fast at creation). */
export function assertHostAllowed(hostname: string, policy: TargetPolicy, resolver?: LookupFn): Promise<void> {
  return new Promise((ok, fail) => {
    guardedLookup(policy, resolver)(hostname, { all: true }, (err) => (err ? fail(err) : ok()));
  });
}

export interface OutboundResponse {
  statusCode: number;
  body: string;
  latencyMs: number;
}

/**
 * POSTs `body` with SSRF guards, a hard timeout, no redirects, and at most
 * `maxResponseBytes` of the response kept.
 */
export function guardedPost(
  target: string,
  body: string,
  headers: Record<string, string>,
  options: { policy: TargetPolicy; timeoutMs: number; maxResponseBytes?: number },
): Promise<OutboundResponse> {
  const url = validateTargetUrl(target, options.policy);
  const started = Date.now();
  const transport = url.protocol === 'https:' ? https : http;
  const limit = options.maxResponseBytes ?? 2048;
  return new Promise((resolve, reject) => {
    const req = transport.request(
      url,
      {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'content-length': Buffer.byteLength(body).toString(), ...headers },
        lookup: guardedLookup(options.policy) as never,
        timeout: options.timeoutMs,
        // A fresh connection per delivery: pinned addresses must not leak across hosts via a pool.
        agent: false,
      },
      (res) => {
        const chunks: Buffer[] = [];
        let size = 0;
        res.on('data', (chunk: Buffer) => {
          if (size < limit) chunks.push(chunk.subarray(0, limit - size));
          size += chunk.length;
          if (size > 64 * 1024) res.destroy(); // never read unbounded bodies
        });
        const finish = () =>
          resolve({ statusCode: res.statusCode ?? 0, body: Buffer.concat(chunks).toString('utf8').slice(0, limit), latencyMs: Date.now() - started });
        res.on('end', finish);
        res.on('close', finish);
        res.on('error', finish);
      },
    );
    const deadline = setTimeout(() => req.destroy(new Error(`Timed out after ${options.timeoutMs}ms`)), options.timeoutMs);
    req.on('timeout', () => req.destroy(new Error(`Timed out after ${options.timeoutMs}ms`)));
    req.on('error', (err) => {
      clearTimeout(deadline);
      reject(err);
    });
    req.on('close', () => clearTimeout(deadline));
    req.end(body);
  });
}
