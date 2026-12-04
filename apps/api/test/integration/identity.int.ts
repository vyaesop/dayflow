/**
 * Identity & security flows against the shared API: sessions, 2FA, password
 * policy, audit log, SCIM provisioning. SSO, domain verification, IP
 * allowlists and the breached-password check need extra API configuration
 * and live in sso.int.ts.
 */
import { randomUUID } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { base32Decode, totp } from '../../src/modules/security/totp';
import { addMember, apiUrl, db, expectStatus, request, signup, type Session } from './client';

const PASSWORD = 'correct-horse-battery';

async function passwordLogin(email: string, password = PASSWORD, headers: Record<string, string> = {}) {
  return request('POST', '/v1/auth/login/password', { body: { email, password }, headers });
}

function as(token: string) {
  return (method: string, path: string, body?: unknown) => request(method, path, { body, token });
}

/** A code for the next time step: the step used to enable 2FA cannot be replayed. */
function codeAt(secret: string, offsetSteps: number): string {
  return totp(base32Decode(secret), Date.now() + offsetSteps * 30_000);
}

describe('sessions', () => {
  it('lists sessions, revokes one (its access token dies at once) and the others', async () => {
    const alice = await signup();
    const second = expectStatus(await passwordLogin(alice.email), 200).body;
    expect(second.status).toBe('ok');
    const other = second.session;
    expect(other.sessionId).toBeTruthy();

    const list = expectStatus(await alice.call('GET', '/v1/me/sessions'), 200).body;
    expect(list.length).toBeGreaterThanOrEqual(2);
    const current = list.find((s: { current: boolean }) => s.current);
    expect(current.authMethod).toBe('signup');
    expect(list.find((s: { id: string }) => s.id === other.sessionId).authMethod).toBe('password');

    expectStatus(await as(other.accessToken)('GET', '/v1/me'), 200);
    expectStatus(await alice.call('DELETE', `/v1/me/sessions/${other.sessionId}`), 204);
    const after = await as(other.accessToken)('GET', '/v1/me');
    expect(after.status).toBe(401);
    expect(after.body.code).toBe('session_revoked');
    expect((await request('POST', '/v1/auth/refresh', { body: { refreshToken: other.refreshToken } })).status).toBe(401);

    const third = expectStatus(await passwordLogin(alice.email), 200).body.session;
    const res = expectStatus(await alice.call('POST', '/v1/me/sessions/revoke-others'), 201).body;
    expect(res.revoked).toBeGreaterThanOrEqual(1);
    expect((await as(third.accessToken)('GET', '/v1/me')).status).toBe(401);
    expectStatus(await alice.call('GET', '/v1/me'), 200);
  });

  it('lets an admin sign a member out everywhere, and a removed member is out at once', async () => {
    const admin = await signup();
    const bob = await addMember(admin, 'member');
    expectStatus(await bob.call('GET', '/v1/me'), 200);
    expect((await bob.call('POST', `/v1/admin/members/${admin.userId}/sessions/revoke`)).status).toBe(403);
    const r = expectStatus(await admin.call('POST', `/v1/admin/members/${bob.userId}/sessions/revoke`), 201).body;
    expect(r.revoked).toBeGreaterThanOrEqual(1);
    expect((await bob.call('GET', '/v1/me')).status).toBe(401);

    const carol = await addMember(admin, 'member');
    expectStatus(await admin.call('DELETE', `/v1/members/${carol.userId}`), 200);
    expect((await carol.call('GET', '/v1/me')).status).toBe(401);
  });

  it('applies a role change on the next request, not at token expiry', async () => {
    const admin = await signup();
    const dan = await addMember(admin, 'admin');
    expectStatus(await dan.call('GET', '/v1/admin/audit-log'), 200);
    expectStatus(await admin.call('PATCH', `/v1/members/${dan.userId}`, { role: 'member' }), 200);
    expect((await dan.call('GET', '/v1/admin/audit-log')).status).toBe(403);
  });

  it("lists the account's sessions for admins, revokes one, and shows last activity and 2FA per member", async () => {
    const admin = await signup();
    const bob = await addMember(admin, 'member');
    expectStatus(await bob.call('GET', '/v1/me'), 200);

    expect((await bob.call('GET', '/v1/admin/sessions')).status).toBe(403);
    const sessions = expectStatus(await admin.call('GET', '/v1/admin/sessions'), 200).body;
    const bobs = sessions.find((s: { userId: string }) => s.userId === bob.userId);
    expect(bobs).toMatchObject({ email: bob.email, current: false, accountId: admin.accountId });
    expect(sessions.some((s: { current: boolean; userId: string }) => s.current && s.userId === admin.userId)).toBe(true);

    // Another account's admin cannot see or revoke it.
    const outsider = await signup();
    expect(JSON.stringify(expectStatus(await outsider.call('GET', '/v1/admin/sessions'), 200).body)).not.toContain(bob.userId);
    expect((await outsider.call('DELETE', `/v1/admin/sessions/${bobs.id}`)).status).toBe(404);

    expectStatus(await admin.call('DELETE', `/v1/admin/sessions/${bobs.id}`), 204);
    expect((await bob.call('GET', '/v1/me')).status).toBe(401);

    const directory = expectStatus(await admin.call('GET', '/v1/members'), 200).body;
    const row = directory.members.find((m: { userId: string }) => m.userId === bob.userId);
    expect(row).toMatchObject({ lastActiveAt: expect.any(String), twoFactor: false });

    const policy = expectStatus(await admin.call('GET', '/v1/admin/security/policy'), 200).body;
    expect(policy.passwordPolicy).toMatchObject({ minLength: expect.any(Number), historyCount: expect.any(Number) });
  });
});

