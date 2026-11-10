import { SAML, ValidateInResponseTo, type CacheItem, type CacheProvider, type Profile } from '@node-saml/node-saml';
import { DOMParser } from '@xmldom/xmldom';
import { X509Certificate } from 'node:crypto';
import * as xpath from 'xpath';

/**
 * SAML 2.0 service-provider helpers on top of @node-saml/node-saml (XML
 * signature verification, canonicalization and signature-wrapping defenses
 * are not something to hand-roll). Dayflow's stance:
 *
 * - SP-initiated only: every response must answer (InResponseTo) a request
 *   this server issued, and each request id is single use;
 * - assertions must be signed by one of the configured IdP certificates;
 * - Audience must be our SP entity id, the bearer SubjectConfirmation's
 *   Recipient must be our ACS URL, and NotBefore/NotOnOrAfter are enforced
 *   with a configurable clock skew;
 * - assertion ids are remembered until they expire, so a captured response
 *   cannot be replayed even within its validity window.
 */

export class SamlValidationError extends Error {
  constructor(
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

export interface IdpMetadata {
  entityId: string;
  ssoUrl: string;
  certificates: string[];
}

const MD = 'urn:oasis:names:tc:SAML:2.0:metadata';
const DS = 'http://www.w3.org/2000/09/xmldsig#';
const REDIRECT_BINDING = 'urn:oasis:names:tc:SAML:2.0:bindings:HTTP-Redirect';

/** Pulls entity id, the HTTP-Redirect SSO endpoint and signing certificates out of IdP metadata XML. */
export function parseIdpMetadata(xml: string): IdpMetadata {
  if (/<!DOCTYPE/i.test(xml)) throw new SamlValidationError('metadata_invalid', 'Metadata must not contain a DOCTYPE');
  const errors: string[] = [];
  const doc = new DOMParser({
    errorHandler: { warning: () => undefined, error: (m: string) => errors.push(m), fatalError: (m: string) => errors.push(m) },
  }).parseFromString(xml, 'text/xml');
  if (errors.length || !doc?.documentElement) throw new SamlValidationError('metadata_invalid', 'Metadata is not well-formed XML');
  const select = xpath.useNamespaces({ md: MD, ds: DS });
  const entity = (select('//md:EntityDescriptor[md:IDPSSODescriptor][1]', doc as unknown as Node) as Node[])[0] as Element | undefined;
  if (!entity) throw new SamlValidationError('metadata_invalid', 'No IdP EntityDescriptor found');
  const entityId = entity.getAttribute('entityID') ?? '';
  const sso = select(`md:IDPSSODescriptor/md:SingleSignOnService[@Binding='${REDIRECT_BINDING}']`, entity) as Element[];
  const ssoUrl = sso[0]?.getAttribute('Location') ?? '';
  const certNodes = select(
    "md:IDPSSODescriptor/md:KeyDescriptor[not(@use) or @use='signing']/ds:KeyInfo/ds:X509Data/ds:X509Certificate",
    entity,
  ) as Element[];
  const certificates = [...new Set(certNodes.map((n) => (n.textContent ?? '').replace(/\s+/g, '')).filter(Boolean))].map(toPem);
  if (!entityId) throw new SamlValidationError('metadata_invalid', 'Metadata has no entityID');
  if (!ssoUrl) throw new SamlValidationError('metadata_invalid', 'Metadata has no HTTP-Redirect SingleSignOnService');
  if (certificates.length === 0) throw new SamlValidationError('metadata_invalid', 'Metadata has no signing certificate');
  return { entityId, ssoUrl, certificates };
}

/** Accepts PEM or bare base64 DER; returns PEM after checking it parses as X.509. */
export function toPem(cert: string): string {
  const body = cert
    .replace(/-----(BEGIN|END) CERTIFICATE-----/g, '')
    .replace(/\s+/g, '');
  const pem = `-----BEGIN CERTIFICATE-----\n${body.match(/.{1,64}/g)?.join('\n') ?? ''}\n-----END CERTIFICATE-----\n`;
  try {
    new X509Certificate(pem);
  } catch {
    throw new SamlValidationError('certificate_invalid', 'IdP certificate is not a valid X.509 certificate');
  }
  return pem;
}

/**
 * Storage for AuthnRequest ids (InResponseTo) and seen assertion ids,
 * implemented over the database by the SSO service. Values are the ISO
 * instant the request was issued (node-saml checks request age with it).
 */
export interface SamlReplayStore {
  saveRequest(requestId: string, issuedAt: string): Promise<void>;
  /** The issue instant of a pending (unconsumed, unexpired) request, else null. */
  getRequest(requestId: string): Promise<string | null>;
  /** Atomically consumes a pending request id; its issue instant, or null when absent/used. */
  consumeRequest(requestId: string): Promise<string | null>;
  /** Remembers an assertion id until `expiresAtMs`; false when it was already seen. */
  rememberAssertion(assertionId: string, expiresAtMs: number): Promise<boolean>;
}

class StoreCacheProvider implements CacheProvider {
  constructor(private readonly store: SamlReplayStore) {}

  async saveAsync(key: string, value: string): Promise<CacheItem | null> {
    await this.store.saveRequest(key, value);
    return { value, createdAt: Date.now() };
  }
  async getAsync(key: string): Promise<string | null> {
    return this.store.getRequest(key);
  }
  async removeAsync(key: string | null): Promise<string | null> {
    return key ? this.store.consumeRequest(key) : null;
  }
  async consumeAsync(key: string): Promise<string | null> {
    return this.store.consumeRequest(key);
  }
  async saveIfAbsentAsync(key: string, _value: string, expiresAtMs: number): Promise<boolean> {
    return this.store.rememberAssertion(key, expiresAtMs);
  }
}

export interface SpConfig {
  /** Our SP entity id (also the Audience we require). */
  entityId: string;
  /** Our Assertion Consumer Service URL (the Recipient/Destination we require). */
  acsUrl: string;
  idp: IdpMetadata;
  clockSkewMs: number;
  store: SamlReplayStore;
}

export function buildSaml(config: SpConfig): SAML {
  return new SAML({
    callbackUrl: config.acsUrl,
    entryPoint: config.idp.ssoUrl,
    issuer: config.entityId,
    audience: config.entityId,
    idpIssuer: config.idp.entityId,
    idpCert: config.idp.certificates,
    wantAssertionsSigned: true,
    wantAuthnResponseSigned: false,
    acceptedClockSkewMs: config.clockSkewMs,
    validateInResponseTo: ValidateInResponseTo.always,
    rejectReplayedAssertions: true,
    requestIdExpirationPeriodMs: 10 * 60 * 1000,
    maxAssertionAgeMs: 10 * 60 * 1000,
    identifierFormat: 'urn:oasis:names:tc:SAML:1.1:nameid-format:emailAddress',
    disableRequestedAuthnContext: true,
    cacheProvider: new StoreCacheProvider(config.store),
  });
}

type XmlNode = { $?: Record<string, string>; _?: string; [k: string]: unknown };

/** node-saml only warns about Recipient; Dayflow requires a timely bearer confirmation addressed to our ACS. */
export function assertRecipient(profile: Profile, acsUrl: string): void {
  const doc = profile.getAssertion?.() as { Assertion?: XmlNode } | undefined;
  const subject = (doc?.Assertion?.Subject as XmlNode[] | undefined)?.[0];
  const confirmations = (subject?.SubjectConfirmation as XmlNode[] | undefined) ?? [];
  const ok = confirmations.some((sc) => {
    if (sc.$?.Method !== 'urn:oasis:names:tc:SAML:2.0:cm:bearer') return false;
    const data = (sc.SubjectConfirmationData as XmlNode[] | undefined)?.[0];
    return sameUrl(data?.$?.Recipient, acsUrl);
  });
  if (!ok) throw new SamlValidationError('wrong_recipient', 'The assertion is not addressed to this service (Recipient mismatch)');
}

function sameUrl(a: string | undefined, b: string): boolean {
  if (!a) return false;
  try {
    return new URL(a).href === new URL(b).href;
  } catch {
    return false;
  }
}

const EMAIL_ATTRIBUTES = [
  'email',
  'mail',
  'emailAddress',
  'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/emailaddress',
  'urn:oid:0.9.2342.19200300.100.1.3',
];

export function samlIdentity(profile: Profile): { email: string; fullName?: string } {
  let email: string | undefined;
  for (const attr of EMAIL_ATTRIBUTES) {
    const v = profile[attr];
    const value = Array.isArray(v) ? v[0] : v;
    if (typeof value === 'string' && value.includes('@')) {
      email = value;
      break;
    }
  }
  if (!email && profile.nameID?.includes('@')) email = profile.nameID;
  if (!email) throw new SamlValidationError('missing_email', 'The assertion carries no email address');
  const pick = (...keys: string[]): string | undefined => {
    for (const k of keys) {
      const v = profile[k];
      const value = Array.isArray(v) ? v[0] : v;
      if (typeof value === 'string' && value.trim()) return value.trim();
    }
    return undefined;
  };
  const display = pick('displayName', 'name', 'http://schemas.microsoft.com/identity/claims/displayname');
  const given = pick('firstName', 'givenName', 'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/givenname');
  const family = pick('lastName', 'surname', 'sn', 'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/surname');
  const fullName = display ?? ([given, family].filter(Boolean).join(' ') || undefined);
  return { email: email.trim().toLowerCase(), fullName };
}

/** Validates a POSTed SAMLResponse end to end; maps library errors to stable codes. */
export async function validateSamlResponse(saml: SAML, samlResponse: string, acsUrl: string): Promise<Profile> {
  let profile: Profile | null;
  try {
    const result = await saml.validatePostResponseAsync({ SAMLResponse: samlResponse });
    profile = result.profile;
  } catch (err) {
    throw new SamlValidationError(classifySamlError((err as Error).message), (err as Error).message);
  }
  if (!profile) throw new SamlValidationError('invalid_response', 'The response carried no assertion');
  assertRecipient(profile, acsUrl);
  return profile;
}

export function classifySamlError(message: string): string {
  const m = message.toLowerCase();
  if (m.includes('signature')) return 'bad_signature';
  if (m.includes('audience')) return 'wrong_audience';
  if (m.includes('expired') || m.includes('notonorafter') || m.includes('not yet valid') || m.includes('subject confirmation')) return 'expired';
  if (m.includes('inresponseto') || m.includes('in response to')) return 'unsolicited_or_replayed';
  if (m.includes('replay') || m.includes('already')) return 'replayed';
  if (m.includes('issuer')) return 'wrong_issuer';
  return 'invalid_response';
}
