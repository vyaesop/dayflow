import { isIPv4, isIPv6 } from 'node:net';

/**
 * IPv4/IPv6 CIDR parsing and matching for account IP allowlists.
 * IPv4-mapped IPv6 addresses (`::ffff:10.0.0.1`, what a dual-stack socket
 * reports for IPv4 clients) are treated as their IPv4 address, so an IPv4
 * rule matches them.
 */

export interface ParsedIp {
  version: 4 | 6;
  value: bigint;
}

export interface Cidr {
  version: 4 | 6;
  network: bigint;
  prefix: number;
}

export function normalizeIp(raw: string | undefined | null): string | null {
  if (!raw) return null;
  let ip = raw.trim();
  // Strip a zone id (fe80::1%eth0) and brackets.
  ip = ip.replace(/^\[|\]$/g, '').replace(/%.*$/, '');
  const mapped = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/i.exec(ip);
  if (mapped) ip = mapped[1];
  if (isIPv4(ip)) return ip;
  if (isIPv6(ip)) return ip.toLowerCase();
  return null;
}

export function parseIp(raw: string): ParsedIp | null {
  const ip = normalizeIp(raw);
  if (!ip) return null;
  if (isIPv4(ip)) {
    const value = ip.split('.').reduce((acc, part) => (acc << 8n) | BigInt(Number(part)), 0n);
    return { version: 4, value };
  }
  return { version: 6, value: ipv6ToBigInt(ip) };
}

function ipv6ToBigInt(ip: string): bigint {
  // Embedded IPv4 tail (::ffff:1.2.3.4 that was not caught above, 64:ff9b::1.2.3.4).
  let text = ip;
  const v4Tail = /(\d+\.\d+\.\d+\.\d+)$/.exec(text);
  if (v4Tail) {
    const parts = v4Tail[1].split('.').map(Number);
    const hi = ((parts[0] << 8) | parts[1]).toString(16);
    const lo = ((parts[2] << 8) | parts[3]).toString(16);
    text = text.slice(0, -v4Tail[1].length) + `${hi}:${lo}`;
  }
  const [head, tail] = text.split('::');
  const headParts = head ? head.split(':') : [];
  const tailParts = tail !== undefined && tail !== '' ? tail.split(':') : [];
  const missing = 8 - headParts.length - tailParts.length;
  const groups = text.includes('::') ? [...headParts, ...Array(missing).fill('0'), ...tailParts] : headParts;
  return groups.reduce((acc, g) => (acc << 16n) | BigInt(parseInt(g || '0', 16)), 0n);
}

/** Parses `10.0.0.0/8`, `2001:db8::/32`, or a bare address (= /32, /128). Null when invalid. */
export function parseCidr(raw: string): Cidr | null {
  const text = raw.trim();
  const slash = text.indexOf('/');
  const addrText = slash >= 0 ? text.slice(0, slash) : text;
  const ip = parseIp(addrText);
  if (!ip) return null;
  const max = ip.version === 4 ? 32 : 128;
  let prefix = max;
  if (slash >= 0) {
    const prefixText = text.slice(slash + 1);
    if (!/^\d{1,3}$/.test(prefixText)) return null;
    prefix = Number(prefixText);
    if (prefix < 0 || prefix > max) return null;
  }
  const mask = prefixMask(ip.version, prefix);
  return { version: ip.version, network: ip.value & mask, prefix };
}

function prefixMask(version: 4 | 6, prefix: number): bigint {
  const bits = version === 4 ? 32n : 128n;
  if (prefix === 0) return 0n;
  const all = (1n << bits) - 1n;
  return (all >> (bits - BigInt(prefix))) << (bits - BigInt(prefix));
}

export function ipInCidr(ip: string, cidr: Cidr | string): boolean {
  const block = typeof cidr === 'string' ? parseCidr(cidr) : cidr;
  const parsed = parseIp(ip);
  if (!block || !parsed || block.version !== parsed.version) return false;
  return (parsed.value & prefixMask(block.version, block.prefix)) === block.network;
}

/** True when the list is empty (no restriction) or some entry contains `ip`. */
export function ipAllowed(ip: string | null | undefined, allowlist: readonly string[]): boolean {
  if (allowlist.length === 0) return true;
  if (!ip) return false;
  return allowlist.some((entry) => ipInCidr(ip, entry));
}

/** Validates and canonicalizes a list (`10.1.2.3/8` → `10.0.0.0/8`); returns the invalid entries separately. */
export function canonicalizeCidrList(entries: readonly string[]): { valid: string[]; invalid: string[] } {
  const valid: string[] = [];
  const invalid: string[] = [];
  for (const entry of entries) {
    const parsed = parseCidr(entry);
    if (!parsed) {
      invalid.push(entry);
      continue;
    }
    const canonical = `${formatIp(parsed.version, parsed.network)}/${parsed.prefix}`;
    if (!valid.includes(canonical)) valid.push(canonical);
  }
  return { valid, invalid };
}

function formatIp(version: 4 | 6, value: bigint): string {
  if (version === 4) {
    return [24n, 16n, 8n, 0n].map((s) => ((value >> s) & 255n).toString()).join('.');
  }
  const groups: string[] = [];
  for (let i = 7; i >= 0; i--) groups.push(((value >> BigInt(i * 16)) & 0xffffn).toString(16));
  // Compress the longest run of zero groups.
  let bestStart = -1;
  let bestLen = 0;
  for (let i = 0; i < 8; ) {
    if (groups[i] !== '0') {
      i++;
      continue;
    }
    let j = i;
    while (j < 8 && groups[j] === '0') j++;
    if (j - i > bestLen && j - i > 1) {
      bestStart = i;
      bestLen = j - i;
    }
    i = j;
  }
  if (bestStart < 0) return groups.join(':');
  const head = groups.slice(0, bestStart).join(':');
  const tail = groups.slice(bestStart + bestLen).join(':');
  return `${head}::${tail}`;
}
