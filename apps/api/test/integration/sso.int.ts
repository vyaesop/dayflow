/**
 * SSO (OIDC against an in-test provider, SAML with a generated certificate),
 * DNS domain verification (in-test DNS server), enforced SSO with the admin
 * break-glass, IP allowlists and the breached-password check. These need API
 * configuration the shared harness API does not run with, so this file boots
 * its own API process against the harness database.
 */
import { createHash, randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { pkceChallenge } from '../../src/modules/sso/oidc';
import { startFakeDns, startFakeHibp, startFakeOidc, type FakeDns, type FakeOidc } from '../support/fake-idp';
import { buildSamlResponse, createTestIdp, requestIdFromRedirect } from '../support/saml-idp';
import { db } from './client';
import { spawnApi, type SpawnedApi } from './spawn-api';

let api: SpawnedApi;
let dns: FakeDns;
let oidc: FakeOidc;
let hibp: Awaited<ReturnType<typeof startFakeHibp>>;

const PASSWORD = 'correct-horse-battery';

interface Res {
  status: number;
  body: any; // eslint-disable-line @typescript-eslint/no-explicit-any
  headers: Headers;
}

async function call(method: string, path: string, opts: { body?: unknown; token?: string; headers?: Record<string, string> } = {}): Promise<Res> {
  const headers: Record<string, string> = { ...(opts.headers ?? {}) };
  if (opts.body !== undefined) headers['content-type'] = 'application/json';
  if (opts.token) headers.authorization = `Bearer ${opts.token}`;
  const res = await fetch(`${api.url}${path}`, { method, headers, body: opts.body === undefined ? undefined : JSON.stringify(opts.body), redirect: 'manual' });
  const text = await res.text();
  let body: unknown = text;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    // html / xml
  }
  return { status: res.status, body, headers: res.headers };
}

function ok(res: Res, status: number): Res {
  if (res.status !== status) throw new Error(`Expected ${status}, got ${res.status}: ${JSON.stringify(res.body)}`);
  return res;
}

interface User {
  email: string;
  userId: string;
  accountId: string;
  token: string;
  call: (method: string, path: string, body?: unknown, headers?: Record<string, string>) => Promise<Res>;
}

function userFrom(email: string, session: { accessToken: string; user: { id: string }; account: { id: string } }): User {
  return {
    email,
    userId: session.user.id,
    accountId: session.account.id,
    token: session.accessToken,
    call: (method, path, body, headers) => call(method, path, { body, token: session.accessToken, headers }),
  };
}

async function signup(email = `u-${randomUUID().slice(0, 8)}@example.test`): Promise<User> {
  const otp = ok(await call('POST', '/v1/auth/otp/request', { body: { email, purpose: 'signup' } }), 200).body;
  const verify = ok(await call('POST', '/v1/auth/otp/verify', { body: { email, code: otp.devCode } }), 200).body;
  const done = ok(
    await call('POST', '/v1/auth/signup/complete', { body: { signupToken: verify.signupToken, fullName: 'SSO Tester', password: PASSWORD } }),
    201,
  ).body;
  return userFrom(email, done);
}

async function addMember(admin: User, role = 'member'): Promise<User> {
  const email = `m-${randomUUID().slice(0, 8)}@example.test`;
  const invite = ok(await admin.call('POST', '/v1/invitations', { email, role }), 201).body;
  const newcomer = await signup(email);
  ok(await newcomer.call('POST', '/v1/invitations/accept', { token: String(invite.devLink).split('/').pop() }), 201);
  return userFrom(email, ok(await newcomer.call('POST', '/v1/auth/switch', { accountId: admin.accountId }), 200).body);
}

async function verifiedDomain(admin: User): Promise<string> {
  const domain = `acme-${randomUUID().slice(0, 8)}.test`;
  const claim = ok(await admin.call('POST', '/v1/admin/sso/domains', { domain }), 201).body;
  expect(claim.verified).toBe(false);
  const early = await admin.call('POST', `/v1/admin/sso/domains/${claim.id}/verify`);
  expect(early.status).toBe(400);
  expect(early.body.code).toBe('txt_record_not_found');
  dns.records.set(claim.txtRecordName, ['v=spf1 -all', claim.txtRecordValue]);
  expect(ok(await admin.call('POST', `/v1/admin/sso/domains/${claim.id}/verify`), 200).body.verified).toBe(true);
  return domain;
}

