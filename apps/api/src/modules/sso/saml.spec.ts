import { beforeAll, describe, expect, it } from 'vitest';
import { buildSamlResponse, createTestIdp, requestIdFromRedirect, type TestIdp } from '../../../test/support/saml-idp';
import { buildSaml, parseIdpMetadata, samlIdentity, SamlValidationError, validateSamlResponse, type SamlReplayStore } from './saml';

const SP = 'https://api.dayflow.test/v1/auth/sso/saml/acc-1';
const ACS = `${SP}/acs`;

class MemoryStore implements SamlReplayStore {
  requests = new Map<string, string>();
  consumed = new Set<string>();
  assertions = new Set<string>();
  async saveRequest(id: string, issuedAt: string) {
    this.requests.set(id, issuedAt);
  }
  async getRequest(id: string) {
    return this.consumed.has(id) ? null : (this.requests.get(id) ?? null);
  }
  async consumeRequest(id: string) {
    if (this.consumed.has(id) || !this.requests.has(id)) return null;
    this.consumed.add(id);
    return this.requests.get(id)!;
  }
  async rememberAssertion(id: string) {
    if (this.assertions.has(id)) return false;
    this.assertions.add(id);
    return true;
  }
}

let idp: TestIdp;
let other: TestIdp;

beforeAll(async () => {
  idp = await createTestIdp();
  other = await createTestIdp('https://evil.test/saml');
}, 60_000);

async function setup(store = new MemoryStore()) {
  const saml = buildSaml({ entityId: SP, acsUrl: ACS, idp: parseIdpMetadata(idp.metadataXml), clockSkewMs: 60_000, store });
  const url = await saml.getAuthorizeUrlAsync('relay-1', undefined, {});
  const { id } = await requestIdFromRedirect(url);
  return { saml, requestId: id, store };
}

async function expectCode(promise: Promise<unknown>, code: string): Promise<void> {
  try {
    await promise;
  } catch (err) {
    expect(err).toBeInstanceOf(SamlValidationError);
    expect((err as SamlValidationError).code).toBe(code);
    return;
  }
  throw new Error(`Expected SamlValidationError ${code}`);
}

describe('SAML metadata', () => {
  it('extracts entity id, redirect SSO endpoint and signing certificate', () => {
    const meta = parseIdpMetadata(idp.metadataXml);
    expect(meta.entityId).toBe(idp.entityId);
    expect(meta.ssoUrl).toBe(idp.ssoUrl);
    expect(meta.certificates).toHaveLength(1);
    expect(meta.certificates[0]).toContain('BEGIN CERTIFICATE');
  });

  it('rejects malformed metadata and DOCTYPEs', () => {
    expect(() => parseIdpMetadata('<nope')).toThrow(SamlValidationError);
    expect(() => parseIdpMetadata('<!DOCTYPE x [<!ENTITY a "b">]><x/>')).toThrow(/DOCTYPE/);
  });
});

describe('SAML assertion validation', () => {
  it('accepts a signed, timely, correctly addressed assertion', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: requestId, email: 'Ann@Acme.test', attributes: { displayName: 'Ann Lee' } });
    const profile = await validateSamlResponse(saml, response, ACS);
    expect(samlIdentity(profile)).toEqual({ email: 'ann@acme.test', fullName: 'Ann Lee' });
  });

  it('rejects an expired assertion', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: requestId, email: 'a@acme.test', validForMs: -5 * 60_000 });
    await expectCode(validateSamlResponse(saml, response, ACS), 'expired');
  });

  it('tolerates clock skew within the configured window', async () => {
    const { saml, requestId } = await setup();
    // Expired 20s ago; skew is 60s.
    const response = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: requestId, email: 'a@acme.test', validForMs: -20_000 });
    await expect(validateSamlResponse(saml, response, ACS)).resolves.toBeTruthy();
  });

  it('rejects the wrong audience', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({ idp, audience: 'https://someone-else.test', recipient: ACS, inResponseTo: requestId, email: 'a@acme.test' });
    await expectCode(validateSamlResponse(saml, response, ACS), 'wrong_audience');
  });

  it('rejects the wrong recipient', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({ idp, audience: SP, recipient: 'https://attacker.test/acs', inResponseTo: requestId, email: 'a@acme.test' });
    await expectCode(validateSamlResponse(saml, response, ACS), 'wrong_recipient');
  });

  it('rejects a signature from another key', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: requestId, email: 'a@acme.test', signWith: other.privateKey });
    await expectCode(validateSamlResponse(saml, response, ACS), 'bad_signature');
  });

  it('rejects a tampered assertion', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({
      idp,
      audience: SP,
      recipient: ACS,
      inResponseTo: requestId,
      email: 'a@acme.test',
      tamper: (xml) => xml.replace(/a@acme\.test/g, 'ceo@acme.test'),
    });
    await expectCode(validateSamlResponse(saml, response, ACS), 'bad_signature');
  });

  it('rejects an unsigned assertion', async () => {
    const { saml, requestId } = await setup();
    const response = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: requestId, email: 'a@acme.test', unsigned: true });
    await expectCode(validateSamlResponse(saml, response, ACS), 'bad_signature');
  });

  it('rejects unsolicited responses and replays of a consumed request', async () => {
    const { saml, requestId } = await setup();
    const unsolicited = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: '_never_issued', email: 'a@acme.test' });
    await expectCode(validateSamlResponse(saml, unsolicited, ACS), 'unsolicited_or_replayed');

    const ok = buildSamlResponse({ idp, audience: SP, recipient: ACS, inResponseTo: requestId, email: 'a@acme.test' });
    await validateSamlResponse(saml, ok, ACS);
    await expectCode(validateSamlResponse(saml, ok, ACS), 'unsolicited_or_replayed');
  });
});
