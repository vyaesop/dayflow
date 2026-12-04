/**
 * Realtime connections re-check access like HTTP requests do: a revoked
 * session, a deactivated member or an address outside the account's IP
 * allowlist is disconnected — at once on a revocation (access-change signal
 * over LISTEN/NOTIFY), and on the next subscribe otherwise.
 */
import { afterAll, describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, request, signup, type Session } from './client';
import { connectLive, type Live } from './ws';

afterAll(async () => {
  await db().end();
});

function closed(live: Live, timeoutMs = 8_000): Promise<{ code: number; reason: string }> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`socket still open after ${timeoutMs}ms`)), timeoutMs);
    live.socket.once('close', (code, reason) => {
      clearTimeout(timer);
      resolve({ code, reason: reason.toString() });
    });
  });
}

async function boardOf(owner: Session): Promise<string> {
  const ws = expectStatus(await owner.call('GET', '/v1/workspaces'), 200).body;
  return expectStatus(await owner.call('POST', '/v1/boards', { workspaceId: ws[0].id, name: 'Live access', template: 'blank' }), 201).body.id;
}

describe('realtime access re-checks', () => {
  it('disconnects a session as soon as it is revoked, and refuses a revoked token outright', async () => {
    const alice = await signup();
    const boardId = await boardOf(alice);
    const login = expectStatus(await request('POST', '/v1/auth/login/password', { body: { email: alice.email, password: 'correct-horse-battery' } }), 200).body;
    const other = login.session;

    const live = await connectLive(other.accessToken);
    await live.subscribe(boardId);
    const done = closed(live);
    expectStatus(await alice.call('DELETE', `/v1/me/sessions/${other.sessionId}`), 204);
    const { code, reason } = await done;
    expect(code).toBe(4401);
    expect(reason).toBe('session_revoked');
    expect(live.frames.some((f) => f.type === 'error' && f.code === 'session_revoked')).toBe(true);

    // The still-unexpired access token cannot open a new connection either.
    await expect(connectLive(other.accessToken)).rejects.toThrow();

    // The current session's own connection is untouched by revoke-others.
    const mine = await connectLive(alice.accessToken);
    expectStatus(await alice.call('POST', '/v1/me/sessions/revoke-others'), 201);
    await new Promise((r) => setTimeout(r, 500));
    expect((await mine.subscribe(boardId)).type).toBe('subscribed');
    await mine.close();
  });

  it('disconnects a member who is deactivated', async () => {
    const admin = await signup();
    const boardId = await boardOf(admin);
    const bob = await addMember(admin, 'member');
    const live = await connectLive(bob.accessToken);
    await live.subscribe(boardId);
    const done = closed(live);
    expectStatus(await admin.call('POST', `/v1/members/${bob.userId}/deactivate`), 201);
    const { code, reason } = await done;
    expect(code).toBe(4401);
    expect(['membership_inactive', 'session_revoked']).toContain(reason);
  });

  it('closes a connection whose address the IP allowlist no longer admits (checked on subscribe)', async () => {
    const admin = await signup();
    const boardId = await boardOf(admin);
    const live = await connectLive(admin.accessToken);
    expect((await live.subscribe(boardId)).type).toBe('subscribed');

    // The API refuses an allowlist that excludes the saving admin, so change it underneath.
    await db().query(
      `insert into account_security_policies (account_id, require_2fa, ip_allowlist, updated_at)
       values ($1, false, '{10.0.0.0/8}', now())
       on conflict (account_id) do update set ip_allowlist = excluded.ip_allowlist`,
      [admin.accountId],
    );
    const done = closed(live);
    live.send({ action: 'subscribe', boardId });
    const { code, reason } = await done;
    expect(code).toBe(4403);
    expect(reason).toBe('ip_not_allowed');
  });
});
