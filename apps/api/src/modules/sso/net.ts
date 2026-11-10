import { lookup } from 'node:dns/promises';
import { ipInCidr } from '../security/cidr';

/**
 * Outbound fetches to admin-supplied URLs (OIDC discovery/JWKS/token, SAML
 * metadata) are an SSRF vector. In production they must be https and must
 * not resolve to loopback, private, link-local or otherwise internal
 * addresses. Development and tests may use http://127.0.0.1 IdPs.
 */
const INTERNAL_BLOCKS = [
  '0.0.0.0/8',
  '10.0.0.0/8',
  '100.64.0.0/10',
  '127.0.0.0/8',
  '169.254.0.0/16',
  '172.16.0.0/12',
  '192.168.0.0/16',
  '::1/128',
  '::/128',
  'fc00::/7',
  'fe80::/10',
];

export class UnsafeUrlError extends Error {}

export async function assertFetchableUrl(raw: string, strict: boolean): Promise<URL> {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    throw new UnsafeUrlError(`Not a valid URL: ${raw}`);
  }
  if (url.protocol !== 'https:' && !(url.protocol === 'http:' && !strict)) {
    throw new UnsafeUrlError('Identity provider URLs must use https');
  }
  if (url.username || url.password) throw new UnsafeUrlError('URLs must not contain credentials');
  if (strict) {
    const host = url.hostname.replace(/^\[|\]$/g, '');
    const addresses = await lookup(host, { all: true }).catch(() => {
      throw new UnsafeUrlError(`Cannot resolve ${host}`);
    });
    for (const { address } of addresses) {
      if (INTERNAL_BLOCKS.some((block) => ipInCidr(address, block))) {
        throw new UnsafeUrlError(`${host} resolves to an internal address`);
      }
    }
  }
  return url;
}

/** fetch with a timeout and a response size cap, for IdP endpoints. */
export async function fetchLimited(
  url: string,
  init: RequestInit & { timeoutMs?: number; maxBytes?: number } = {},
): Promise<{ status: number; ok: boolean; text: string; headers: Headers }> {
  const res = await fetch(url, { ...init, redirect: 'error', signal: AbortSignal.timeout(init.timeoutMs ?? 10_000) });
  const buf = Buffer.from(await res.arrayBuffer());
  if (buf.length > (init.maxBytes ?? 1_000_000)) throw new UnsafeUrlError('Response from the identity provider is too large');
  return { status: res.status, ok: res.ok, text: buf.toString('utf8'), headers: res.headers };
}
