import { randomUUID } from 'node:crypto';
import { Pool } from 'pg';
import { inject } from 'vitest';

/** Thin JSON client over the API under test. Non-2xx responses resolve, they do not throw. */
export interface ApiResponse<T = any> {
  status: number;
  body: T;
  headers: Headers;
}

export interface Session {
  accessToken: string;
  refreshToken: string;
  userId: string;
  accountId: string;
  email: string;
  /** Calls the API as this user. */
  call: <T = any>(method: string, path: string, body?: unknown, headers?: Record<string, string>) => Promise<ApiResponse<T>>;
}

export function apiUrl(): string {
  return inject('apiUrl');
}

export async function request<T = any>(
  method: string,
  path: string,
  options: { body?: unknown; token?: string; headers?: Record<string, string> } = {},
): Promise<ApiResponse<T>> {
  const headers: Record<string, string> = { ...(options.headers ?? {}) };
  if (options.body !== undefined) headers['content-type'] = 'application/json';
  if (options.token) headers.authorization = `Bearer ${options.token}`;
  const res = await fetch(`${apiUrl()}${path.startsWith('/') ? path : `/${path}`}`, {
    method,
    headers,
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
  });
  const text = await res.text();
  let body: any = text;
  try {
    body = text ? JSON.parse(text) : null;
  } catch {
    // non-JSON (CSV, HTML) stays text
  }
  return { status: res.status, body, headers: res.headers };
}

/** Fails the test with the response body when the status is not the expected one. */
export function expectStatus<T>(res: ApiResponse<T>, status: number): ApiResponse<T> {
  if (res.status !== status) {
    throw new Error(`Expected HTTP ${status}, got ${res.status}: ${JSON.stringify(res.body)}`);
  }
  return res;
}

function sessionFrom(email: string, body: any): Session {
  const accessToken: string = body.accessToken;
  const session: Session = {
    accessToken,
    refreshToken: body.refreshToken,
    userId: body.user.id,
    accountId: body.account.id,
    email,
    call: (method, path, reqBody, headers) => request(method, path, { body: reqBody, token: accessToken, headers }),
  };
  return session;
}

/** Signs up a brand-new user (and account) through the OTP flow. */
export async function signup(options: { email?: string; fullName?: string } = {}): Promise<Session> {
  const email = options.email ?? `user-${randomUUID().slice(0, 8)}@example.test`;
  const otp = expectStatus(await request('POST', '/v1/auth/otp/request', { body: { email, purpose: 'signup' } }), 200);
  const verify = expectStatus(
    await request('POST', '/v1/auth/otp/verify', { body: { email, code: otp.body.devCode } }),
    200,
  );
  const done = expectStatus(
    await request('POST', '/v1/auth/signup/complete', {
      body: {
        signupToken: verify.body.signupToken,
        fullName: options.fullName ?? 'Test User',
        password: 'correct-horse-battery',
        useFor: 'work',
      },
    }),
    201,
  );
  return sessionFrom(email, done.body);
}

/** Invites `email` into `admin`'s account and returns a session for the new member in that account. */
export async function addMember(admin: Session, role: 'admin' | 'member' | 'viewer' | 'guest' = 'member'): Promise<Session> {
  const email = `member-${randomUUID().slice(0, 8)}@example.test`;
  const invite = expectStatus(await admin.call('POST', '/v1/invitations', { email, role }), 201);
  const token = String(invite.body.devLink).split('/').pop()!;
  const newcomer = await signup({ email });
  expectStatus(await newcomer.call('POST', '/v1/invitations/accept', { token }), 201);
  const switched = expectStatus(await newcomer.call('POST', '/v1/auth/switch', { accountId: admin.accountId }), 200);
  return sessionFrom(email, switched.body);
}

/** Direct database access for assertions the API does not expose. */
let pool: Pool | null = null;
export function db(): Pool {
  pool ??= new Pool({ connectionString: inject('databaseUrl'), max: 2 });
  return pool;
}

/** Polls `check` until it returns a truthy value (for async workers). */
export async function eventually<T>(check: () => Promise<T | null | undefined | false>, timeoutMs = 10_000): Promise<T> {
  const deadline = Date.now() + timeoutMs;
  let last: unknown;
  while (Date.now() < deadline) {
    try {
      const value = await check();
      if (value) return value;
    } catch (err) {
      last = err;
    }
    await new Promise((r) => setTimeout(r, 150));
  }
  throw new Error(`Condition not met within ${timeoutMs}ms${last ? `: ${String(last)}` : ''}`);
}
