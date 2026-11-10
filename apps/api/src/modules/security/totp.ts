import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';

/**
 * RFC 4226 (HOTP) / RFC 6238 (TOTP), implemented directly on node:crypto —
 * small enough that a dependency would add more surface than it saves.
 * Authenticator apps (Google Authenticator, 1Password, Authy, Microsoft
 * Authenticator) all use the defaults here: SHA-1, 6 digits, 30 s steps.
 */

const BASE32 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

export function base32Encode(buf: Buffer): string {
  let bits = 0;
  let value = 0;
  let out = '';
  for (const byte of buf) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      out += BASE32[(value >>> (bits - 5)) & 31];
      bits -= 5;
    }
  }
  if (bits > 0) out += BASE32[(value << (5 - bits)) & 31];
  return out;
}

export function base32Decode(input: string): Buffer {
  const clean = input.toUpperCase().replace(/[\s=-]/g, '');
  let bits = 0;
  let value = 0;
  const out: number[] = [];
  for (const ch of clean) {
    const idx = BASE32.indexOf(ch);
    if (idx < 0) throw new Error('Invalid base32 character');
    value = (value << 5) | idx;
    bits += 5;
    if (bits >= 8) {
      out.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }
  return Buffer.from(out);
}

export type TotpAlgorithm = 'sha1' | 'sha256' | 'sha512';

export function hotp(key: Buffer, counter: number, digits = 6, algorithm: TotpAlgorithm = 'sha1'): string {
  const msg = Buffer.alloc(8);
  msg.writeBigUInt64BE(BigInt(counter));
  const mac = createHmac(algorithm, key).update(msg).digest();
  const offset = mac[mac.length - 1] & 0x0f;
  const binary =
    ((mac[offset] & 0x7f) << 24) | ((mac[offset + 1] & 0xff) << 16) | ((mac[offset + 2] & 0xff) << 8) | (mac[offset + 3] & 0xff);
  return (binary % 10 ** digits).toString().padStart(digits, '0');
}

export interface TotpOptions {
  stepSec?: number;
  digits?: number;
  algorithm?: TotpAlgorithm;
  /** Steps of drift tolerated either side (default 1 → ±30 s). */
  window?: number;
}

export function timeStep(nowMs: number, stepSec = 30): number {
  return Math.floor(nowMs / 1000 / stepSec);
}

export function totp(key: Buffer, nowMs: number, options: TotpOptions = {}): string {
  return hotp(key, timeStep(nowMs, options.stepSec ?? 30), options.digits ?? 6, options.algorithm ?? 'sha1');
}

/**
 * Checks `code` against the steps around `nowMs`. Returns the matching time
 * step (callers store it and refuse steps ≤ the last one used, so a code
 * cannot be replayed) or null.
 */
export function verifyTotp(key: Buffer, code: string, nowMs: number, options: TotpOptions = {}): number | null {
  const digits = options.digits ?? 6;
  const normalized = code.replace(/\s+/g, '');
  if (!new RegExp(`^\\d{${digits}}$`).test(normalized)) return null;
  const current = timeStep(nowMs, options.stepSec ?? 30);
  const window = options.window ?? 1;
  let matched: number | null = null;
  // Check every candidate (no early exit) so timing does not reveal which step matched.
  for (let step = current - window; step <= current + window; step++) {
    const expected = hotp(key, step, digits, options.algorithm ?? 'sha1');
    if (timingSafeEqual(Buffer.from(expected), Buffer.from(normalized)) && matched === null) matched = step;
  }
  return matched;
}

/** 160-bit secret, the RFC 4226 recommendation. */
export function generateTotpSecret(): string {
  return base32Encode(randomBytes(20));
}

export function otpauthUri(params: { secret: string; issuer: string; account: string }): string {
  const label = `${encodeURIComponent(params.issuer)}:${encodeURIComponent(params.account)}`;
  const query = new URLSearchParams({
    secret: params.secret,
    issuer: params.issuer,
    algorithm: 'SHA1',
    digits: '6',
    period: '30',
  });
  return `otpauth://totp/${label}?${query.toString()}`;
}

/** `xxxxx-xxxxx`, lowercase base32-ish (no ambiguous characters), ~50 bits each. */
export function generateRecoveryCodes(count = 10): string[] {
  const alphabet = 'abcdefghjkmnpqrstuvwxyz23456789';
  return Array.from({ length: count }, () => {
    const bytes = randomBytes(10);
    const chars = Array.from(bytes, (b) => alphabet[b % alphabet.length]).join('');
    return `${chars.slice(0, 5)}-${chars.slice(5, 10)}`;
  });
}

export function normalizeRecoveryCode(code: string): string {
  return code.trim().toLowerCase().replace(/[\s-]/g, '');
}