/** Follows the browser leg: app → IdP → API callback → app return URL. */
async function browseOidc(redirectUrl: string): Promise<URL> {
  const atIdp = await fetch(redirectUrl, { redirect: 'manual' });
  expect(atIdp.status).toBe(302);
  const callback = atIdp.headers.get('location')!;
  expect(callback.startsWith(`${api.url}/v1/auth/sso/oidc/callback`)).toBe(true);
  const back = await fetch(callback, { redirect: 'manual' });
  expect(back.status).toBe(302);
  const to = new URL(back.headers.get('location')!);
  (to as URL & { callback?: string }).callback = callback;
  return to;
}

beforeAll(async () => {
  dns = await startFakeDns();
  oidc = await startFakeOidc();
  hibp = await startFakeHibp();
  api = await spawnApi({
    SSO_DNS_SERVERS: dns.address,
    TRUST_PROXY: 'loopback',
    PASSWORD_BREACH_CHECK: 'true',
    HIBP_API_URL: hibp.url,
    SSO_RETURN_URLS: 'https://app.dayflow.test/sso/,https://app.dayflow.test/#/sso/',
  });
}, 240_000);

afterAll(async () => {
  await api?.stop();
  await Promise.all([dns?.close(), oidc?.close(), hibp?.close()]);
});

