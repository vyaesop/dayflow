/**
 * A test SAML identity provider: a freshly generated self-signed signing
 * certificate, IdP metadata, and signed Response/Assertion fixtures with
 * every field overridable so tests can produce expired, mis-addressed,
 * tampered or unsigned assertions.
 */
import { randomUUID } from 'node:crypto';
import { generate } from 'selfsigned';
import { SignedXml } from 'xml-crypto';

export interface TestIdp {
  entityId: string;
  ssoUrl: string;
  cert: string;
  privateKey: string;
  metadataXml: string;
}

export async function createTestIdp(entityId = 'https://idp.test/saml', ssoUrl = 'https://idp.test/sso'): Promise<TestIdp> {
  const pems = await generate([{ name: 'commonName', value: 'test-idp' }], { keySize: 2048, notAfterDate: new Date(Date.now() + 2 * 86_400_000), algorithm: 'sha256' });
  const certBody = pems.cert.replace(/-----(BEGIN|END) CERTIFICATE-----|\s+/g, '');
  const metadataXml = `<?xml version="1.0"?>
<md:EntityDescriptor xmlns:md="urn:oasis:names:tc:SAML:2.0:metadata" xmlns:ds="http://www.w3.org/2000/09/xmldsig#" entityID="${entityId}">
  <md:IDPSSODescriptor protocolSupportEnumeration="urn:oasis:names:tc:SAML:2.0:protocol" WantAuthnRequestsSigned="false">
    <md:KeyDescriptor use="signing"><ds:KeyInfo><ds:X509Data><ds:X509Certificate>${certBody}</ds:X509Certificate></ds:X509Data></ds:KeyInfo></md:KeyDescriptor>
    <md:NameIDFormat>urn:oasis:names:tc:SAML:1.1:nameid-format:emailAddress</md:NameIDFormat>
    <md:SingleSignOnService Binding="urn:oasis:names:tc:SAML:2.0:bindings:HTTP-POST" Location="${ssoUrl}/post"/>
    <md:SingleSignOnService Binding="urn:oasis:names:tc:SAML:2.0:bindings:HTTP-Redirect" Location="${ssoUrl}"/>
  </md:IDPSSODescriptor>
</md:EntityDescriptor>`;
  return { entityId, ssoUrl, cert: pems.cert, privateKey: pems.private, metadataXml };
}

export interface AssertionOptions {
  idp: TestIdp;
  /** SP entity id → Audience. */
  audience: string;
  /** ACS URL → Recipient and Destination. */
  recipient: string;
  inResponseTo: string;
  email: string;
  nowMs?: number;
  /** Validity window from now (default 5 minutes). Negative = already expired. */
  validForMs?: number;
  issuer?: string;
  /** Sign with a different key than the metadata's (bad signature). */
  signWith?: string;
  /** Leave the assertion unsigned. */
  unsigned?: boolean;
  /** Mutates the XML after signing (tamper test). */
  tamper?: (xml: string) => string;
  attributes?: Record<string, string>;
  assertionId?: string;
}

function iso(ms: number): string {
  return new Date(ms).toISOString().replace(/\.\d{3}Z$/, 'Z');
}

