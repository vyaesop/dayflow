import { describe, expect, it } from 'vitest';
import { canonicalizeCidrList, ipAllowed, ipInCidr, normalizeIp, parseCidr } from './cidr';
import { CryptoBoxCore, parseKeyMaterial } from './crypto-box';
import { csvCell } from './csv';
import { breachCountFromRange } from './password-policy.service';
import { parseTrustProxy } from './security.module';
import { base32Decode, base32Encode, generateRecoveryCodes, hotp, normalizeRecoveryCode, otpauthUri, totp, verifyTotp } from './totp';

// RFC 6238 Appendix B: the seeds are ASCII "1234567890" repeated to the HMAC's key length.
const SEED_SHA1 = Buffer.from('12345678901234567890');
const SEED_SHA256 = Buffer.from('12345678901234567890123456789012');
const SEED_SHA512 = Buffer.from('1234567890123456789012345678901234567890123456789012345678901234');

describe('TOTP (RFC 6238 test vectors)', () => {
  const vectors: Array<[number, string, string, string]> = [
    [59, '94287082', '46119246', '90693936'],
    [1111111109, '07081804', '68084774', '25091201'],
    [1111111111, '14050471', '67062674', '99943326'],
    [1234567890, '89005924', '91819424', '93441116'],
    [2000000000, '69279037', '90698825', '38618901'],
    [20000000000, '65353130', '77737706', '47863826'],
  ];
  it.each(vectors)('T=%i', (t, sha1, sha256, sha512) => {
    expect(totp(SEED_SHA1, t * 1000, { digits: 8, algorithm: 'sha1' })).toBe(sha1);
    expect(totp(SEED_SHA256, t * 1000, { digits: 8, algorithm: 'sha256' })).toBe(sha256);
    expect(totp(SEED_SHA512, t * 1000, { digits: 8, algorithm: 'sha512' })).toBe(sha512);
  });

  it('matches RFC 4226 HOTP vectors', () => {
    expect([0, 1, 2, 9].map((c) => hotp(SEED_SHA1, c))).toEqual(['755224', '287082', '359152', '520489']);
  });

  it('accepts ±1 step of drift and returns the matched step; rejects malformed codes', () => {
    const now = 1_700_000_000_000;
    const prev = totp(SEED_SHA1, now - 30_000);
    expect(verifyTotp(SEED_SHA1, prev, now)).toBe(Math.floor(now / 30_000) - 1);
    expect(verifyTotp(SEED_SHA1, totp(SEED_SHA1, now - 90_000), now)).toBeNull();
    expect(verifyTotp(SEED_SHA1, '12345', now)).toBeNull();
    expect(verifyTotp(SEED_SHA1, 'abcdef', now)).toBeNull();
  });

  it('round-trips base32 and builds an otpauth URI', () => {
    const buf = Buffer.from('hello world, totp!');
    expect(base32Decode(base32Encode(buf))).toEqual(buf);
    expect(base32Encode(Buffer.from('12345678901234567890'))).toBe('GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ');
    const uri = otpauthUri({ secret: 'ABC', issuer: 'Dayflow', account: 'a@b.c' });
    expect(uri).toMatch(/^otpauth:\/\/totp\/Dayflow:a%40b\.c\?secret=ABC&issuer=Dayflow/);
  });

  it('generates distinct, normalizable recovery codes', () => {
    const codes = generateRecoveryCodes(10);
    expect(new Set(codes).size).toBe(10);
    expect(codes[0]).toMatch(/^[a-z2-9]{5}-[a-z2-9]{5}$/);
    expect(normalizeRecoveryCode(' ABCDE-fghij ')).toBe('abcdefghij');
  });
});

describe('CIDR matching', () => {
  it('matches IPv4 blocks and bare addresses', () => {
    expect(ipInCidr('10.1.2.3', '10.0.0.0/8')).toBe(true);
    expect(ipInCidr('11.0.0.1', '10.0.0.0/8')).toBe(false);
    expect(ipInCidr('192.168.1.7', '192.168.1.7')).toBe(true);
    expect(ipInCidr('192.168.1.8', '192.168.1.7/32')).toBe(false);
    expect(ipInCidr('1.2.3.4', '0.0.0.0/0')).toBe(true);
  });

  it('matches IPv6 blocks, including compressed forms', () => {
    expect(ipInCidr('2001:db8::1', '2001:db8::/32')).toBe(true);
    expect(ipInCidr('2001:db9::1', '2001:db8::/32')).toBe(false);
    expect(ipInCidr('::1', '::1/128')).toBe(true);
    expect(ipInCidr('fe80::1%eth0', 'fe80::/10')).toBe(true);
  });

  it('treats IPv4-mapped IPv6 as IPv4 and never mixes families', () => {
    expect(normalizeIp('::ffff:10.0.0.5')).toBe('10.0.0.5');
    expect(ipInCidr('::ffff:10.0.0.5', '10.0.0.0/24')).toBe(true);
    expect(ipInCidr('10.0.0.5', '::/0')).toBe(false);
  });

  it('rejects invalid blocks and canonicalizes valid ones', () => {
    expect(parseCidr('10.0.0.0/33')).toBeNull();
    expect(parseCidr('300.0.0.1')).toBeNull();
    expect(parseCidr('nonsense')).toBeNull();
    expect(canonicalizeCidrList(['10.1.2.3/8', '10.0.0.0/8', '2001:db8:0:0::1/64', 'x'])).toEqual({
      valid: ['10.0.0.0/8', '2001:db8::/64'],
      invalid: ['x'],
    });
  });

  it('an empty allowlist allows everyone; a non-empty one needs a known address', () => {
    expect(ipAllowed('8.8.8.8', [])).toBe(true);
    expect(ipAllowed(null, ['10.0.0.0/8'])).toBe(false);
    expect(ipAllowed('10.9.9.9', ['192.168.0.0/16', '10.0.0.0/8'])).toBe(true);
  });
});

describe('misc security helpers', () => {
  it('CryptoBox round-trips, binds AAD, and decrypts with the previous key during rotation', () => {
    const oldKey = parseKeyMaterial('a'.repeat(64));
    const newKey = parseKeyMaterial('another-key-with-at-least-32-characters!!');
    const sealed = new CryptoBoxCore(oldKey).encrypt('s3cret', 'aad');
    expect(new CryptoBoxCore(newKey, [oldKey]).decrypt(sealed, 'aad')).toBe('s3cret');
    expect(() => new CryptoBoxCore(oldKey).decrypt(sealed, 'other')).toThrow();
    expect(() => new CryptoBoxCore(newKey).decrypt(sealed, 'aad')).toThrow(/unknown key/);
  });

  it('parses HIBP range responses', () => {
    expect(breachCountFromRange('0018A45C4D1DEF81644B54AB7F969B88D65:1\r\n00D4F6E8FA6EECAD2A3AA415EEC418D38EC:2', '00d4f6e8fa6eecad2a3aa415eec418d38ec')).toBe(2);
    expect(breachCountFromRange('ABC:0\r\n', 'DEF')).toBe(0);
  });

  it('neutralizes spreadsheet formulas in CSV', () => {
    expect(csvCell('=HYPERLINK("x")')).toBe(`"'=HYPERLINK(""x"")"`);
    expect(csvCell('plain')).toBe('plain');
  });

  it('parses TRUST_PROXY', () => {
    expect(parseTrustProxy(undefined)).toBeUndefined();
    expect(parseTrustProxy('true')).toBe(true);
    expect(parseTrustProxy('2')).toBe(2);
    expect(parseTrustProxy('loopback')).toBe('loopback');
  });
});
