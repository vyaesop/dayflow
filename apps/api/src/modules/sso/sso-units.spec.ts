import { generateKeyPairSync, sign, type KeyObject } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { flattenPatchOps, parseScimFilter, scimBool } from '../scim/scim-filter';
import { emailDomain, normalizeDomain, recordsContainToken, txtRecordName, txtRecordValue } from './domain-verification';
import { emailFromClaims, OidcError, pkceChallenge, validateDiscovery, validateIdTokenClaims, verifyJws, type IdTokenClaims, type Jwk } from './oidc';

describe('domain verification', () => {
  it('normalizes domains and refuses non-domains', () => {
    expect(normalizeDomain(' Acme.COM. ')).toBe('acme.com');
    expect(normalizeDomain('bücher.de')).toBe('xn--bcher-kva.de');
    expect(normalizeDomain('localhost')).toBeNull();
    expect(normalizeDomain('10.0.0.1')).toBeNull();
    expect(normalizeDomain('-bad.com')).toBeNull();
    expect(emailDomain('Ann@Sub.Acme.com')).toBe('sub.acme.com');
    expect(emailDomain('nope')).toBeNull();
  });

  it('builds the record and finds the token in TXT answers (chunked, quoted, mixed-case prefix)', () => {
    expect(txtRecordName('acme.com')).toBe('_dayflow-verification.acme.com');
    expect(txtRecordValue('tok')).toBe('dayflow-domain-verification=tok');
    expect(recordsContainToken([['v=spf1 -all'], ['dayflow-domain-verification=', 'abc123']], 'abc123')).toBe(true);
    expect(recordsContainToken([['"Dayflow-Domain-Verification=abc123"']], 'abc123')).toBe(true);
    expect(recordsContainToken([['dayflow-domain-verification=ABC123']], 'abc123')).toBe(false);
    expect(recordsContainToken([['dayflow-domain-verification=abc1234']], 'abc123')).toBe(false);
    expect(recordsContainToken([], 'abc123')).toBe(false);
  });
});

function makeJwt(key: KeyObject, kid: string, claims: Record<string, unknown>, alg = 'RS256'): string {
  const enc = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const head = `${enc({ alg, kid, typ: 'JWT' })}.${enc(claims)}`;
  return `${head}.${sign('sha256', Buffer.from(head), key).toString('base64url')}`;
}

describe('OIDC id_token validation', () => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const other = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const jwks: Jwk[] = [{ ...(publicKey.export({ format: 'jwk' }) as Jwk), kid: 'k1', use: 'sig', alg: 'RS256' }];
  const now = 1_800_000_000;
  const base: IdTokenClaims = { iss: 'https://idp.test', sub: 'u1', aud: 'client-1', exp: now + 300, iat: now - 10, nonce: 'n-1', email: 'a@acme.test' };
  const expect_ = { issuer: 'https://idp.test', clientId: 'client-1', nonce: 'n-1', nowSec: now, skewSec: 60 };

  const code = (fn: () => unknown): string => {
    try {
      fn();
    } catch (err) {
      return (err as OidcError).code;
    }
    return 'ok';
  };

  it('accepts a valid token', () => {
    const { payload } = verifyJws<IdTokenClaims>(makeJwt(privateKey, 'k1', base), jwks);
    expect(validateIdTokenClaims(payload, expect_).sub).toBe('u1');
  });

  it('rejects a bad signature, unknown kid, alg none and HS256', () => {
    expect(code(() => verifyJws(makeJwt(other.privateKey, 'k1', base), jwks))).toBe('bad_signature');
    expect(code(() => verifyJws(makeJwt(privateKey, 'k2', base), jwks))).toBe('unknown_key');
    const enc = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64url');
    expect(code(() => verifyJws(`${enc({ alg: 'none' })}.${enc(base)}.`, jwks))).toBe('unsupported_alg');
    expect(code(() => verifyJws(`${enc({ alg: 'HS256', kid: 'k1' })}.${enc(base)}.x`, jwks))).toBe('unsupported_alg');
  });

  it('rejects expired, future, wrong audience, wrong issuer and replayed/mismatched nonce', () => {
    expect(code(() => validateIdTokenClaims({ ...base, exp: now - 61 }, expect_))).toBe('expired');
    expect(code(() => validateIdTokenClaims({ ...base, exp: now - 30 }, expect_))).toBe('ok'); // within skew
    expect(code(() => validateIdTokenClaims({ ...base, iat: now + 120 }, expect_))).toBe('not_yet_valid');
    expect(code(() => validateIdTokenClaims({ ...base, aud: 'someone-else' }, expect_))).toBe('wrong_audience');
    expect(code(() => validateIdTokenClaims({ ...base, aud: ['client-1', 'x'] }, expect_))).toBe('wrong_audience');
    expect(code(() => validateIdTokenClaims({ ...base, aud: ['client-1', 'x'], azp: 'client-1' }, expect_))).toBe('ok');
    expect(code(() => validateIdTokenClaims({ ...base, iss: 'https://evil.test' }, expect_))).toBe('wrong_issuer');
    // A token captured from an earlier login carries that login's nonce.
    expect(code(() => validateIdTokenClaims({ ...base, nonce: 'n-0' }, expect_))).toBe('nonce_mismatch');
    expect(code(() => validateIdTokenClaims({ ...base, nonce: undefined }, expect_))).toBe('nonce_mismatch');
  });

  it('requires a verified email and a consistent discovery document', () => {
    expect(emailFromClaims({ ...base, email: 'A@Acme.Test' })).toBe('a@acme.test');
    expect(code(() => emailFromClaims({ ...base, email_verified: false }))).toBe('email_unverified');
    expect(code(() => emailFromClaims({ ...base, email: undefined }))).toBe('missing_email');
    const doc = { issuer: 'https://idp.test', authorization_endpoint: 'https://idp.test/a', token_endpoint: 'https://idp.test/t', jwks_uri: 'https://idp.test/j' };
    expect(validateDiscovery(doc, 'https://idp.test/').issuer).toBe('https://idp.test');
    expect(code(() => validateDiscovery({ ...doc, issuer: 'https://evil.test' }, 'https://idp.test'))).toBe('discovery_issuer_mismatch');
  });

  it('computes PKCE S256 per RFC 7636 Appendix B', () => {
    expect(pkceChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk')).toBe('E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
  });
});

describe('SCIM request parsing', () => {
  it('parses eq filters as Okta and Entra send them', () => {
    expect(parseScimFilter('userName eq "ann@acme.com"')).toEqual({ attribute: 'username', value: 'ann@acme.com' });
    expect(parseScimFilter('externalId eq "0a1b"')).toEqual({ attribute: 'externalid', value: '0a1b' });
    expect(parseScimFilter('emails[type eq "work"].value eq "x@y.z"')).toEqual({ attribute: 'emails.value', value: 'x@y.z' });
    expect(() => parseScimFilter('userName co "ann"')).toThrow();
  });

  it('flattens Okta (path-less) and Entra (string boolean) PATCH ops', () => {
    expect(flattenPatchOps([{ op: 'replace', value: { active: false, name: { givenName: 'A' } } }])).toEqual([
      { op: 'replace', path: 'active', value: false },
      { op: 'replace', path: 'name.givenName', value: 'A' },
    ]);
    const entra = flattenPatchOps([{ op: 'Replace', path: 'active', value: 'False' }]);
    expect(entra[0].op).toBe('replace');
    expect(scimBool(entra[0].value)).toBe(false);
    expect(() => flattenPatchOps([{ op: 'move', path: 'x' }])).toThrow();
  });
});