describe('two-factor authentication', () => {
  it('enrolls, challenges password logins, accepts TOTP and one-time recovery codes, and disables', async () => {
    const user = await signup();
    const enroll = expectStatus(await user.call('POST', '/v1/me/2fa/enroll'), 200).body;
    expect(enroll.otpauthUri).toMatch(/^otpauth:\/\/totp\//);
    expect((await user.call('POST', '/v1/me/2fa/enable', { code: '000000' })).status).toBe(400);
    const enabled = expectStatus(await user.call('POST', '/v1/me/2fa/enable', { code: codeAt(enroll.secret, 0) }), 200).body;
    expect(enabled.recoveryCodes).toHaveLength(10);
    expect(expectStatus(await user.call('GET', '/v1/me/2fa'), 200).body).toMatchObject({ enabled: true, recoveryCodesRemaining: 10 });

    const step1 = expectStatus(await passwordLogin(user.email), 200).body;
    expect(step1.status).toBe('2fa_required');
    expect(step1.session).toBeUndefined();
    const wrong = await request('POST', '/v1/auth/login/2fa', { body: { challengeToken: step1.challengeToken, code: '123456' } });
    expect(wrong.status).toBe(400);
    const ok = expectStatus(
      await request('POST', '/v1/auth/login/2fa', { body: { challengeToken: step1.challengeToken, code: codeAt(enroll.secret, 1) } }),
      200,
    ).body;
    expect(ok.status).toBe('ok');
    expectStatus(await as(ok.session.accessToken)('GET', '/v1/me'), 200);
    // The same code (time step) is never accepted twice.
    const replay = await request('POST', '/v1/auth/login/2fa', { body: { challengeToken: step1.challengeToken, code: codeAt(enroll.secret, 1) } });
    expect(replay.status).toBe(400);

    const recovery = enabled.recoveryCodes[0];
    const step2 = expectStatus(await passwordLogin(user.email), 200).body;
    expectStatus(await request('POST', '/v1/auth/login/2fa', { body: { challengeToken: step2.challengeToken, code: recovery } }), 200);
    const step3 = expectStatus(await passwordLogin(user.email), 200).body;
    expect((await request('POST', '/v1/auth/login/2fa', { body: { challengeToken: step3.challengeToken, code: recovery } })).status).toBe(400);

    expect((await user.call('POST', '/v1/me/2fa/disable', { password: 'wrong-password' })).status).toBe(400);
    expectStatus(await user.call('POST', '/v1/me/2fa/disable', { password: PASSWORD }), 204);
    expect(expectStatus(await passwordLogin(user.email), 200).body.status).toBe('ok');

    const { rows } = await db().query('select action from audit_log where actor_user_id = $1', [user.userId]);
    const actions = rows.map((r) => r.action);
    expect(actions).toEqual(expect.arrayContaining(['auth.2fa.enabled', 'auth.2fa.failed', 'auth.2fa.recovery_code_used', 'auth.2fa.disabled']));
  });

  it('locks the second factor after repeated wrong codes', async () => {
    const user = await signup();
    const enroll = expectStatus(await user.call('POST', '/v1/me/2fa/enroll'), 200).body;
    expectStatus(await user.call('POST', '/v1/me/2fa/enable', { code: codeAt(enroll.secret, 0) }), 200);
    const { challengeToken } = expectStatus(await passwordLogin(user.email), 200).body;
    for (let i = 0; i < 5; i++) {
      await request('POST', '/v1/auth/login/2fa', { body: { challengeToken, code: '000001' } });
    }
    const locked = await request('POST', '/v1/auth/login/2fa', { body: { challengeToken, code: codeAt(enroll.secret, 1) } });
    expect(locked.status).toBe(429);
  });

  it('makes password logins into a require-2FA account set up 2FA first', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    expectStatus(await admin.call('PUT', '/v1/admin/security/policy', { require2fa: true }), 200);

    // The member has their own account too, so the password login offers a choice.
    const login = expectStatus(await passwordLogin(member.email), 200).body;
    expect(login.status).toBe('choose');
    const select = await request('POST', '/v1/auth/login/select', { body: { selectToken: login.selectToken, accountId: admin.accountId } });
    expect(select.status).toBe(403);
    expect(select.body.code).toBe('2fa_setup_required');
    const setup = expectStatus(await request('POST', '/v1/auth/login/2fa/setup', { body: { challengeToken: select.body.challengeToken } }), 200).body;
    const done = expectStatus(
      await request('POST', '/v1/auth/login/2fa', { body: { challengeToken: select.body.challengeToken, code: codeAt(setup.secret, 0) } }),
      200,
    ).body;
    expect(done.status).toBe('ok');
    expect(done.session.account.id).toBe(admin.accountId);
    expect(done.recoveryCodes).toHaveLength(10);

    // OTP (email) logins are not password logins and are not challenged.
    const otp = expectStatus(await request('POST', '/v1/auth/otp/request', { body: { email: member.email, purpose: 'login' } }), 200).body;
    const verify = expectStatus(await request('POST', '/v1/auth/otp/verify', { body: { email: member.email, code: otp.devCode } }), 200).body;
    expectStatus(await request('POST', '/v1/auth/login/select', { body: { selectToken: verify.selectToken, accountId: admin.accountId } }), 200);
  });
});

