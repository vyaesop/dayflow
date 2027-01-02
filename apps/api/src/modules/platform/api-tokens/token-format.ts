import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';

/**
 * API token format: `<prefix><body><checksum>`
 *
 * - prefix   `dfp_` (personal access token) or `dfa_` (account admin token),
 *            so secret scanners and humans can recognise a Dayflow token;
 * - body     40 base62 characters from a CSPRNG (~238 bits);
 * - checksum 6 base62 characters of CRC-32 over prefix+body, which lets the
 *            API (and scanners) reject typos and junk without a database hit.
 *
 * Only the SHA-256 of the whole token is stored. SHA-256 (not a slow KDF) is
 * the right tool here: the secret is high-entropy random, so there is nothing
 * to brute-force, and lookups must be a single indexed equality.
 */
export const TOKEN_PREFIXES = { personal: 'dfp_', account: 'dfa_' } as const;
export type TokenKind = keyof typeof TOKEN_PREFIXES;

const BASE62 = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
const BODY_LENGTH = 40;
const CHECKSUM_LENGTH = 6;
const TOKEN_PATTERN = /^(dfp_|dfa_)([0-9A-Za-z]{46})$/;

export interface ParsedToken {
  kind: TokenKind;
  prefix: string;
  token: string;
}

/** Uniform base62 characters via rejection sampling (no modulo bias). */
function randomBase62(length: number): string {
  let out = '';
  while (out.length < length) {
    for (const byte of randomBytes(length * 2)) {
      if (byte < 248) out += BASE62[byte % 62];
      if (out.length === length) break;
    }
  }
  return out;
}

let crcTable: Uint32Array | null = null;
export function crc32(input: string): number {
  if (!crcTable) {
    crcTable = new Uint32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      crcTable[n] = c >>> 0;
    }
  }
  let crc = 0xffffffff;
  for (const byte of Buffer.from(input, 'utf8')) crc = crcTable[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

function base62Fixed(value: number, length: number): string {
  let out = '';
  let v = value;
  for (let i = 0; i < length; i++) {
    out = BASE62[v % 62] + out;
    v = Math.floor(v / 62);
  }
  return out;
}

function checksumFor(prefixAndBody: string): string {
  return base62Fixed(crc32(prefixAndBody), CHECKSUM_LENGTH);
}

/** A fresh token of `kind`. */
export function generateToken(kind: TokenKind): string {
  const head = TOKEN_PREFIXES[kind] + randomBase62(BODY_LENGTH);
  return head + checksumFor(head);
}

/** Recognises the shape of a Dayflow API token (cheap; says nothing about validity). */
export function looksLikeApiToken(value: string | undefined | null): boolean {
  return typeof value === 'string' && (value.startsWith('dfp_') || value.startsWith('dfa_'));
}

/** Parses and checksum-verifies a token; null when malformed. */
export function parseToken(value: string): ParsedToken | null {
  const match = TOKEN_PATTERN.exec(value.trim());
  if (!match) return null;
  const [, prefix, rest] = match;
  const body = rest.slice(0, BODY_LENGTH);
  const checksum = rest.slice(BODY_LENGTH);
  const expected = checksumFor(prefix + body);
  if (!timingSafeEqual(Buffer.from(checksum), Buffer.from(expected))) return null;
  return { kind: prefix === 'dfp_' ? 'personal' : 'account', prefix, token: value.trim() };
}

export function hashToken(token: string): string {
  return createHash('sha256').update(token, 'utf8').digest('hex');
}

export function lastFour(token: string): string {
  return token.slice(-4);
}

/** The bearer value of an Authorization header, or null. */
export function bearerOf(header: string | string[] | undefined): string | null {
  const value = Array.isArray(header) ? header[0] : header;
  if (!value || !value.startsWith('Bearer ')) return null;
  return value.slice(7).trim();
}
