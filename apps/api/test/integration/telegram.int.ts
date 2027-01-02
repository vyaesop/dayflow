/**
 * "Continue with Telegram" against an in-test OIDC provider: linking by a
 * proven email (new and existing users), later logins with Telegram alone,
 * and the ways an attempt must fail. Boots its own API because the shared
 * harness API runs without Telegram credentials.
 */
import { randomUUID } from 'node:crypto';
import { inject, afterAll, beforeAll, describe, expect, it } from 'vitest';
import { pkceChallenge, randomToken } from '../../src/modules/sso/oidc';
import { startFakeOidc, type FakeOidc } from '../support/fake-idp';
import { spawnApi, type SpawnedApi } from './spawn-api';

const PASSWORD = 'correct-horse-battery';
const WEB = 'https://app.dayflow.test';
let api: SpawnedApi;
let telegram: FakeOidc;

interface Res {
  status: number;
  body: any; // eslint-disable-line @typescript-eslint/no-explicit-any
}

async function call(method: string, path: string, body?: unknown, base = api.url, token?: string): Promise<Res> {
  const res = await fetch(`${base}${path}`, {
    method,
    headers: { ...(body === undefined ? {} : { 'content-type': 'application/json' }), ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
    redirect: 'manual',
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}

function ok(res: Res, status = 200) {
  if (res.status !== status) throw new Error(`Expected ${status}, got ${res.status}: ${JSON.stringify(res.body)}`);
  return res.body;
}

const newEmail = () => `tg-${randomUUID().slice(0, 8)}@example.test`;

/** App → Telegram → API callback. Returns where the browser ends up. */
async function browse(returnTo?: string): Promise<{ to: URL; callback: string; verifier: string }> {
  const verifier = randomToken(32);
  const { redirectUrl } = ok(await call('POST', '/v1/auth/telegram/start', { clientChallenge: pkceChallenge(verifier), returnTo }));
  const callback = (await fetch(redirectUrl, { redirect: 'manual' })).headers.get('location')!;
  expect(callback.startsWith(`${api.url}/v1/auth/telegram/callback?`)).toBe(true);
  const back = await fetch(callback, { redirect: 'manual' });
  expect(back.status).toBe(302);
  return { to: new URL(back.headers.get('location')!), callback, verifier };
}

/** Signs in as the Telegram user `who` (the fake provider derives `sub` from it). */
async function telegramLogin(who: string, name?: string) {
  telegram.user = { email: who, name };
  const { to, verifier } = await browse();
  return ok(await call('POST', '/v1/auth/telegram/exchange', { code: to.searchParams.get('code'), codeVerifier: verifier }));
}

async function verifyEmail(email: string, telegramToken?: string): Promise<Res> {
  const otp = ok(await call('POST', '/v1/auth/otp/request', { email, purpose: 'login' }));
  return call('POST', '/v1/auth/otp/verify', { email, code: otp.devCode, telegramToken });
}

async function signup(email: string, telegramToken?: string) {
  const { signupToken } = ok(await verifyEmail(email, telegramToken));
  return ok(await call('POST', '/v1/auth/signup/complete', { signupToken, fullName: 'Tele Gram', password: PASSWORD }), 201);
}

beforeAll(async () => {
  telegram = await startFakeOidc();
  api = await spawnApi({
    TELEGRAM_CLIENT_ID: telegram.clientId,
    TELEGRAM_CLIENT_SECRET: telegram.clientSecret,
    TELEGRAM_ISSUER: telegram.issuer,
    CORS_ORIGINS: WEB,
  });
}, 240_000);

afterAll(async () => {
  await api?.stop();
  await telegram?.close();
});

describe('Telegram login', () => {
  it('is advertised only where it is configured, and Google login is gone', async () => {
    expect(ok(await call('GET', '/v1/auth/providers'))).toEqual({ telegram: true });
    const shared = inject('apiUrl');
    expect(ok(await call('GET', '/v1/auth/providers', undefined, shared))).toEqual({ telegram: false });
    const refused = await call('POST', '/v1/auth/telegram/start', { clientChallenge: pkceChallenge('x') }, shared);
    expect(refused.body.code).toBe('telegram_not_configured');
    expect((await call('POST', '/v1/auth/google', { idToken: 'x' })).status).toBe(404);
  });

  it('signs a new user up through a proven email, then logs in with Telegram alone', async () => {
    const email = newEmail();
    const first = await telegramLogin(email, 'Abebe Bikila');
    expect(first).toMatchObject({ status: 'email_required', fullName: 'Abebe Bikila' });
    const session = await signup(email, first.linkToken);

    const again = await telegramLogin(email);
    expect(again).toMatchObject({ status: 'existing', accounts: [{ id: session.account.id }] });
    const login = ok(await call('POST', '/v1/auth/login/select', { selectToken: again.selectToken, accountId: session.account.id }));
    expect(login.user.id).toBe(session.user.id);
    const sessions = ok(await call('GET', '/v1/me/sessions', undefined, api.url, login.accessToken));
    expect(sessions.find((s: { current: boolean }) => s.current).authMethod).toBe('telegram');
  });

  it('links an existing email user, and a new Telegram replaces the old one', async () => {
    const email = newEmail();
    const user = await signup(email);
    const a = `a-${email}`;
    const b = `b-${email}`;
    expect(ok(await verifyEmail(email, (await telegramLogin(a)).linkToken)).status).toBe('existing');
    expect((await telegramLogin(a)).accounts[0].id).toBe(user.account.id);

    ok(await verifyEmail(email, (await telegramLogin(b)).linkToken));
    expect((await telegramLogin(b)).status).toBe('existing');
    expect((await telegramLogin(a)).status).toBe('email_required');
  });

  it('refuses to move a linked Telegram account to another user', async () => {
    const who = newEmail();
    const stale = await telegramLogin(who);
    await signup(who, stale.linkToken);
    const other = newEmail();
    await signup(other);
    const res = await verifyEmail(other, stale.linkToken);
    expect(res.status).toBe(409);
    expect(res.body.code).toBe('telegram_in_use');

    // The same race one step later: both signup tokens were issued before either user existed.
    const [e1, e2] = [newEmail(), newEmail()];
    const { linkToken } = await telegramLogin(`race-${e1}`);
    const t1 = ok(await verifyEmail(e1, linkToken)).signupToken;
    const t2 = ok(await verifyEmail(e2, linkToken)).signupToken;
    ok(await call('POST', '/v1/auth/signup/complete', { signupToken: t1, fullName: 'One', password: PASSWORD }), 201);
    const lost = await call('POST', '/v1/auth/signup/complete', { signupToken: t2, fullName: 'Two', password: PASSWORD });
    expect(lost.status).toBe(409);
    expect(lost.body.code).toBe('telegram_in_use');
  });

  it('does not accept other tokens as a link token', async () => {
    const email = newEmail();
    const { signupToken } = ok(await verifyEmail(email));
    for (const bad of ['garbage', signupToken]) {
      const res = await verifyEmail(email, bad);
      expect(res.status).toBe(401);
      expect(res.body.code).toBe('telegram_link_expired');
    }
  });

  it('makes the state and the code single use and checks the PKCE verifier', async () => {
    telegram.user = { email: newEmail() };
    const { to, callback, verifier } = await browse();
    expect((await fetch(callback, { redirect: 'manual' })).status).toBe(400);
    const code = to.searchParams.get('code');
    ok(await call('POST', '/v1/auth/telegram/exchange', { code, codeVerifier: verifier }));
    expect((await call('POST', '/v1/auth/telegram/exchange', { code, codeVerifier: verifier })).status).toBe(401);

    const stolen = await browse();
    const res = await call('POST', '/v1/auth/telegram/exchange', { code: stolen.to.searchParams.get('code'), codeVerifier: randomToken(32) });
    expect(res.body.code).toBe('invalid_code_verifier');
  });

  it('accepts a missing nonce but not a wrong one, a wrong audience or an expired token', async () => {
    telegram.user = { email: newEmail() };
    telegram.tamper = { nonce: undefined };
    expect((await browse()).to.searchParams.get('code')).toBeTruthy();
    for (const tamper of [{ nonce: 'other' }, { nonce: '' }, { aud: 'another-bot' }, { exp: 1 }, { iss: 'https://evil.test' }]) {
      telegram.tamper = tamper;
      const { to } = await browse();
      expect(to.searchParams.get('code')).toBeNull();
      expect(to.searchParams.get('error')).toBe('telegram_error');
    }
  });

  it('returns only to the app or a trusted web origin', async () => {
    telegram.user = { email: newEmail() };
    expect((await browse()).to.href.startsWith('dayflow:///telegram/callback?code=')).toBe(true);
    expect((await browse(`${WEB}/#/telegram/callback`)).to.href.startsWith(`${WEB}/#/telegram/callback?code=`)).toBe(true);
    for (const returnTo of ['https://evil.test/telegram/callback', `${WEB}/telegram/callback`, `${WEB}.evil.test/telegram/callback`]) {
      const res = await call('POST', '/v1/auth/telegram/start', { clientChallenge: pkceChallenge('x'), returnTo });
      expect(res.body.code).toBe('invalid_return_url');
    }
  });

  it('reports a cancelled sign-in to the app', async () => {
    const { redirectUrl } = ok(await call('POST', '/v1/auth/telegram/start', { clientChallenge: pkceChallenge('x') }));
    const state = new URL(redirectUrl).searchParams.get('state')!;
    const back = await fetch(`${api.url}/v1/auth/telegram/callback?state=${state}&error=access_denied`, { redirect: 'manual' });
    expect(new URL(back.headers.get('location')!).searchParams.get('error')).toBe('access_denied');
  });
});