describe('password policy', () => {
  it('refuses reuse of the current and recent passwords, keeps this session and signs out others', async () => {
    const user = await signup();
    const other = expectStatus(await passwordLogin(user.email), 200).body.session;
    expect((await user.call('POST', '/v1/auth/password/change', { currentPassword: PASSWORD, newPassword: PASSWORD })).body.code).toBe('password_reused');
    expectStatus(await user.call('POST', '/v1/auth/password/change', { currentPassword: PASSWORD, newPassword: 'second-password-42' }), 204);
    expectStatus(await user.call('GET', '/v1/me'), 200);
    expect((await as(other.accessToken)('GET', '/v1/me')).status).toBe(401);
    expectStatus(await user.call('POST', '/v1/auth/password/change', { currentPassword: 'second-password-42', newPassword: 'third-password-42' }), 204);
    const back = await user.call('POST', '/v1/auth/password/change', { currentPassword: 'third-password-42', newPassword: PASSWORD });
    expect(back.status).toBe(400);
    expect(back.body.code).toBe('password_reused');
  });
});

describe('audit log', () => {
  it('records security events, filters, paginates by keyset, exports CSV, and is admin-only and append-only', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    await passwordLogin(admin.email, 'not-the-password');
    expectStatus(await admin.call('PATCH', `/v1/members/${member.userId}`, { role: 'viewer' }), 200);
    const ws = expectStatus(await admin.call('GET', '/v1/workspaces'), 200).body;
    const board = expectStatus(await admin.call('POST', '/v1/boards', { workspaceId: ws[0].id, name: 'Audit board' }), 201).body;
    expectStatus(await admin.call('GET', `/v1/boards/${board.id}/export.csv`), 200);
    expectStatus(await admin.call('POST', '/v1/admin/account/deletion'), 201);
    expectStatus(await admin.call('DELETE', '/v1/admin/account/deletion'), 200);

    expect((await member.call('GET', '/v1/admin/audit-log')).status).toBe(403);
    const all = expectStatus(await admin.call('GET', '/v1/admin/audit-log?limit=200'), 200).body;
    const actions = all.entries.map((e: { action: string }) => e.action);
    expect(actions).toEqual(
      expect.arrayContaining([
        'auth.login.succeeded',
        'auth.login.failed',
        'member.invited',
        'member.role_changed',
        'export.board_csv',
        'account.deletion_scheduled',
        'account.deletion_cancelled',
      ]),
    );
    const failed = all.entries.find((e: { action: string }) => e.action === 'auth.login.failed');
    expect(failed.metadata).toMatchObject({ method: 'password', reason: 'invalid_credentials' });
    expect(failed.ip).toBeTruthy();

    const auth = expectStatus(await admin.call('GET', '/v1/admin/audit-log?action=auth.*'), 200).body;
    expect(auth.entries.every((e: { action: string }) => e.action.startsWith('auth.'))).toBe(true);
    const byActor = expectStatus(await admin.call('GET', `/v1/admin/audit-log?actorUserId=${member.userId}`), 200).body;
    expect(byActor.entries.every((e: { actorUserId: string }) => e.actorUserId === member.userId)).toBe(true);
    const future = expectStatus(await admin.call('GET', `/v1/admin/audit-log?from=${new Date(Date.now() + 3_600_000).toISOString()}`), 200).body;
    expect(future.entries).toHaveLength(0);

    const p1 = expectStatus(await admin.call('GET', '/v1/admin/audit-log?limit=2'), 200).body;
    expect(p1.entries).toHaveLength(2);
    const p2 = expectStatus(await admin.call('GET', `/v1/admin/audit-log?limit=2&cursor=${p1.nextCursor}`), 200).body;
    expect(p2.entries[0].id).toBeLessThan(p1.entries[1].id);

    const csv = expectStatus(await admin.call('GET', '/v1/admin/audit-log/export.csv?action=member.*'), 200);
    expect(csv.headers.get('content-type')).toContain('text/csv');
    const lines = String(csv.body).trim().split('\r\n');
    expect(lines[0]).toBe('id,created_at,action,actor_type,actor_user_id,target_type,target_id,ip,user_agent,request_id,metadata');
    expect(lines.slice(1).some((l) => l.includes('member.role_changed'))).toBe(true);

    await expect(db().query(`update audit_log set action = 'x' where account_id = $1`, [admin.accountId])).rejects.toThrow(/append-only/);
  });
});

