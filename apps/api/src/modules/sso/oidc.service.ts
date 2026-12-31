import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { Env } from '../../config/env';
import { assertFetchableUrl, fetchLimited } from './net';
import {
  discoveryUrl,
  emailFromClaims,
  OidcError,
  validateDiscovery,
  validateIdTokenClaims,
  verifyJws,
  type IdTokenClaims,
  type Jwk,
  type OidcProviderMetadata,
} from './oidc';

const DISCOVERY_TTL_MS = 10 * 60 * 1000;
const JWKS_TTL_MS = 10 * 60 * 1000;
/** A token signed with an unknown kid triggers a JWKS refetch at most this often (key rotation). */
const JWKS_REFRESH_MIN_MS = 30 * 1000;

export interface OidcClientConfig {
  issuer: string;
  clientId: string;
  clientSecret: string;
  scopes: string;
  redirectUri: string;
  /** See IdTokenExpectations.nonceOptional. State and PKCE still bind the login. */
  nonceOptional?: boolean;
  /** Also send `client_id` in the token request body (Telegram documents both). */
  clientIdInBody?: boolean;
}

/** Discovery/JWKS caching, the authorization URL, and the code exchange with id_token validation. */
@Injectable()
export class OidcService {
  private readonly discovery = new Map<string, { meta: OidcProviderMetadata; at: number }>();
  private readonly jwks = new Map<string, { keys: Jwk[]; at: number }>();
  private readonly strict: boolean;
  private readonly skewSec: number;

  constructor(config: ConfigService<Env, true>) {
    this.strict = config.get('NODE_ENV', { infer: true }) === 'production';
    this.skewSec = config.get('SSO_CLOCK_SKEW_SEC', { infer: true });
  }

  async discover(issuer: string, fresh = false): Promise<OidcProviderMetadata> {
    const cached = this.discovery.get(issuer);
    if (!fresh && cached && Date.now() - cached.at < DISCOVERY_TTL_MS) return cached.meta;
    const url = discoveryUrl(issuer);
    await assertFetchableUrl(url, this.strict);
    let doc: unknown;
    try {
      const res = await fetchLimited(url, { headers: { accept: 'application/json' } });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      doc = JSON.parse(res.text);
    } catch (err) {
      throw new OidcError('discovery_failed', `Could not load ${url}: ${(err as Error).message}`);
    }
    const meta = validateDiscovery(doc, issuer);
    this.discovery.set(issuer, { meta, at: Date.now() });
    return meta;
  }

  authorizationUrl(
    meta: OidcProviderMetadata,
    client: OidcClientConfig,
    params: { state: string; nonce: string; codeChallenge: string; loginHint?: string },
  ): string {
    const url = new URL(meta.authorization_endpoint);
    url.searchParams.set('response_type', 'code');
    url.searchParams.set('client_id', client.clientId);
    url.searchParams.set('redirect_uri', client.redirectUri);
    url.searchParams.set('scope', client.scopes);
    url.searchParams.set('state', params.state);
    url.searchParams.set('nonce', params.nonce);
    url.searchParams.set('code_challenge', params.codeChallenge);
    url.searchParams.set('code_challenge_method', 'S256');
    if (params.loginHint) url.searchParams.set('login_hint', params.loginHint);
    return url.toString();
  }

  /** Redeems the authorization code and returns validated id_token claims plus the verified email. */
  async exchange(
    client: OidcClientConfig,
    params: { code: string; codeVerifier: string; nonce: string },
  ): Promise<{ claims: IdTokenClaims; email: string }> {
    const claims = await this.redeem(client, params);
    return { claims, email: emailFromClaims(claims) };
  }

  /** Redeems the authorization code and returns the validated id_token claims. */
  async redeem(client: OidcClientConfig, params: { code: string; codeVerifier: string; nonce: string }): Promise<IdTokenClaims> {
    const meta = await this.discover(client.issuer);
    await assertFetchableUrl(meta.token_endpoint, this.strict);
    const body = new URLSearchParams({
      grant_type: 'authorization_code',
      code: params.code,
      redirect_uri: client.redirectUri,
      code_verifier: params.codeVerifier,
    });
    if (client.clientIdInBody) body.set('client_id', client.clientId);
    const headers: Record<string, string> = { 'content-type': 'application/x-www-form-urlencoded', accept: 'application/json' };
    const methods = meta.token_endpoint_auth_methods_supported ?? ['client_secret_basic'];
    if (methods.includes('client_secret_basic') || !methods.includes('client_secret_post')) {
      const basic = `${encodeURIComponent(client.clientId)}:${encodeURIComponent(client.clientSecret)}`;
      headers.authorization = `Basic ${Buffer.from(basic).toString('base64')}`;
    } else {
      body.set('client_id', client.clientId);
      body.set('client_secret', client.clientSecret);
    }
    let tokenResponse: { id_token?: string; error?: string; error_description?: string };
    try {
      const res = await fetchLimited(meta.token_endpoint, { method: 'POST', headers, body: body.toString() });
      tokenResponse = JSON.parse(res.text);
      if (!res.ok) throw new OidcError('token_error', tokenResponse.error_description ?? tokenResponse.error ?? `HTTP ${res.status}`);
    } catch (err) {
      if (err instanceof OidcError) throw err;
      throw new OidcError('token_error', `Token request failed: ${(err as Error).message}`);
    }
    if (!tokenResponse.id_token) throw new OidcError('token_error', 'The token response has no id_token');

    return this.verifyIdToken(meta, tokenResponse.id_token, client, params.nonce);
  }

  async verifyIdToken(meta: OidcProviderMetadata, idToken: string, client: OidcClientConfig, nonce: string): Promise<IdTokenClaims> {
    const allowed = meta.id_token_signing_alg_values_supported?.filter((a) => a !== 'none' && !a.startsWith('HS'));
    let verified: { payload: IdTokenClaims };
    try {
      verified = verifyJws<IdTokenClaims>(idToken, await this.keys(meta.jwks_uri), allowed?.length ? allowed : undefined);
    } catch (err) {
      if (!(err instanceof OidcError) || err.code !== 'unknown_key') throw err;
      // The provider may have rotated keys since we cached its JWKS.
      verified = verifyJws<IdTokenClaims>(idToken, await this.keys(meta.jwks_uri, true), allowed?.length ? allowed : undefined);
    }
    return validateIdTokenClaims(verified.payload, {
      issuer: meta.issuer,
      clientId: client.clientId,
      nonce,
      nonceOptional: client.nonceOptional,
      nowSec: Math.floor(Date.now() / 1000),
      skewSec: this.skewSec,
    });
  }

  private async keys(jwksUri: string, refresh = false): Promise<Jwk[]> {
    const cached = this.jwks.get(jwksUri);
    if (cached && (!refresh ? Date.now() - cached.at < JWKS_TTL_MS : Date.now() - cached.at < JWKS_REFRESH_MIN_MS)) {
      return cached.keys;
    }
    await assertFetchableUrl(jwksUri, this.strict);
    try {
      const res = await fetchLimited(jwksUri, { headers: { accept: 'application/json' } });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const keys = (JSON.parse(res.text) as { keys?: Jwk[] }).keys;
      if (!Array.isArray(keys)) throw new Error('no keys');
      this.jwks.set(jwksUri, { keys, at: Date.now() });
      return keys;
    } catch (err) {
      throw new OidcError('jwks_failed', `Could not load the provider's signing keys: ${(err as Error).message}`);
    }
  }
}
