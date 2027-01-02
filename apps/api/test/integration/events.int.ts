import { randomUUID } from 'node:crypto';
import { afterAll, describe, expect, it } from 'vitest';
import { addMember, db, eventually, expectStatus, request, signup, type Session } from './client';
import { connectLive, sleep } from './ws';

const CRON_SECRET = 'integration-cron-secret-0123456789';

/** A fresh board with one item; returns ids plus the status column. */
async function boardWithItem(owner: Session) {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: `Events ${randomUUID().slice(0, 6)}`, template: 'blank' }),
    201,
  );
  const text = expectStatus(await owner.call('POST', `/v1/boards/${board.body.id}/columns`, { type: 'text', title: 'Notes' }), 201).body;
  const full = expectStatus(await owner.call('GET', `/v1/boards/${board.body.id}`), 200);
  const groupId: string = full.body.groups[0].id;
  const item = expectStatus(await owner.call('POST', `/v1/boards/${board.body.id}/items`, { groupId, name: 'Outbox item' }), 201);
  const status = full.body.columns.find((c: any) => c.type === 'status' && c.scope === 'items');
  return { boardId: board.body.id as string, groupId, itemId: item.body.id as string, status, text, board: full.body };
}

async function boardEvents(boardId: string) {
  const { rows } = await db().query(
    'select id, seq, type, payload, actor_user_id, origin_client_id from domain_events where board_id = $1 order by seq',
    [boardId],
  );
  return rows.map((r) => ({ ...r, seq: Number(r.seq) }));
}

afterAll(async () => {
  await db().end();
});