describe('SCIM 2.0', () => {
  async function scimSetup(): Promise<{ admin: Session; scim: (method: string, path: string, body?: unknown) => Promise<{ status: number; headers: Headers; body: any }> }> {
    const admin = await signup();
    const issued = expectStatus(await admin.call('POST', '/v1/admin/scim/token'), 201).body;
    expect(issued.token).toMatch(/^dfs_/);
    // Raw fetch: IdPs send application/scim+json, which must be parsed too.
    const scim = async (method: string, path: string, body?: unknown) => {
      const res = await fetch(`${apiUrl()}/v1/scim/v2${path}`, {
        method,
        headers: { authorization: `Bearer ${issued.token}`, ...(body === undefined ? {} : { 'content-type': 'application/scim+json' }) },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      const text = await res.text();
      return { status: res.status, headers: res.headers, body: text ? JSON.parse(text) : null };
    };
    return { admin, scim };
  }

  it('serves discovery endpoints and refuses bad tokens with SCIM errors', async () => {
    const { scim } = await scimSetup();
    const spc = expectStatus(await scim('GET', '/ServiceProviderConfig'), 200);
    expect(spc.body.patch.supported).toBe(true);
    expect(spc.headers.get('content-type')).toContain('application/scim+json');
    expect(expectStatus(await scim('GET', '/ResourceTypes'), 200).body.totalResults).toBe(2);
    expect(expectStatus(await scim('GET', '/Schemas'), 200).body.Resources[0].id).toContain('User');
    const bad = await request('GET', '/v1/scim/v2/Users', { token: 'dfs_nope' });
    expect(bad.status).toBe(401);
    expect(bad.body.schemas[0]).toContain('Error');
    expect((await scim('GET', '/Users?filter=userName%20co%20%22x%22')).body.scimType).toBe('invalidFilter');
  });

  it('provisions (Okta shape), deactivates (Entra shape) → sessions revoked → next call 401, and deletes', async () => {
    const { admin, scim } = await scimSetup();
    const email = `okta-${randomUUID().slice(0, 8)}@example.test`;
    const created = expectStatus(
      await scim('POST', '/Users', {
        schemas: ['urn:ietf:params:scim:schemas:core:2.0:User'],
        userName: email,
        name: { givenName: 'Okta', familyName: 'User' },
        emails: [{ primary: true, value: email, type: 'work' }],
        displayName: 'Okta User',
        locale: 'en-US',
        externalId: '00u1abcd',
        groups: [],
        active: true,
      }),
      201,
    ).body;
    expect(created).toMatchObject({ userName: email, active: true, externalId: '00u1abcd', displayName: 'Okta User' });
    expect((await scim('POST', '/Users', { userName: email })).status).toBe(409);

    const found = expectStatus(await scim('GET', `/Users?filter=${encodeURIComponent(`userName eq "${email}"`)}&startIndex=1&count=10`), 200).body;
    expect(found.totalResults).toBe(1);
    expect(found.Resources[0].id).toBe(created.id);
    expect(expectStatus(await scim('GET', `/Users?filter=${encodeURIComponent('externalId eq "00u1abcd"')}`), 200).body.totalResults).toBe(1);
    expect(expectStatus(await scim('GET', `/Users?filter=${encodeURIComponent('userName eq "nobody@example.test"')}`), 200).body.totalResults).toBe(0);
    const paged = expectStatus(await scim('GET', '/Users?startIndex=1&count=1'), 200).body;
    expect(paged.totalResults).toBe(2);
    expect(paged.itemsPerPage).toBe(1);

    // The provisioned user signs in (email OTP) and works.
    const otp = expectStatus(await request('POST', '/v1/auth/otp/request', { body: { email, purpose: 'login' } }), 200).body;
    const verify = expectStatus(await request('POST', '/v1/auth/otp/verify', { body: { email, code: otp.devCode } }), 200).body;
    const session = expectStatus(await request('POST', '/v1/auth/login/select', { body: { selectToken: verify.selectToken, accountId: admin.accountId } }), 200).body;
    expectStatus(await as(session.accessToken)('GET', '/v1/me'), 200);

    // Entra ID: string booleans and capitalised ops.
    const patched = expectStatus(
      await scim('PATCH', `/Users/${created.id}`, {
        schemas: ['urn:ietf:params:scim:api:messages:2.0:PatchOp'],
        Operations: [
          { op: 'Replace', path: 'active', value: 'False' },
          { op: 'Replace', path: 'name.familyName', value: 'Renamed' },
        ],
      }),
      200,
    ).body;
    expect(patched.active).toBe(false);
    expect(patched.name.familyName).toBe('Renamed');
    const after = await as(session.accessToken)('GET', '/v1/me');
    expect(after.status).toBe(401);
    expect((await request('POST', '/v1/auth/refresh', { body: { refreshToken: session.refreshToken } })).status).toBe(401);
    const { rows } = await db().query('select count(*)::int as n from user_sessions where user_id = $1 and revoked_at is null', [created.id]);
    expect(rows[0].n).toBe(0);

    // Okta: path-less replace reactivates.
    expect(expectStatus(await scim('PATCH', `/Users/${created.id}`, { Operations: [{ op: 'replace', value: { active: true } }] }), 200).body.active).toBe(true);
    expectStatus(await scim('DELETE', `/Users/${created.id}`), 204);
    expect((await scim('GET', `/Users/${created.id}`)).status).toBe(404);

    const audit = expectStatus(await admin.call('GET', '/v1/admin/audit-log?action=scim.*'), 200).body.entries;
    expect(audit.map((e: { action: string }) => e.action)).toEqual(
      expect.arrayContaining(['scim.user_created', 'scim.user_deactivated', 'scim.user_reactivated', 'scim.user_deleted']),
    );
    expect(audit.filter((e: { action: string }) => e.action.startsWith('scim.user_')).every((e: { actorType: string }) => e.actorType === 'scim')).toBe(true);
  });

  it('maps Groups to teams with member add/remove as Okta and Entra send them', async () => {
    const { admin, scim } = await scimSetup();
    const bob = await addMember(admin, 'member');
    const group = expectStatus(
      await scim('POST', '/Groups', { schemas: ['urn:ietf:params:scim:schemas:core:2.0:Group'], displayName: 'Engineering', externalId: 'g-1', members: [{ value: admin.userId }] }),
      201,
    ).body;
    expect(group.members).toHaveLength(1);
    expectStatus(await scim('PATCH', `/Groups/${group.id}`, { Operations: [{ op: 'Add', path: 'members', value: [{ value: bob.userId }] }] }), 200);
    expect(expectStatus(await scim('GET', `/Groups/${group.id}`), 200).body.members).toHaveLength(2);
    expectStatus(await scim('PATCH', `/Groups/${group.id}`, { Operations: [{ op: 'remove', path: `members[value eq "${admin.userId}"]` }] }), 200);
    expectStatus(await scim('PATCH', `/Groups/${group.id}`, { Operations: [{ op: 'replace', value: { displayName: 'Eng' } }] }), 200);
    const listed = expectStatus(await scim('GET', `/Groups?filter=${encodeURIComponent('displayName eq "Eng"')}&excludedAttributes=members`), 200).body;
    expect(listed.totalResults).toBe(1);
    expect(listed.Resources[0].members).toBeUndefined();
    const { rows } = await db().query('select user_id from team_members where team_id = $1', [group.id]);
    expect(rows.map((r) => r.user_id)).toEqual([bob.userId]);
    expectStatus(await scim('DELETE', `/Groups/${group.id}`), 204);

    // Rotating the token revokes the old one.
    const fresh = expectStatus(await admin.call('POST', '/v1/admin/scim/token'), 201).body.token;
    expect((await scim('GET', '/Users')).status).toBe(401);
    expectStatus(await request('GET', '/v1/scim/v2/Users', { token: fresh }), 200);
  });
});
