/**
 * `Idempotency-Key` on writes (docs/architecture/offline.md): replays return
 * the stored response without running the write again, a reused key with a
 * different request answers 422, failures are not stored, keys are per user,
 * the table is under row-level security, and the purge job deletes expired
 * keys account by account.
 */
import { randomUUID } from 'node:crypto';
import { Pool, type PoolClient } from 'pg';
import { afterAll, beforeAll, describe, expect, inject, it } from 'vitest';
import { addMember, apiUrl, db, eventually, expectStatus, signup, type ApiResponse, type Session } from './client';
import { PNG_1PX } from './files-helpers';

const key = () => `test-${randomUUID()}`;
const withKey = (k: string) => ({ 'Idempotency-Key': k });

async function upload(session: Session, idempotencyKey: string, bytes: Buffer, fields: Record<string, string>): Promise<ApiResponse> {
  const form = new FormData();
  for (const [k, v] of Object.entries(fields)) form.append(k, v);
  form.append('file', new Blob([new Uint8Array(bytes)], { type: 'image/png' }), 'photo.png');
  const res = await fetch(`${apiUrl()}/v1/files`, {
    method: 'POST',
    headers: { authorization: `Bearer ${session.accessToken}`, 'Idempotency-Key': idempotencyKey },
    body: form,
  });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null, headers: res.headers };
}

async function storedKeys(accountId: string, k: string): Promise<number> {
  const { rows } = await db().query('select count(*)::int as n from idempotency_keys where account_id = $1 and key = $2', [accountId, k]);
  return rows[0].n;
}