describe('transactional outbox', () => {
  it('records events with a gapless per-board seq in the same transaction as the change', async () => {
    const alice = await signup();
    const { boardId, itemId, status } = await boardWithItem(alice);
    const clientId = `test-${randomUUID()}`;

    const write = expectStatus(
      await alice.call('PUT', `/v1/items/${itemId}/columns/${status.id}`, { value: { labelId: status.settings.labels[0].id } }, { 'x-client-id': clientId }),
      200,
    );

    const events = await boardEvents(boardId);
    // Seqs run 1..N with no holes, and the board row agrees.
    expect(events.map((e) => e.seq)).toEqual(events.map((_, i) => i + 1));
    const { rows } = await db().query('select event_seq from boards where id = $1', [boardId]);
    expect(Number(rows[0].event_seq)).toBe(events.length);

    const cell = events.find((e) => e.type === 'cell.changed');
    expect(cell).toBeTruthy();
    expect(cell!.origin_client_id).toBe(clientId);
    expect(cell!.actor_user_id).toBe(alice.userId);
    expect(cell!.payload).toMatchObject({ itemId, columnId: status.id, value: write.body.value, previous: null, version: write.body.version });
    expect(events.map((e) => e.type)).toEqual(expect.arrayContaining(['board.created', 'item.created', 'cell.changed', 'item.updated']));
  });

  it('records per-item events for a batch, then one summary event', async () => {
    const alice = await signup();
    const { boardId, groupId, itemId, text } = await boardWithItem(alice);
    const second = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Second' }), 201);
    const before = (await boardEvents(boardId)).length;

    expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/items/batch`, {
        itemIds: [itemId, second.body.id],
        action: 'set_cell',
        columnId: text.id,
        value: { text: 'bulk' },
      }),
      201,
    );

    const added = (await boardEvents(boardId)).slice(before);
    expect(added.map((e) => e.type)).toEqual(['cell.changed', 'cell.changed', 'board.updated']);
    expect(added.map((e) => e.seq)).toEqual([before + 1, before + 2, before + 3]);
    expect(new Set(added.slice(0, 2).map((e) => e.payload.itemId))).toEqual(new Set([itemId, second.body.id]));
    expect(added[2].payload).toEqual({ patch: { batch: 'set_cell' } });
  });

  it('writes nothing — not the change, not its events — when the transaction fails', async () => {
    const alice = await signup();
    const { boardId, itemId, text } = await boardWithItem(alice);
    const before = await boardEvents(boardId);
    const clientId = `explode-${randomUUID()}`;

    // Fail the *second* event the cell write records (item.updated), after the
    // value, the activity row and the cell.changed event were already written.
    await db().query(`create or replace function test_explode() returns trigger language plpgsql as $$
      begin raise exception 'deliberate failure'; end $$`);
    await db().query(`create trigger test_explode before insert on domain_events for each row
      when (new.origin_client_id = '${clientId}' and new.type = 'item.updated') execute function test_explode()`);
    try {
      const res = await alice.call('PUT', `/v1/items/${itemId}/columns/${text.id}`, { value: { text: 'never stored' } }, { 'x-client-id': clientId });
      expect(res.status).toBe(500);
    } finally {
      await db().query('drop trigger test_explode on domain_events');
    }

    const after = await boardEvents(boardId);
    expect(after).toEqual(before);
    const { rows: values } = await db().query('select 1 from column_values where item_id = $1 and column_id = $2', [itemId, text.id]);
    expect(values).toHaveLength(0);
    const { rows: boards } = await db().query('select event_seq from boards where id = $1', [boardId]);
    expect(Number(boards[0].event_seq)).toBe(before.length);
    const { rows: origin } = await db().query('select 1 from domain_events where origin_client_id = $1', [clientId]);
    expect(origin).toHaveLength(0);
  });
});

describe('job queue', () => {
  it('retries a failing job with backoff, then dead-letters it', async () => {
    const { rows } = await db().query(
      `insert into jobs (queue, payload, max_attempts, backoff_ms) values ('test.always_fail', '{"message":"kaboom"}', 3, 10) returning id`,
    );
    const id = rows[0].id;
    const dead = await eventually(async () => {
      const { rows: [job] } = await db().query('select status, attempts, last_error, locked_by from jobs where id = $1', [id]);
      return job.status === 'dead' ? job : null;
    }, 15_000);
    expect(dead.attempts).toBe(3);
    expect(dead.last_error).toBe('kaboom');
    expect(dead.locked_by).toBeNull();
  });

  it('enqueues an email job for a mention and the worker delivers it once', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const { itemId } = await boardWithItem(alice);

    expectStatus(await alice.call('POST', `/v1/items/${itemId}/updates`, { body: `Hey @[Bob](user:${bob.userId}) take a look` }), 201);

    const { rows: [notification] } = await db().query(
      `select id from notifications where user_id = $1 and type = 'mention' order by created_at desc limit 1`,
      [bob.userId],
    );
    expect(notification).toBeTruthy();
    const { rows: jobRows } = await db().query(`select id from jobs where queue = 'notifications.email' and payload->>'notificationId' = $1`, [
      notification.id,
    ]);
    expect(jobRows).toHaveLength(1);

    const sent = await eventually(async () => {
      const { rows: [row] } = await db().query('select email_sent_at from notifications where id = $1', [notification.id]);
      return row.email_sent_at;
    });
    expect(sent).toBeTruthy();
    const { rows: [job] } = await db().query('select status, attempts from jobs where id = $1', [jobRows[0].id]);
    expect(job).toMatchObject({ status: 'done', attempts: 1 });

    // At-least-once delivery: a duplicate run of the job must not mail again.
    const { rows: [dup] } = await db().query(
      `insert into jobs (queue, payload) values ('notifications.email', $1::jsonb) returning id`,
      [JSON.stringify({ notificationId: notification.id })],
    );
    await eventually(async () => {
      const { rows: [row] } = await db().query('select status from jobs where id = $1', [dup.id]);
      return row.status === 'done';
    });
    const { rows: [again] } = await db().query('select email_sent_at from notifications where id = $1', [notification.id]);
    expect(again.email_sent_at).toEqual(sent);
  });

  it('guards the drain endpoint with CRON_SECRET', async () => {
    expect((await request('POST', '/v1/internal/jobs/drain')).status).toBe(401);
    expect((await request('POST', '/v1/internal/jobs/drain', { headers: { authorization: 'Bearer wrong-secret-wrong-secret' } })).status).toBe(401);
    expect((await request('GET', '/v1/internal/jobs/drain', { headers: { authorization: `Bearer ${CRON_SECRET}x` } })).status).toBe(401);

    const ok = expectStatus(await request('POST', '/v1/internal/jobs/drain', { headers: { authorization: `Bearer ${CRON_SECRET}` } }), 200);
    expect(ok.body).toMatchObject({ claimed: expect.any(Number), succeeded: expect.any(Number), retried: expect.any(Number), dead: expect.any(Number) });
    // Vercel Cron uses GET.
    expectStatus(await request('GET', '/v1/internal/jobs/drain', { headers: { authorization: `Bearer ${CRON_SECRET}` } }), 200);
  });

  it('runs a due job when drained over HTTP', async () => {
    const { rows } = await db().query(
      `insert into jobs (queue, payload, max_attempts, backoff_ms, run_at) values ('maintenance.purge_outbox', '{}', 1, 10, now()) returning id`,
    );
    expectStatus(await request('POST', '/v1/internal/jobs/drain', { headers: { authorization: `Bearer ${CRON_SECRET}` } }), 200);
    const done = await eventually(async () => {
      const { rows: [job] } = await db().query('select status from jobs where id = $1', [rows[0].id]);
      return job.status === 'done' ? job : null;
    });
    expect(done.status).toBe('done');
  });
});

describe('realtime', () => {
  it("delivers a change to the same user's other connection but not to the one that made it", async () => {
    const alice = await signup();
    const { boardId, groupId } = await boardWithItem(alice);
    const origin = `tab-a-${randomUUID()}`;
    const tabA = await connectLive(alice.accessToken, origin);
    const tabB = await connectLive(alice.accessToken, `tab-b-${randomUUID()}`);
    try {
      await tabA.subscribe(boardId);
      await tabB.subscribe(boardId);

      const created = expectStatus(
        await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'From tab A' }, { 'x-client-id': origin }),
        201,
      );
      const frame = await tabB.waitFor((f) => f.type === 'item.created' && f.item?.id === created.body.id);
      expect(frame).toMatchObject({ boardId, groupId, seq: expect.any(Number), actorUserId: alice.userId });
      expect(frame.item.version).toBe(1);

      await sleep(400);
      expect(tabA.frames.filter((f) => f.type === 'item.created')).toHaveLength(0);
    } finally {
      await tabA.close();
      await tabB.close();
    }
  });

  it('replays missed events after a reconnect with sinceSeq, and asks for a resync when it cannot', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const { boardId, groupId, itemId } = await boardWithItem(alice);

    const first = await connectLive(bob.accessToken, `bob-${randomUUID()}`);
    const subscribed = await first.subscribe(boardId);
    const lastSeq: number = subscribed.seq;
    await first.close();

    // Two changes while Bob is away.
    expectStatus(await alice.call('PATCH', `/v1/items/${itemId}`, { name: 'Renamed while away' }), 200);
    expectStatus(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'Created while away' }), 201);

    const second = await connectLive(bob.accessToken, `bob-${randomUUID()}`);
    try {
      const done = await second.subscribe(boardId, lastSeq);
      expect(done.type).toBe('subscribed');
      expect(done.replayed).toBe(2);
      const replayed = second.frames.filter((f) => typeof f.seq === 'number' && f.type !== 'subscribed');
      expect(replayed.map((f) => f.seq)).toEqual([lastSeq + 1, lastSeq + 2]);
      expect(replayed.map((f) => f.type)).toEqual(['item.updated', 'item.created']);
      expect(replayed[0].patch.name).toBe('Renamed while away');

      // A seq from the future (or beyond the replay window) means "refetch".
      const resync = await second.subscribe(boardId, done.seq + 1000);
      expect(resync).toMatchObject({ type: 'resync', boardId, seq: done.seq });
    } finally {
      await second.close();
    }
  });

  it('shares presence: the viewer list on subscribe, then joins and leaves', async () => {
    const alice = await signup({ fullName: 'Alice Presence' });
    const bob = await addMember(alice, 'member');
    const { boardId } = await boardWithItem(alice);

    const aliceLive = await connectLive(alice.accessToken, `alice-${randomUUID()}`);
    const bobLive = await connectLive(bob.accessToken, `bob-${randomUUID()}`);
    try {
      await aliceLive.subscribe(boardId);
      const own = await aliceLive.waitFor((f) => f.type === 'presence' && f.boardId === boardId);
      expect(own.viewers.map((v: any) => v.userId)).toEqual([alice.userId]);

      await bobLive.subscribe(boardId);
      const list = await bobLive.waitFor((f) => f.type === 'presence' && f.boardId === boardId);
      expect(list.viewers.map((v: any) => v.userId).sort()).toEqual([alice.userId, bob.userId].sort());
      const joined = await aliceLive.waitFor((f) => f.type === 'presence.joined');
      expect(joined.user.userId).toBe(bob.userId);

      await bobLive.close();
      const left = await aliceLive.waitFor((f) => f.type === 'presence.left');
      expect(left).toMatchObject({ boardId, userId: bob.userId });
    } finally {
      await aliceLive.close();
      await bobLive.close();
    }
  });

  it('refuses to subscribe to a board the user cannot see', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const workspaces = expectStatus(await alice.call('GET', '/v1/workspaces'), 200);
    const secret = expectStatus(
      await alice.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: 'Private', type: 'private' }),
      201,
    );
    const live = await connectLive(bob.accessToken, `bob-${randomUUID()}`);
    try {
      live.send({ action: 'subscribe', boardId: secret.body.id });
      const refused = await live.waitFor((f) => f.boardId === secret.body.id);
      expect(refused.type).toBe('subscribe.error');
    } finally {
      await live.close();
    }
  });
});

describe('optimistic concurrency', () => {
  it('answers 409 with the current item when expectedVersion is stale', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const { itemId, status, text } = await boardWithItem(alice);

    const detail = expectStatus(await alice.call('GET', `/v1/items/${itemId}`), 200);
    const seen: number = detail.body.version;
    expect(seen).toBe(1);

    // Bob writes first, based on the same version.
    const bobWrite = expectStatus(
      await bob.call('PUT', `/v1/items/${itemId}/columns/${text.id}`, { value: { text: 'Bob was here' }, expectedVersion: seen }),
      200,
    );
    expect(bobWrite.body.version).toBe(seen + 1);

    // Alice's edits, based on the stale version, are refused with the fresh item.
    const staleCell = await alice.call('PUT', `/v1/items/${itemId}/columns/${status.id}`, {
      value: { labelId: status.settings.labels[0].id },
      expectedVersion: seen,
    });
    expect(staleCell.status).toBe(409);
    expect(staleCell.body.code).toBe('stale_version');
    expect(staleCell.body.item).toMatchObject({ id: itemId, version: seen + 1 });
    expect(staleCell.body.item.values[text.id]).toEqual({ text: 'Bob was here' });
    expect(staleCell.body.item.values[status.id]).toBeUndefined();

    const staleRename = await alice.call('PATCH', `/v1/items/${itemId}`, { name: 'Alice rename', expectedVersion: seen });
    expect(staleRename.status).toBe(409);
    expect(staleRename.body.item.name).toBe('Outbox item');

    // With the current version it goes through and returns the next one.
    const rename = expectStatus(await alice.call('PATCH', `/v1/items/${itemId}`, { name: 'Alice rename', expectedVersion: seen + 1 }), 200);
    expect(rename.body).toMatchObject({ name: 'Alice rename', version: seen + 2 });

    // Writes without expectedVersion stay last-writer-wins (older clients).
    expectStatus(await bob.call('PATCH', `/v1/items/${itemId}`, { name: 'Bob rename' }), 200);
  });
});