describe('OIDC single sign-on', () => {
  let admin: User;
  let domain: string;

  it('configures OIDC (secrets never returned), verifies a domain over DNS and logs a JIT user in end to end', async () => {
    admin = await signup();
    const saved = ok(
      await admin.call('PUT', '/v1/admin/sso', {
        protocol: 'oidc',
        oidcIssuer: oidc.issuer,
        oidcClientId: oidc.clientId,
        oidcClientSecret: oidc.clientSecret,
        enabled: true,
        jitProvisioning: true,
      }),
      200,
    ).body;
    expect(saved.oidc).toMatchObject({ issuer: oidc.issuer, clientId: oidc.clientId, hasClientSecret: true });
    expect(JSON.stringify(saved)).not.toContain(oidc.clientSecret);
    const { rows } = await db().query('select oidc_client_secret_enc from sso_connections where account_id = $1', [admin.accountId]);
    expect(rows[0].oidc_client_secret_enc).toMatch(/^v1\./);
    expect(rows[0].oidc_client_secret_enc).not.toContain(oidc.clientSecret);
    expect((await admin.call('PUT', '/v1/admin/sso', { protocol: 'oidc', enforce: true, enabled: true })).body.code).toBe('no_verified_domain');

    domain = await verifiedDomain(admin);
    const email = `jit-${randomUUID().slice(0, 6)}@${domain}`;
    expect(ok(await call('POST', '/v1/auth/sso/start', { body: { email: 'someone@unknown-domain.test' } }), 200).body).toEqual({ sso: false });

    const verifier = randomUUID() + randomUUID();
    const start = ok(await call('POST', '/v1/auth/sso/start', { body: { email, clientChallenge: pkceChallenge(verifier) } }), 200).body;
    expect(start).toMatchObject({ sso: true, protocol: 'oidc', accountId: admin.accountId, enforced: false });
    expect(start.redirectUrl.startsWith(`${oidc.issuer}/authorize?`)).toBe(true);

    oidc.user = { email, name: 'Jit User' };
    const back = await browseOidc(start.redirectUrl);
    expect(`${back.protocol}//${back.host}${back.pathname}`).toBe('dayflow://sso/callback');
    const code = back.searchParams.get('code')!;
    expect(back.search).not.toMatch(/token/i);

    // Replaying the IdP callback (same state/nonce) is refused.
    const replay = await fetch((back as URL & { callback?: string }).callback!, { redirect: 'manual' });
    expect(replay.status).toBe(400);

    expect((await call('POST', '/v1/auth/sso/exchange', { body: { code } })).body.code).toBe('invalid_code_verifier');
    // The failed attempt burned the code; log in again and exchange properly.
    const again = ok(await call('POST', '/v1/auth/sso/start', { body: { email, clientChallenge: pkceChallenge(verifier) } }), 200).body;
    const code2 = (await browseOidc(again.redirectUrl)).searchParams.get('code')!;
    const session = ok(await call('POST', '/v1/auth/sso/exchange', { body: { code: code2, codeVerifier: verifier } }), 200).body;
    expect(session.account.id).toBe(admin.accountId);
    expect(session.user.email).toBe(email);
    expect(session.account.role).toBe('member');
    expect((await call('POST', '/v1/auth/sso/exchange', { body: { code: code2, codeVerifier: verifier } })).status).toBe(401);
    ok(await call('GET', '/v1/me', { token: session.accessToken }), 200);

    const audit = ok(await admin.call('GET', '/v1/admin/audit-log?limit=200'), 200).body.entries;
    expect(audit.some((e: { action: string; metadata: { method?: string } }) => e.action === 'auth.login.succeeded' && e.metadata.method === 'sso_oidc')).toBe(true);
    expect(audit.map((e: { action: string }) => e.action)).toEqual(
      expect.arrayContaining(['member.provisioned_jit', 'sso.config_updated', 'sso.domain_added', 'sso.domain_verified']),
    );
  });

  it('reports IdP-side failures on the return URL: wrong audience, foreign email domain, not provisioned', async () => {
    const email = `x-${randomUUID().slice(0, 6)}@${domain}`;
    const startFor = async (returnTo?: string) =>
      ok(await call('POST', '/v1/auth/sso/start', { body: { email, ...(returnTo ? { returnTo } : {}) } }), 200).body.redirectUrl as string;

    oidc.user = { email };
    oidc.tamper = { aud: 'another-client' };
    expect((await browseOidc(await startFor())).searchParams.get('error')).toBe('wrong_audience');

    oidc.user = { email: 'ceo@not-their-domain.test' };
    const web = await browseOidc(await startFor('https://app.dayflow.test/sso/done'));
    expect(web.origin).toBe('https://app.dayflow.test');
    expect(web.searchParams.get('error')).toBe('email_domain_not_allowed');
    // The web app uses hash URLs: the parameters must land inside the fragment, where its router reads them.
    const hashed = await browseOidc(await startFor('https://app.dayflow.test/#/sso/callback'));
    expect(hashed.href.startsWith('https://app.dayflow.test/#/sso/callback?error=email_domain_not_allowed')).toBe(true);
    expect((await call('POST', '/v1/auth/sso/start', { body: { email, returnTo: 'https://evil.test/' } })).body.code).toBe('invalid_return_url');

    ok(await admin.call('PUT', '/v1/admin/sso', { protocol: 'oidc', jitProvisioning: false }), 200);
    oidc.user = { email };
    expect((await browseOidc(await startFor())).searchParams.get('error')).toBe('not_provisioned');
    ok(await admin.call('PUT', '/v1/admin/sso', { protocol: 'oidc', jitProvisioning: true }), 200);
  });

  it('enforced SSO refuses password and OTP logins for members; admins keep an audited OTP break-glass', async () => {
    const member = await addMember(admin);
    // Leave the member with only the SSO account.
    await db().query('delete from account_members where user_id = $1 and account_id <> $2', [member.userId, admin.accountId]);
    ok(await admin.call('PUT', '/v1/admin/sso', { protocol: 'oidc', enabled: true, enforce: true }), 200);

    const pw = await call('POST', '/v1/auth/login/password', { body: { email: member.email, password: PASSWORD } });
    expect(pw.status).toBe(403);
    expect(pw.body.code).toBe('sso_required');
    const adminPw = await call('POST', '/v1/auth/login/password', { body: { email: admin.email, password: PASSWORD } });
    expect(adminPw.body.code).toBe('sso_required');

    const otpLogin = async (email: string) => {
      const otp = ok(await call('POST', '/v1/auth/otp/request', { body: { email, purpose: 'login' } }), 200).body;
      const verify = ok(await call('POST', '/v1/auth/otp/verify', { body: { email, code: otp.devCode } }), 200).body;
      return call('POST', '/v1/auth/login/select', { body: { selectToken: verify.selectToken, accountId: admin.accountId } });
    };
    expect((await otpLogin(member.email)).body.code).toBe('sso_required');
    ok(await otpLogin(admin.email), 200);

    const audit = ok(await admin.call('GET', '/v1/admin/audit-log?action=auth.*&limit=200'), 200).body.entries;
    expect(audit.some((e: { action: string }) => e.action === 'auth.login.break_glass')).toBe(true);
    expect(audit.some((e: { action: string; metadata: { reason?: string } }) => e.action === 'auth.login.failed' && e.metadata.reason === 'sso_required')).toBe(true);
    ok(await admin.call('PUT', '/v1/admin/sso', { protocol: 'oidc', enforce: false }), 200);
  });
});