function escapeXml(value: string): string {
  return value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

/** Builds a base64 SAMLResponse with a signed assertion (POST binding). */
export function buildSamlResponse(o: AssertionOptions): string {
  const now = o.nowMs ?? Date.now();
  const validFor = o.validForMs ?? 5 * 60_000;
  const issuer = o.issuer ?? o.idp.entityId;
  const assertionId = o.assertionId ?? `_a${randomUUID().replace(/-/g, '')}`;
  const responseId = `_r${randomUUID().replace(/-/g, '')}`;
  const issueInstant = iso(validFor < 0 ? now + validFor - 60_000 : now);
  const notBefore = iso((validFor < 0 ? now + validFor - 60_000 : now) - 30_000);
  const notOnOrAfter = iso(now + validFor);
  const attrs = Object.entries({ email: o.email, ...(o.attributes ?? {}) })
    .map(
      ([name, value]) =>
        `<saml:Attribute Name="${escapeXml(name)}"><saml:AttributeValue xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:type="xs:string">${escapeXml(value)}</saml:AttributeValue></saml:Attribute>`,
    )
    .join('');
  const assertion =
    `<saml:Assertion xmlns:saml="urn:oasis:names:tc:SAML:2.0:assertion" ID="${assertionId}" Version="2.0" IssueInstant="${issueInstant}">` +
    `<saml:Issuer>${escapeXml(issuer)}</saml:Issuer>` +
    `<saml:Subject><saml:NameID Format="urn:oasis:names:tc:SAML:1.1:nameid-format:emailAddress">${escapeXml(o.email)}</saml:NameID>` +
    `<saml:SubjectConfirmation Method="urn:oasis:names:tc:SAML:2.0:cm:bearer"><saml:SubjectConfirmationData InResponseTo="${o.inResponseTo}" NotOnOrAfter="${notOnOrAfter}" Recipient="${escapeXml(o.recipient)}"/></saml:SubjectConfirmation></saml:Subject>` +
    `<saml:Conditions NotBefore="${notBefore}" NotOnOrAfter="${notOnOrAfter}"><saml:AudienceRestriction><saml:Audience>${escapeXml(o.audience)}</saml:Audience></saml:AudienceRestriction></saml:Conditions>` +
    `<saml:AuthnStatement AuthnInstant="${issueInstant}" SessionIndex="${assertionId}"><saml:AuthnContext><saml:AuthnContextClassRef>urn:oasis:names:tc:SAML:2.0:ac:classes:PasswordProtectedTransport</saml:AuthnContextClassRef></saml:AuthnContext></saml:AuthnStatement>` +
    `<saml:AttributeStatement>${attrs}</saml:AttributeStatement>` +
    `</saml:Assertion>`;

  const response =
    `<samlp:Response xmlns:samlp="urn:oasis:names:tc:SAML:2.0:protocol" xmlns:saml="urn:oasis:names:tc:SAML:2.0:assertion" ID="${responseId}" Version="2.0" IssueInstant="${issueInstant}" Destination="${escapeXml(o.recipient)}" InResponseTo="${o.inResponseTo}">` +
    `<saml:Issuer>${escapeXml(issuer)}</saml:Issuer>` +
    `<samlp:Status><samlp:StatusCode Value="urn:oasis:names:tc:SAML:2.0:status:Success"/></samlp:Status>` +
    assertion +
    `</samlp:Response>`;

  let xml = response;
  if (!o.unsigned) {
    const sig = new SignedXml({
      privateKey: o.signWith ?? o.idp.privateKey,
      publicCert: o.idp.cert,
      signatureAlgorithm: 'http://www.w3.org/2001/04/xmldsig-more#rsa-sha256',
      canonicalizationAlgorithm: 'http://www.w3.org/2001/10/xml-exc-c14n#',
    });
    sig.addReference({
      xpath: "//*[local-name(.)='Assertion']",
      transforms: ['http://www.w3.org/2000/09/xmldsig#enveloped-signature', 'http://www.w3.org/2001/10/xml-exc-c14n#'],
      digestAlgorithm: 'http://www.w3.org/2001/04/xmlenc#sha256',
    });
    sig.computeSignature(response, {
      location: { reference: "//*[local-name(.)='Assertion']/*[local-name(.)='Issuer']", action: 'after' },
    });
    xml = sig.getSignedXml();
  }
  if (o.tamper) xml = o.tamper(xml);
  return Buffer.from(xml, 'utf8').toString('base64');
}

/** The AuthnRequest id inside a redirect-binding SSO URL (SAMLRequest = deflate + base64). */
export async function requestIdFromRedirect(url: string): Promise<{ id: string; relayState: string | null }> {
  const { inflateRawSync } = await import('node:zlib');
  const u = new URL(url);
  const raw = u.searchParams.get('SAMLRequest');
  if (!raw) throw new Error('No SAMLRequest in URL');
  const xml = inflateRawSync(Buffer.from(raw, 'base64')).toString('utf8');
  const id = /\sID="([^"]+)"/.exec(xml)?.[1];
  if (!id) throw new Error('No request ID');
  return { id, relayState: u.searchParams.get('RelayState') };
}
