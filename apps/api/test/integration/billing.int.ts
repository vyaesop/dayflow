import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, signup, type Session } from './client';
import { spawnApi, type SpawnedApi } from './spawn-api';

/** The shared API runs with billing off; this one enforces plans. Both accept the same tokens. */
let api: SpawnedApi;
beforeAll(async () => {
  api = await spawnApi({ BILLING_MODE: 'demo', BILLING_PRICE_MONTH: '1000', BILLING_PRICE_YEAR: '10000' });
});
afterAll(async () => {
  await api?.stop('SIGKILL');
});

async function call(s: Session, method: string, path: string, body?: unknown) {
  const res = await fetch(`${api.url}${path}`, {
    method,
    headers: { authorization: `Bearer ${s.accessToken}`, ...(body ? { 'content-type': 'application/json' } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, body: (await res.json()) as any, headers: res.headers };
}
const overview = async (s: Session) => expectStatus(await call(s, 'GET', '/v1/billing'), 200).body;
const invite = (s: Session, role: string) => call(s, 'POST', '/v1/invitations', { email: `i-${Math.random().toString(36).slice(2)}@example.test`, role });
const buy = async (s: Session, seats: number, interval = 'month') => {
  const invoice = expectStatus(await call(s, 'POST', '/v1/billing/checkout', { seats, interval }), 201).body;
  return expectStatus(await call(s, 'POST', `/v1/billing/invoices/${invoice.id}/pay-demo`), 200).body;
};

describe('billing', () => {
  it('is off by default: no limits and nothing to buy', async () => {
    const admin = await signup();
    expect(expectStatus(await admin.call('GET', '/v1/billing'), 200).body).toEqual({ mode: 'off' });
    expectStatus(await admin.call('POST', '/v1/billing/trial'), 404);
    for (let i = 0; i < 4; i++) await addMember(admin, 'member');
  });

  it('limits seats on Free wherever one is taken, but never viewers and guests', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    const viewer = await addMember(admin, 'viewer');
    // Invited while a seat was free, accepted after it was gone.
    const late = expectStatus(await invite(admin, 'member'), 201).body;
    await addMember(admin, 'member');
    expect((await overview(admin)).seats).toEqual({ used: 3, limit: 3 });

    const refused = await invite(admin, 'member');
    expect([refused.status, refused.body.code, refused.body.limit]).toEqual([402, 'plan_limit_seats', 3]);
    expectStatus(await invite(admin, 'viewer'), 201);
    expectStatus(await call(admin, 'PATCH', `/v1/members/${viewer.userId}`, { role: 'member' }), 402);
    const newcomer = await signup();
    expectStatus(await call(newcomer, 'POST', '/v1/invitations/accept', { token: String(late.devLink).split('/').pop() }), 402);

    // A promoted member keeps the seat they already have.
    expectStatus(await call(admin, 'PATCH', `/v1/members/${member.userId}`, { role: 'admin' }), 200);
    expectStatus(await call(member, 'PATCH', `/v1/members/${viewer.userId}`, { role: 'guest' }), 200);
  });

  it('limits boards on Free, and restoring cannot get around it', async () => {
    const admin = await signup(); // comes with one board
    const ws = expectStatus(await admin.call('GET', '/v1/workspaces'), 200).body[0].id;
    const create = () => call(admin, 'POST', '/v1/boards', { workspaceId: ws, name: 'B' });
    const first = expectStatus(await create(), 201).body.id;
    expectStatus(await call(admin, 'POST', `/v1/boards/${first}/archive`), 201);
    for (let i = 0; i < 4; i++) expectStatus(await create(), 201);
    expect((await create()).body.code).toBe('plan_limit_boards');
    expectStatus(await call(admin, 'POST', `/v1/boards/${first}/restore`), 402);
    expectStatus(await call(admin, 'POST', '/v1/billing/trial'), 200);
    expectStatus(await call(admin, 'POST', `/v1/boards/${first}/restore`), 201);
  });

  it('two people cannot take the last seat at once', async () => {
    const admin = await signup();
    await addMember(admin, 'member');
    const a = await addMember(admin, 'viewer');
    const b = await addMember(admin, 'viewer');
    const results = await Promise.all([a, b].map((v) => call(admin, 'PATCH', `/v1/members/${v.userId}`, { role: 'member' })));
    expect(results.map((r) => r.status).sort()).toEqual([200, 402]);
  });

  it('gives one trial, then Free again with everyone still in', async () => {
    const admin = await signup();
    expect(expectStatus(await call(admin, 'POST', '/v1/billing/trial'), 200).body).toMatchObject({ plan: 'pro', trial: true, trialAvailable: false, seats: { limit: null } });
    for (let i = 0; i < 4; i++) await addMember(admin, 'member');
    await db().query(`update account_billing set current_period_end = now() - interval '1 second' where account_id = $1`, [admin.accountId]);
    expect(await overview(admin)).toMatchObject({ plan: 'free', seats: { used: 5, limit: 3 } });
    expectStatus(await invite(admin, 'member'), 402);
    expectStatus(await call(admin, 'POST', '/v1/billing/trial'), 409);
  });

  it('buys, extends and adds seats; an invoice applies once', async () => {
    const admin = await signup();
    await addMember(admin, 'member');
    expectStatus(await call(admin, 'POST', '/v1/billing/checkout', { seats: 1, interval: 'month' }), 400);
    expectStatus(await call(admin, 'POST', '/v1/billing/seats', { seats: 9 }), 400);

    const stale = expectStatus(await call(admin, 'POST', '/v1/billing/checkout', { seats: 2, interval: 'year' }), 201).body;
    expect(stale.amountMinor).toBe(20000);
    const bought = await buy(admin, 4);
    expect(bought).toMatchObject({ plan: 'pro', trial: false, seats: { used: 2, limit: 4 } });
    expect(bought.invoices).toHaveLength(1);
    expect(bought.invoices[0]).toMatchObject({ number: 'INV-0002', status: 'paid', amountMinor: 4000 });
    expectStatus(await call(admin, 'POST', `/v1/billing/invoices/${stale.id}/pay-demo`), 409);
    const again = expectStatus(await call(admin, 'POST', `/v1/billing/invoices/${bought.invoices[0].id}/pay-demo`), 200).body;
    expect(again.periodEnd).toBe(bought.periodEnd);

    const extra = expectStatus(await call(admin, 'POST', '/v1/billing/seats', { seats: 6 }), 201).body;
    expect(extra.amountMinor).toBe(2000);
    const more = expectStatus(await call(admin, 'POST', `/v1/billing/invoices/${extra.id}/pay-demo`), 200).body;
    expect(more).toMatchObject({ periodEnd: bought.periodEnd, seats: { limit: 6 } });

    expectStatus(await call(admin, 'POST', '/v1/billing/checkout', { seats: 10, interval: 'month' }), 400);
    expect(Date.parse((await buy(admin, 6)).periodEnd)).toBeGreaterThan(Date.parse(bought.periodEnd) + 27 * 86_400_000);
  });

  it('is for admins, and only for their own account', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    const outsider = await signup();
    const invoice = expectStatus(await call(admin, 'POST', '/v1/billing/checkout', { seats: 3, interval: 'month' }), 201).body;
    expectStatus(await call(member, 'GET', '/v1/billing'), 403);
    expectStatus(await call(member, 'POST', '/v1/billing/trial'), 403);
    expectStatus(await call(member, 'POST', `/v1/billing/invoices/${invoice.id}/pay-demo`), 403);
    expectStatus(await call(outsider, 'POST', `/v1/billing/invoices/${invoice.id}/pay-demo`), 404);
    expect((await overview(admin)).plan).toBe('free');
  });
});