describe('SAML 2.0 single sign-on', () => {
  it('logs in with a signed assertion and refuses wrong-audience and replayed responses', async () => {
    const admin = await signup();
    const idp = await createTestIdp(`https://idp-${randomUUID().slice(0, 6)}.test/saml`, 'https://idp.test/sso');
    const view = ok(await admin.call('PUT', '/v1/admin/sso', { protocol: 'saml', samlMetadataXml: idp.metadataXml, enabled: true, jitProvisioning: true }), 200).body;
    expect(view.saml).toMatchObject({ idpEntityId: idp.entityId, ssoUrl: idp.ssoUrl });
    expect(view.saml.certificates).toHaveLength(1);
    const { spEntityId, acsUrl } = view.saml;
    expect(ok(await call('GET', `/v1/auth/sso/saml/${admin.accountId}/metadata`), 200).body).toContain(acsUrl);

    const domain = await verifiedDomain(admin);
    const email = `saml-${randomUUID().slice(0, 6)}@${domain}`;
    const post = (samlResponse: string, relayState: string | null) =>
      fetch(acsUrl, {
        method: 'POST',
        redirect: 'manual',
        headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({ SAMLResponse: samlResponse, ...(relayState ? { RelayState: relayState } : {}) }).toString(),
      });
    const begin = async () => {
      const start = ok(await call('POST', '/v1/auth/sso/start', { body: { email } }), 200).body;
      expect(start.redirectUrl.startsWith(idp.ssoUrl)).toBe(true);
      return requestIdFromRedirect(start.redirectUrl);
    };

    const bad = await begin();
    const wrongAud = await post(buildSamlResponse({ idp, audience: 'https://other.sp', recipient: acsUrl, inResponseTo: bad.id, email }), bad.relayState);
    expect(new URL(wrongAud.headers.get('location')!).searchParams.get('error')).toBe('wrong_audience');

    const good = await begin();
    const response = buildSamlResponse({ idp, audience: spEntityId, recipient: acsUrl, inResponseTo: good.id, email, attributes: { displayName: 'Sam L' } });
    const landed = await post(response, good.relayState);
    expect(landed.status).toBe(302);
    const code = new URL(landed.headers.get('location')!).searchParams.get('code')!;
    const session = ok(await call('POST', '/v1/auth/sso/exchange', { body: { code } }), 200).body;
    expect(session.user).toMatchObject({ email, fullName: 'Sam L' });
    expect(session.account.id).toBe(admin.accountId);

    const replay = await post(response, good.relayState);
    expect(replay.status).toBe(400);
  });
});

describe('IP allowlist', () => {
  it('refuses a list that locks the admin out, then blocks other addresses for sessions', async () => {
    const admin = await signup();
    const member = await addMember(admin);
    const from = (ip: string) => ({ 'x-forwarded-for': ip });

    const lockout = await admin.call('PUT', '/v1/admin/security/policy', { ipAllowlist: ['10.0.0.0/8', '2001:db8::/32'] }, from('192.168.1.10'));
    expect(lockout.status).toBe(400);
    expect(lockout.body.code).toBe('ip_allowlist_excludes_you');
    expect((await admin.call('PUT', '/v1/admin/security/policy', { ipAllowlist: ['not-a-cidr'] }, from('10.0.0.1'))).body.code).toBe('invalid_cidr');
    const saved = ok(await admin.call('PUT', '/v1/admin/security/policy', { ipAllowlist: ['10.1.2.3/8', '2001:db8::/32'] }, from('10.9.9.9')), 200).body;
    expect(saved.ipAllowlist).toEqual(['10.0.0.0/8', '2001:db8::/32']);

    ok(await member.call('GET', '/v1/me', undefined, from('10.2.3.4')), 200);
    ok(await member.call('GET', '/v1/me', undefined, from('2001:db8::42')), 200);
    const blocked = await member.call('GET', '/v1/me', undefined, from('203.0.113.7'));
    expect(blocked.status).toBe(403);
    expect(blocked.body.code).toBe('ip_not_allowed');
    expect((await admin.call('GET', '/v1/me')).status).toBe(403); // plain 127.0.0.1
    // New sessions from outside are refused as well.
    const login = await call('POST', '/v1/auth/login/password', { body: { email: admin.email, password: PASSWORD }, headers: from('203.0.113.7') });
    expect(login.status).toBe(403);

    ok(await admin.call('PUT', '/v1/admin/security/policy', { ipAllowlist: [] }, from('10.0.0.1')), 200);
    ok(await member.call('GET', '/v1/me', undefined, from('203.0.113.7')), 200);
  });
});

describe('breached-password check', () => {
  it('refuses a password listed by the range API and allows others', async () => {
    const user = await signup();
    const breached = 'Summer2024!breached';
    hibp.breached.add(createHash('sha1').update(breached).digest('hex').toUpperCase());
    const res = await user.call('POST', '/v1/auth/password/change', { currentPassword: PASSWORD, newPassword: breached });
    expect(res.status).toBe(400);
    expect(res.body.code).toBe('password_breached');
    ok(await user.call('POST', '/v1/auth/password/change', { currentPassword: PASSWORD, newPassword: 'a-fresh-unlisted-passphrase' }), 204);
  });
});
