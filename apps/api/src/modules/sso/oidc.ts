import { constants, createHash, createPublicKey, randomBytes, verify as cryptoVerify, type JsonWebKey, type KeyObject } from 'node:crypto';

/**
 * The OpenID Connect pieces Dayflow needs as a relying party — discovery,
 * PKCE, and id_token validation (OIDC Core §3.1.3.7) — on node:crypto, so
 * there is no ESM-only dependency in a CommonJS app.
 */

export class OidcError extends Error {
  constructor(
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

export interface OidcProviderMetadata {
  issuer: string;
  authorization_endpoint: string;
  token_endpoint: string;
  jwks_uri: string;
  userinfo_endpoint?: string;
  token_endpoint_auth_methods_supported?: string[];
  id_token_signing_alg_values_supported?: string[];
  code_challenge_methods_supported?: string[];
}

export interface Jwk extends JsonWebKey {
  kid?: string;
  kty?: string;
  alg?: string;
  use?: string;
}

export interface IdTokenClaims {
  iss: string;
  sub: string;
  aud: string | string[];
  exp: number;
  iat: number;
  nonce?: string;
  azp?: string;
  email?: string;
  email_verified?: boolean | string;
  name?: string;
  given_name?: string;
  family_name?: string;
  [claim: string]: unknown;
}

/** Asymmetric algorithms only: `none` and HS* (keyed with the client secret) are refused. */
const ALGORITHMS: Record<string, { hash: string | null; kind: 'rsa' | 'pss' | 'ec' | 'ed'; saltLength?: number }> = {
  RS256: { hash: 'sha256', kind: 'rsa' },
  RS384: { hash: 'sha384', kind: 'rsa' },
  RS512: { hash: 'sha512', kind: 'rsa' },
  PS256: { hash: 'sha256', kind: 'pss', saltLength: 32 },
  PS384: { hash: 'sha384', kind: 'pss', saltLength: 48 },
  PS512: { hash: 'sha512', kind: 'pss', saltLength: 64 },
  ES256: { hash: 'sha256', kind: 'ec' },
  ES384: { hash: 'sha384', kind: 'ec' },
  ES512: { hash: 'sha512', kind: 'ec' },
  EdDSA: { hash: null, kind: 'ed' },
};

export function base64UrlJson<T>(part: string): T {
  return JSON.parse(Buffer.from(part, 'base64url').toString('utf8')) as T;
}

export function randomToken(bytes = 32): string {
  return randomBytes(bytes).toString('base64url');
}

/** PKCE S256 (RFC 7636). */
export function pkceChallenge(verifier: string): string {
  return createHash('sha256').update(verifier).digest('base64url');
}

/** Validates a discovery document against the issuer it was fetched for (OIDC Discovery §4.3). */
export function validateDiscovery(doc: unknown, expectedIssuer: string): OidcProviderMetadata {
  const meta = doc as Partial<OidcProviderMetadata> | null;
  if (!meta || typeof meta !== 'object') throw new OidcError('discovery_invalid', 'Discovery document is not JSON');
  if (stripSlash(meta.issuer ?? '') !== stripSlash(expectedIssuer)) {
    throw new OidcError('discovery_issuer_mismatch', `Discovery issuer "${meta.issuer}" does not match "${expectedIssuer}"`);
  }
  for (const key of ['authorization_endpoint', 'token_endpoint', 'jwks_uri'] as const) {
    if (typeof meta[key] !== 'string' || !/^https?:\/\//.test(meta[key] as string)) {
      throw new OidcError('discovery_invalid', `Discovery document lacks ${key}`);
    }
  }
  return meta as OidcProviderMetadata;
}

function stripSlash(url: string): string {
  return url.replace(/\/+$/, '');
}

export function discoveryUrl(issuer: string): string {
  return `${stripSlash(issuer)}/.well-known/openid-configuration`;
}

function keyFor(jwks: Jwk[], header: { kid?: string; alg: string }): KeyObject {
  const spec = ALGORITHMS[header.alg];
  const kty = spec.kind === 'rsa' || spec.kind === 'pss' ? 'RSA' : spec.kind === 'ec' ? 'EC' : 'OKP';
  const candidates = jwks.filter((k) => k.kty === kty && (!k.use || k.use === 'sig') && (!k.alg || k.alg === header.alg));
  const jwk = header.kid ? candidates.find((k) => k.kid === header.kid) : candidates.length === 1 ? candidates[0] : undefined;
  if (!jwk) throw new OidcError('unknown_key', `No signing key${header.kid ? ` with kid "${header.kid}"` : ''} in the provider's JWKS`);
  return createPublicKey({ key: jwk as JsonWebKey, format: 'jwk' });
}

/** Verifies a compact JWS against a JWKS and returns its payload. Signature only — claims are checked separately. */
export function verifyJws<T>(token: string, jwks: Jwk[], allowedAlgs?: string[]): { header: { alg: string; kid?: string }; payload: T } {
  const parts = token.split('.');
  if (parts.length !== 3) throw new OidcError('malformed_token', 'id_token is not a compact JWS');
  let header: { alg: string; kid?: string; crit?: unknown };
  try {
    header = base64UrlJson(parts[0]);
  } catch {
    throw new OidcError('malformed_token', 'id_token header is not JSON');
  }
  const spec = ALGORITHMS[header.alg];
  if (!spec || (allowedAlgs && !allowedAlgs.includes(header.alg))) {
    throw new OidcError('unsupported_alg', `id_token algorithm "${header.alg}" is not accepted`);
  }
  if (header.crit !== undefined) throw new OidcError('unsupported_alg', 'id_token uses critical header extensions');
  const key = keyFor(jwks, header);
  const data = Buffer.from(`${parts[0]}.${parts[1]}`);
  const signature = Buffer.from(parts[2], 'base64url');
  let ok = false;
  try {
    if (spec.kind === 'rsa') ok = cryptoVerify(spec.hash, data, key, signature);
    else if (spec.kind === 'pss') {
      ok = cryptoVerify(spec.hash, data, { key, padding: constants.RSA_PKCS1_PSS_PADDING, saltLength: spec.saltLength }, signature);
    } else if (spec.kind === 'ec') ok = cryptoVerify(spec.hash, data, { key, dsaEncoding: 'ieee-p1363' }, signature);
    else ok = cryptoVerify(null, data, key, signature);
  } catch {
    ok = false;
  }
  if (!ok) throw new OidcError('bad_signature', 'id_token signature is invalid');
  try {
    return { header, payload: base64UrlJson<T>(parts[1]) };
  } catch {
    throw new OidcError('malformed_token', 'id_token payload is not JSON');
  }
}

export interface IdTokenExpectations {
  issuer: string;
  clientId: string;
  nonce: string;
  nowSec: number;
  skewSec: number;
  /** Refuse tokens issued longer ago than this (default 10 minutes). */
  maxAgeSec?: number;
  /** Accept a token without a nonce (never a wrong one) from providers that do not document returning it. */
  nonceOptional?: boolean;
}

/** OIDC Core §3.1.3.7 claim checks. */
export function validateIdTokenClaims(claims: IdTokenClaims, expect: IdTokenExpectations): IdTokenClaims {
  if (stripSlash(String(claims.iss ?? '')) !== stripSlash(expect.issuer)) {
    throw new OidcError('wrong_issuer', 'id_token was issued by a different provider');
  }
  const aud = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
  if (!aud.includes(expect.clientId)) throw new OidcError('wrong_audience', 'id_token is not meant for this application');
  if (aud.length > 1 && claims.azp !== expect.clientId) {
    throw new OidcError('wrong_audience', 'id_token has several audiences but azp is not this application');
  }
  if (claims.azp !== undefined && claims.azp !== expect.clientId) {
    throw new OidcError('wrong_audience', 'id_token azp is not this application');
  }
  if (typeof claims.exp !== 'number' || claims.exp + expect.skewSec <= expect.nowSec) {
    throw new OidcError('expired', 'id_token has expired');
  }
  if (typeof claims.iat !== 'number' || claims.iat - expect.skewSec > expect.nowSec) {
    throw new OidcError('not_yet_valid', 'id_token was issued in the future');
  }
  if (expect.nowSec - claims.iat > (expect.maxAgeSec ?? 600) + expect.skewSec) {
    throw new OidcError('expired', 'id_token is too old');
  }
  if (typeof claims.nbf === 'number' && claims.nbf - expect.skewSec > expect.nowSec) {
    throw new OidcError('not_yet_valid', 'id_token is not valid yet');
  }
  if (claims.nonce === undefined ? !expect.nonceOptional : !claims.nonce || claims.nonce !== expect.nonce) {
    throw new OidcError('nonce_mismatch', 'id_token nonce does not match this login (replayed or forged)');
  }
  if (typeof claims.sub !== 'string' || !claims.sub) throw new OidcError('missing_claim', 'id_token has no subject');
  return claims;
}

/** The verified email, or an error when the provider says it is unverified or omits it. */
export function emailFromClaims(claims: IdTokenClaims): string {
  if (typeof claims.email !== 'string' || !claims.email.includes('@')) {
    throw new OidcError('missing_email', 'The identity provider did not share an email address (request the "email" scope)');
  }
  if (claims.email_verified === false || claims.email_verified === 'false') {
    throw new OidcError('email_unverified', 'The identity provider reports this email address as unverified');
  }
  return claims.email.trim().toLowerCase();
}