describe('idempotency keys', () => {
  let alice: Session;
  let bob: Session; // same account
  let boardId: string;
  let groupId: string;
  let textCol: string;
  let itemId: string;

  const itemCount = async () =>
    Number((await db().query('select count(*) as n from items where board_id = $1 and archived_at is null and trashed_at is null', [boardId])).rows[0].n);

  beforeAll(async () => {
    alice = await signup();
    bob = await addMember(alice);
    const ws = expectStatus(await alice.call('GET', '/v1/workspaces'), 200).body[0].id;
    boardId = expectStatus(await alice.call('POST', '/v1/boards', { workspaceId: ws, name: 'Field reports', template: 'blank' }), 201).body.id;
    expectStatus(await alice.call('POST', `/v1/boards/${boardId}/members`, { userId: bob.userId }), 201);
    groupId = expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body.groups[0].id;
    textCol = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'Notes' }), 201).body.id;
    itemId = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Site A' }), 201).body.id;
  });

  it('replays an item create instead of creating it twice', async () => {
    const k = key();
    const before = await itemCount();
    const first = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Offline item' }, withKey(k)), 201);
    expect(first.headers.get('idempotent-replayed')).toBeNull();
    const again = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { name: 'Offline item', groupId }, withKey(k)), 201);
    expect(again.headers.get('idempotent-replayed')).toBe('true');
    expect(again.body).toEqual(first.body);
    expect(await itemCount()).toBe(before + 1);
    expect(await storedKeys(alice.accountId, k)).toBe(1);
  });

  it('answers 422 when a key is reused for a different request', async () => {
    const k = key();
    expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'One' }, withKey(k)), 201);
    const other = await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Two' }, withKey(k));
    expect(other.status).toBe(422);
    expect(other.body.code).toBe('idempotency_key_reused');
    // Same body on another route is a different request too.
    const elsewhere = await alice.call('PATCH', `/v1/items/${itemId}`, { name: 'One' }, withKey(k));
    expect(elsewhere.status).toBe(422);
  });

  it('replays a cell write without bumping the version again', async () => {
    const k = key();
    const write = expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${textCol}`, { value: { text: 'pipe burst' } }, withKey(k)), 200);
    const replay = expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${textCol}`, { value: { text: 'pipe burst' } }, withKey(k)), 200);
    expect(replay.headers.get('idempotent-replayed')).toBe('true');
    expect(replay.body.version).toBe(write.body.version);
    const { rows } = await db().query('select version from items where id = $1', [itemId]);
    expect(rows[0].version).toBe(write.body.version);
  });

  it('does not store failures, so the same key can be retried', async () => {
    const k = key();
    const { rows } = await db().query('select version from items where id = $1', [itemId]);
    const stale = rows[0].version - 1;
    const conflict = await alice.call('PATCH', `/v1/items/${itemId}`, { name: 'Renamed', expectedVersion: stale }, withKey(k));
    expect(conflict.status).toBe(409);
    expect(conflict.body.code).toBe('stale_version');
    expect(await storedKeys(alice.accountId, k)).toBe(0);
    // A retry with the same key runs again (and still conflicts — nothing was cached).
    expect((await alice.call('PATCH', `/v1/items/${itemId}`, { name: 'Renamed', expectedVersion: stale }, withKey(k))).status).toBe(409);
  });

  it('replays update (comment) creation and batch actions', async () => {
    const k = key();
    const posted = expectStatus(await alice.call('POST', `/v1/items/${itemId}/updates`, { body: 'Inspected, photos attached' }, withKey(k)), 201);
    const replay = expectStatus(await alice.call('POST', `/v1/items/${itemId}/updates`, { body: 'Inspected, photos attached' }, withKey(k)), 201);
    expect(replay.body.id).toBe(posted.body.id);
    const { rows } = await db().query('select count(*)::int as n from updates where item_id = $1', [itemId]);
    expect(rows[0].n).toBe(1);

    const before = await itemCount();
    const bk = key();
    const batch = { itemIds: [itemId], action: 'duplicate' };
    expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items/batch`, batch, withKey(bk)), 201);
    expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items/batch`, batch, withKey(bk)), 201);
    expect(await itemCount()).toBe(before + 1);
  });

  it('replays approval actions', async () => {
    const approval = expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/columns`, {
        type: 'approval',
        title: 'Sign-off',
        settings: { steps: [{ name: 'Lead', approvers: { userIds: [alice.userId] }, rule: 'any' }] },
      }),
      201,
    ).body.id;
    const target = expectStatus(await bob.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Permit 7' }), 201).body.id;
    const k = key();
    const submit = expectStatus(await bob.call('POST', `/v1/items/${target}/approvals/${approval}/submit`, {}, withKey(k)), 200);
    expect(submit.body.value.state).toBe('pending');
    // Without the key a second submit is an invalid state; with it, the stored answer comes back.
    const replay = expectStatus(await bob.call('POST', `/v1/items/${target}/approvals/${approval}/submit`, {}, withKey(k)), 200);
    expect(replay.headers.get('idempotent-replayed')).toBe('true');
    expect((await bob.call('POST', `/v1/items/${target}/approvals/${approval}/submit`, {})).status).toBe(409);
  });

  it('fingerprints uploaded bytes on multipart uploads', async () => {
    const k = key();
    const first = expectStatus(await upload(alice, k, PNG_1PX, { itemId }), 201);
    const again = expectStatus(await upload(alice, k, PNG_1PX, { itemId }), 201);
    expect(again.body.id).toBe(first.body.id);
    expect(again.headers.get('idempotent-replayed')).toBe('true');
    const { rows } = await db().query('select count(*)::int as n from files where item_id = $1', [itemId]);
    expect(rows[0].n).toBe(1);
    const different = await upload(alice, k, Buffer.concat([PNG_1PX, Buffer.from([0])]), { itemId });
    expect(different.status).toBe(422);
  });

  it('scopes keys per user and rejects malformed keys', async () => {
    const k = key();
    const before = await itemCount();
    const a = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Shared key' }, withKey(k)), 201);
    const b = expectStatus(await bob.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Shared key' }, withKey(k)), 201);
    expect(b.body.id).not.toBe(a.body.id);
    expect(b.headers.get('idempotent-replayed')).toBeNull();
    expect(await itemCount()).toBe(before + 2);

    const bad = await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'x' }, withKey('no spaces allowed'));
    expect(bad.status).toBe(400);
    expect(bad.body.code).toBe('invalid_idempotency_key');
  });

  it('runs concurrent duplicates once', async () => {
    const k = key();
    const before = await itemCount();
    const results = await Promise.all(
      Array.from({ length: 4 }, () => alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Racing' }, withKey(k))),
    );
    for (const r of results) expect([201, 409]).toContain(r.status);
    expect(results.filter((r) => r.status === 201 && !r.headers.get('idempotent-replayed')).length).toBe(1);
    expect(await itemCount()).toBe(before + 1);
  });

  it('purges expired keys through the job queue, per account', async () => {
    const other = await signup();
    const expired = key();
    const fresh = key();
    const insert = (acc: string, user: string, k: string, expiresSql: string) =>
      db().query(
        `insert into idempotency_keys (account_id, user_id, key, route, request_hash, status_code, response_body, expires_at)
         values ($1, $2, $3, 'POST /v1/x', 'h', 201, '{}'::jsonb, ${expiresSql})`,
        [acc, user, k],
      );
    await insert(alice.accountId, alice.userId, expired, `now() - interval '1 hour'`);
    await insert(other.accountId, other.userId, expired, `now() - interval '1 minute'`);
    await insert(alice.accountId, alice.userId, fresh, `now() + interval '1 hour'`);
    await db().query(`insert into jobs (queue, payload) values ('idempotency.purge', '{}'::jsonb)`);
    await db().query(`select pg_notify('dayflow_jobs', '')`);
    await eventually(async () => {
      const { rows } = await db().query('select count(*)::int as n from idempotency_keys where key = $1', [expired]);
      return rows[0].n === 0;
    }, 15_000);
    expect(await storedKeys(alice.accountId, fresh)).toBe(1);
  });
});

const enforced = inject('dbRls') === 'enforce';

describe.skipIf(!enforced)('idempotency keys under row-level security', () => {
  let app: Pool;
  let a: Session;
  let b: Session;
  const bKey = key();

  beforeAll(async () => {
    app = new Pool({ connectionString: inject('appDatabaseUrl'), max: 2 });
    [a, b] = await Promise.all([signup(), signup()]);
    const ws = expectStatus(await b.call('GET', '/v1/workspaces'), 200).body[0].id;
    expectStatus(await b.call('POST', '/v1/boards', { workspaceId: ws, name: 'B board' }, withKey(bKey)), 201);
  });

  afterAll(async () => {
    await app?.end();
  });

  async function as<T>(account: string, fn: (c: PoolClient) => Promise<T>): Promise<T> {
    const client = await app.connect();
    try {
      await client.query('begin');
      await client.query(`select set_config('app.account_id', $1, true), set_config('app.rls_bypass', 'off', true)`, [account]);
      return await fn(client);
    } finally {
      await client.query('rollback').catch(() => undefined);
      client.release();
    }
  }

  it("hides and protects another account's keys", async () => {
    expect(await storedKeys(b.accountId, bKey)).toBe(1);
    await as(a.accountId, async (c) => {
      expect((await c.query('select count(*)::int as n from idempotency_keys where key = $1', [bKey])).rows[0].n).toBe(0);
      expect((await c.query('select count(*)::int as n from idempotency_keys where account_id <> $1', [a.accountId])).rows[0].n).toBe(0);
      expect((await c.query('delete from idempotency_keys where key = $1', [bKey])).rowCount).toBe(0);
    });
    await expect(
      as(a.accountId, (c) =>
        c.query(
          `insert into idempotency_keys (account_id, user_id, key, route, request_hash, expires_at) values ($1, $2, 'planted-key', 'x', 'h', now() + interval '1 hour')`,
          [b.accountId, b.userId],
        ),
      ),
    ).rejects.toThrow(/row-level security/);
    await as(b.accountId, async (c) => {
      expect((await c.query('select count(*)::int as n from idempotency_keys where key = $1', [bKey])).rows[0].n).toBe(1);
    });
  });

  it("never replays another account's response for the same key", async () => {
    // A uses B's key on the same kind of request: a fresh write in A, not B's stored board.
    const ws = expectStatus(await a.call('GET', '/v1/workspaces'), 200).body[0].id;
    const res = expectStatus(await a.call('POST', '/v1/boards', { workspaceId: ws, name: 'B board' }, withKey(bKey)), 201);
    expect(res.headers.get('idempotent-replayed')).toBeNull();
    const { rows } = await db().query('select account_id from boards where id = $1', [res.body.id]);
    expect(rows[0].account_id).toBe(a.accountId);
  });
});
