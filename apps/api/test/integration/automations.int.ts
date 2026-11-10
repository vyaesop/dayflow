import { randomUUID } from 'node:crypto';
import { afterAll, describe, expect, it } from 'vitest';
import { addMember, db, eventually, expectStatus, signup, type Session } from './client';

/** A blank board plus Owner (people), Due (date) and Notes (text) columns. */
async function setupBoard(owner: Session) {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: `Auto ${randomUUID().slice(0, 6)}`, template: 'blank' }),
    201,
  );
  const boardId: string = board.body.id;
  const people = expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type: 'people', title: 'Owner' }), 201).body;
  const date = expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type: 'date', title: 'Due' }), 201).body;
  const text = expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'Notes' }), 201).body;
  const full = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200).body;
  const status = full.columns.find((c: any) => c.type === 'status' && c.scope === 'items');
  return {
    boardId,
    boardName: full.name as string,
    groups: full.groups.map((g: any) => g.id as string) as string[],
    status: status.id as string,
    people: people.id as string,
    date: date.id as string,
    text: text.id as string,
  };
}

async function createItem(session: Session, boardId: string, groupId: string, name: string): Promise<string> {
  return expectStatus(await session.call('POST', `/v1/boards/${boardId}/items`, { groupId, name }), 201).body.id;
}

async function createRule(session: Session, boardId: string, body: unknown) {
  return expectStatus(await session.call('POST', `/v1/boards/${boardId}/automations`, body), 201).body;
}

async function runsOf(session: Session, ruleId: string): Promise<any[]> {
  return expectStatus(await session.call('GET', `/v1/automations/${ruleId}/runs`), 200).body;
}

async function cellOf(itemId: string, columnId: string): Promise<any> {
  const { rows } = await db().query('select value from column_values where item_id = $1 and column_id = $2', [itemId, columnId]);
  return rows[0]?.value ?? null;
}

async function jobsDone(ids: number[]): Promise<boolean> {
  const { rows } = await db().query(`select count(*)::int as n from jobs where id = any($1) and status = 'done'`, [ids]);
  return rows[0].n === ids.length;
}

afterAll(async () => {
  await db().end();
});

describe('automations: rules API', () => {
  it('serves the recipe catalog', async () => {
    const alice = await signup();
    const res = expectStatus(await alice.call('GET', '/v1/automations/recipes'), 200);
    expect(res.body.length).toBeGreaterThanOrEqual(20);
    expect(res.body[0]).toMatchObject({ key: expect.any(String), sentence: expect.stringContaining('{'), fields: expect.any(Array) });
  });

  it('validates configs, enforces editor rights and lets viewers list', async () => {
    const alice = await signup();
    const viewer = await addMember(alice, 'viewer');
    const b = await setupBoard(alice);

    const bad = await alice.call('POST', `/v1/boards/${b.boardId}/automations`, {
      trigger: { type: 'status_changed', config: { columnId: b.status, toLabelId: 'nope' } },
      actions: [{ type: 'archive_item' }],
    });
    expect(bad.status).toBe(400);
    expect(bad.body).toMatchObject({ code: 'invalid_automation', path: 'trigger.toLabelId' });

    const rule = await createRule(alice, b.boardId, {
      trigger: { type: 'status_changed', config: { columnId: b.status, toLabelId: 'done' } },
      actions: [{ type: 'archive_item' }],
    });
    expect(rule).toMatchObject({ enabled: true, name: 'When Status changes to Done, archive the item', createdBy: { userId: alice.userId } });

    expect((await viewer.call('POST', `/v1/boards/${b.boardId}/automations`, { trigger: { type: 'item_created' }, actions: [{ type: 'archive_item' }] })).status).toBe(403);
    expect((await viewer.call('POST', `/v1/automations/${rule.id}/disable`)).status).toBe(403);
    const listed = expectStatus(await viewer.call('GET', `/v1/boards/${b.boardId}/automations`), 200);
    expect(listed.body.map((r: any) => r.id)).toEqual([rule.id]);

    const disabled = expectStatus(await alice.call('POST', `/v1/automations/${rule.id}/disable`), 200);
    expect(disabled.body.enabled).toBe(false);
    const renamed = expectStatus(await alice.call('PATCH', `/v1/automations/${rule.id}`, { name: 'Tidy up', enabled: true }), 200);
    expect(renamed.body).toMatchObject({ name: 'Tidy up', enabled: true });

    const { rows } = await db().query(
      `select payload->>'change' as change from domain_events where board_id = $1 and type = 'automation.changed' order by seq`,
      [b.boardId],
    );
    expect(rows.map((r) => r.change)).toEqual(['created', 'disabled', 'enabled']);

    expectStatus(await alice.call('DELETE', `/v1/automations/${rule.id}`), 200);
    expect((await alice.call('GET', `/v1/automations/${rule.id}`)).status).toBe(404);
  });

  it('creates rules from recipes and dry-runs them without writing', async () => {
    const alice = await signup({ fullName: 'Alice Doe' });
    const b = await setupBoard(alice);
    const itemId = await createItem(alice, b.boardId, b.groups[0], 'Ship it');
    expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${b.status}`, { value: { labelId: 'working' } }), 200);

    const rule = await createRule(alice, b.boardId, {
      recipe: { key: 'status_change_notify', params: { status: b.status, label: 'done', people: [alice.userId] } },
    });
    expect(rule.recipeKey).toBe('status_change_notify');
    expect(rule.actions[0].message).toBe(`“{item.name}” changed to {column:${b.status}} on {board.name}`);

    const test = expectStatus(await alice.call('POST', `/v1/automations/${rule.id}/test`, { itemId }), 200).body;
    expect(test).toMatchObject({
      conditionsMet: true,
      actions: [{ type: 'notify', preview: { recipients: [alice.userId], message: `“Ship it” changed to Working on it on ${b.boardName}` } }],
    });

    const draft = expectStatus(
      await alice.call('POST', `/v1/boards/${b.boardId}/automations/test`, {
        itemId,
        rule: {
          trigger: { type: 'item_created' },
          conditions: { conjunction: 'and', rules: [{ id: 'c1', field: b.status, operator: 'is_any_of', value: ['done'] }] },
          actions: [{ type: 'set_column', columnId: b.date, dynamic: { kind: 'today', offsetDays: 1 } }],
        },
      }),
      200,
    ).body;
    expect(draft.conditionsMet).toBe(false);
    expect(draft.conditions).toEqual([{ id: 'c1', field: b.status, operator: 'is_any_of', matched: false }]);
    expect(draft.actions[0].preview.value).toEqual({ date: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/) });

    // Nothing was written by either dry run.
    expect(await cellOf(itemId, b.date)).toBeNull();
    const { rows } = await db().query(`select 1 from notifications where user_id = $1 and type = 'automation'`, [alice.userId]);
    expect(rows).toHaveLength(0);
  });
});

describe('automations: execution', () => {
  it('status → Done notifies and moves the item to another group, attributed to the automation', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const b = await setupBoard(alice);
    const itemId = await createItem(alice, b.boardId, b.groups[0], 'Task A');

    const rule = await createRule(alice, b.boardId, {
      trigger: { type: 'status_changed', config: { columnId: b.status, toLabelId: 'done' } },
      actions: [
        { type: 'notify', recipients: { userIds: [bob.userId] }, message: '{item.name} is {column:status} on {board.name}'.replace('status', b.status) },
        { type: 'move_to_group', groupId: b.groups[1] },
      ],
    });

    expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${b.status}`, { value: { labelId: 'done' } }), 200);

    const [run] = await eventually(async () => {
      const runs = await runsOf(alice, rule.id);
      return runs.length && runs[0].status !== 'running' ? runs : null;
    });
    expect(run).toMatchObject({ status: 'succeeded', itemId, depth: 0, actions: [{ type: 'notify', ok: true }, { type: 'move_to_group', ok: true }] });

    const { rows: [item] } = await db().query('select group_id from items where id = $1', [itemId]);
    expect(item.group_id).toBe(b.groups[1]);

    const { rows: notes } = await db().query(`select payload, actor_user_id from notifications where user_id = $1 and type = 'automation'`, [bob.userId]);
    expect(notes).toHaveLength(1);
    expect(notes[0].payload).toMatchObject({ message: `Task A is Done on ${b.boardName}`, automationId: rule.id, itemId });
    expect(notes[0].actor_user_id).toBe(alice.userId);

    // Normal domain event + activity entry, attributed to the rule's creator via the automation.
    const { rows: moved } = await db().query(`select payload, actor_user_id from domain_events where board_id = $1 and type = 'item.moved'`, [b.boardId]);
    expect(moved).toHaveLength(1);
    expect(moved[0].payload.via).toEqual({ automationId: rule.id, depth: 1 });
    expect(moved[0].actor_user_id).toBe(alice.userId);
    const { rows: activity } = await db().query(`select payload, actor_user_id from activity_log where item_id = $1 and event = 'item_moved'`, [itemId]);
    expect(activity[0].payload.via).toEqual({ automationId: rule.id, depth: 1 });
    // The person's own write carries no via.
    const { rows: own } = await db().query(`select payload from activity_log where item_id = $1 and event = 'column_value_changed'`, [itemId]);
    expect(own[0].payload.via).toBeUndefined();

    const after = expectStatus(await alice.call('GET', `/v1/automations/${rule.id}`), 200).body;
    expect(after).toMatchObject({ runCount: 1, successCount: 1, failureCount: 0, lastRunStatus: 'succeeded' });

    // ---- Idempotency: a retried run job, a duplicated dispatch job and a
    // crash-resume of the same run all leave exactly one notification and one move.
    const { rows: [cell] } = await db().query(
      `select id from domain_events where board_id = $1 and type = 'cell.changed' and payload->>'columnId' = $2 order by id limit 1`,
      [b.boardId, b.status],
    );
    const { rows: dupes } = await db().query(
      `insert into jobs (queue, payload) values ('automations.run', $1), ('event:automations.dispatch', $2) returning id`,
      [JSON.stringify({ ruleId: rule.id, eventId: Number(cell.id) }), JSON.stringify({ eventId: Number(cell.id) })],
    );
    await eventually(() => jobsDone(dupes.map((r) => Number(r.id))));

    // Simulate a worker that died after the first action: the run resumes at action 2.
    await db().query(`update automation_runs set status = 'running', actions_done = 1, finished_at = null where id = $1`, [run.id]);
    const { rows: resume } = await db().query(`insert into jobs (queue, payload) values ('automations.run', $1) returning id`, [
      JSON.stringify({ ruleId: rule.id, eventId: Number(cell.id) }),
    ]);
    await eventually(() => jobsDone([Number(resume[0].id)]));

    const runs = await runsOf(alice, rule.id);
    expect(runs).toHaveLength(1);
    expect(runs[0].status).toBe('succeeded');
    const { rows: notesAfter } = await db().query(`select 1 from notifications where user_id = $1 and type = 'automation'`, [bob.userId]);
    expect(notesAfter).toHaveLength(1);
    const { rows: movedAfter } = await db().query(`select 1 from domain_events where board_id = $1 and type = 'item.moved'`, [b.boardId]);
    expect(movedAfter).toHaveLength(1);
  });

  it('item created → assign creator (and conditions gate the run)', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const b = await setupBoard(alice);

    const rule = await createRule(alice, b.boardId, { recipe: { key: 'item_created_assign_creator', params: { peopleColumn: b.people } } });
    const gated = await createRule(alice, b.boardId, {
      trigger: { type: 'item_created' },
      conditions: { conjunction: 'and', rules: [{ id: 'c', field: 'name', operator: 'contains', value: 'urgent' }] },
      actions: [{ type: 'set_column', columnId: b.status, value: { labelId: 'stuck' } }],
    });

    const itemId = await createItem(bob, b.boardId, b.groups[0], 'Made by Bob');
    const owner = await eventually(() => cellOf(itemId, b.people));
    expect(owner).toEqual({ userIds: [bob.userId] });
    const [run] = await eventually(async () => {
      const runs = await runsOf(alice, gated.id);
      return runs.length && runs[0].status !== 'running' ? runs : null;
    });
    expect(run).toMatchObject({ status: 'skipped', reason: 'condition' });
    expect(await cellOf(itemId, b.status)).toBeNull();
    expect((await runsOf(alice, rule.id))[0]).toMatchObject({ status: 'succeeded' });

    const { rows } = await db().query(`select payload from domain_events where item_id = $1 and type = 'cell.changed'`, [itemId]);
    expect(rows[0].payload.via).toEqual({ automationId: rule.id, depth: 1 });
  });

  it('date arrives: schedules at the offset in the rule time zone, and only the current date fires', async () => {
    const alice = await signup();
    const b = await setupBoard(alice);
    const itemId = await createItem(alice, b.boardId, b.groups[0], 'Due soon');
    const rule = await createRule(alice, b.boardId, {
      trigger: { type: 'date_arrives', config: { columnId: b.date, offsetDays: -1, time: '09:00' } },
      timezone: 'Europe/Paris',
      actions: [
        { type: 'set_column', columnId: b.status, value: { labelId: 'stuck' } },
        { type: 'notify', recipients: { itemCreator: true }, message: '{item.name} is due {column:' + b.date + '}' },
      ],
    });

    const jobFor = async (fireAt: string) => {
      const { rows } = await db().query(`select id, run_at, status from jobs where queue = 'automations.date' and payload->>'ruleId' = $1 and payload->>'fireAt' = $2`, [
        rule.id,
        fireAt,
      ]);
      return rows[0] ?? null;
    };

    expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${b.date}`, { value: { date: '2030-06-10' } }), 200);
    // 1 day before, 09:00 Paris summer time = 07:00 UTC.
    const first = await eventually(() => jobFor('2030-06-09T07:00:00.000Z'));
    expect(new Date(first.run_at).toISOString()).toBe('2030-06-09T07:00:00.000Z');

    // The date moves: a new job for the new date; the old one must do nothing.
    expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${b.date}`, { value: { date: '2030-12-20' } }), 200);
    const second = await eventually(() => jobFor('2030-12-19T08:00:00.000Z')); // winter time: UTC+1

    // Drive the clock: make both jobs due now.
    await db().query(`update jobs set run_at = now() where id = any($1)`, [[first.id, second.id]]);
    await eventually(() => jobsDone([Number(first.id), Number(second.id)]));

    const runs = await runsOf(alice, rule.id);
    expect(runs).toHaveLength(1);
    expect(runs[0]).toMatchObject({ status: 'succeeded', itemId, triggerKey: `date:${itemId}:2030-12-19T08:00:00.000Z` });
    expect(await cellOf(itemId, b.status)).toEqual({ labelId: 'stuck' });
    const { rows: notes } = await db().query(`select payload from notifications where user_id = $1 and type = 'automation'`, [alice.userId]);
    expect(notes[0].payload.message).toBe('Due soon is due 2030-12-20');
  });

  it('recurring: creates an item at each occurrence and schedules the next one', async () => {
    const alice = await signup();
    const b = await setupBoard(alice);
    const rule = await createRule(alice, b.boardId, {
      recipe: { key: 'recurring_create_item', params: { frequency: 'daily', time: '07:00', group: b.groups[1], name: 'Daily check-in ({board.name})' } },
    });
    expect(rule.nextRunAt).toMatch(/T07:00:00.000Z$/);

    const { rows: [job] } = await db().query(`select id, payload from jobs where queue = 'automations.recurring' and payload->>'ruleId' = $1`, [rule.id]);
    expect(job.payload.slot).toBe(rule.nextRunAt);
    await db().query('update jobs set run_at = now() where id = $1', [job.id]);

    const created = await eventually(async () => {
      const { rows } = await db().query(`select id, group_id, name from items where board_id = $1`, [b.boardId]);
      return rows.length ? rows : null;
    });
    expect(created).toHaveLength(1);
    expect(created[0]).toMatchObject({ group_id: b.groups[1], name: `Daily check-in (${b.boardName})` });

    const next = await eventually(async () => {
      const { rows } = await db().query(
        `select payload from jobs where queue = 'automations.recurring' and payload->>'ruleId' = $1 and status = 'pending'`,
        [rule.id],
      );
      return rows[0] ?? null;
    });
    expect(new Date(next.payload.slot).getTime() - new Date(job.payload.slot).getTime()).toBe(24 * 3600 * 1000);
    const runs = await runsOf(alice, rule.id);
    expect(runs[0]).toMatchObject({ status: 'succeeded', triggerKey: `schedule:${job.payload.slot}`, itemId: created[0].id });
  });

  it('loop protection stops an A → B → A cycle at depth 3', async () => {
    const alice = await signup();
    const b = await setupBoard(alice);
    const itemId = await createItem(alice, b.boardId, b.groups[0], 'Ping-pong');
    const ruleA = await createRule(alice, b.boardId, {
      name: 'A',
      trigger: { type: 'status_changed', config: { columnId: b.status, toLabelId: 'working' } },
      actions: [{ type: 'set_column', columnId: b.status, value: { labelId: 'stuck' } }],
    });
    const ruleB = await createRule(alice, b.boardId, {
      name: 'B',
      trigger: { type: 'status_changed', config: { columnId: b.status, toLabelId: 'stuck' } },
      actions: [{ type: 'set_column', columnId: b.status, value: { labelId: 'working' } }],
    });

    expectStatus(await alice.call('PUT', `/v1/items/${itemId}/columns/${b.status}`, { value: { labelId: 'working' } }), 200);

    const bRuns = await eventually(async () => {
      const runs = await runsOf(alice, ruleB.id);
      return runs.some((r) => r.status === 'stopped') ? runs : null;
    }, 20_000);
    expect(bRuns.map((r) => [r.status, r.reason, r.depth]).sort()).toEqual([
      ['stopped', 'loop', 3],
      ['succeeded', null, 1],
    ]);
    const aRuns = await runsOf(alice, ruleA.id);
    expect(aRuns.map((r) => [r.status, r.depth]).sort()).toEqual([
      ['succeeded', 0],
      ['succeeded', 2],
    ]);
    expect(await cellOf(itemId, b.status)).toEqual({ labelId: 'stuck' });
  });

  it('disables a rule whose creator lost edit access, and a rule whose column was deleted', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const b = await setupBoard(alice);

    const bobsRule = await createRule(bob, b.boardId, {
      trigger: { type: 'item_created' },
      actions: [{ type: 'set_column', columnId: b.text, value: { text: 'touched' } }],
    });
    const columnRule = await createRule(alice, b.boardId, {
      trigger: { type: 'item_created' },
      actions: [{ type: 'set_column', columnId: b.date, dynamic: { kind: 'today', offsetDays: 0 } }],
    });

    // Bob becomes a viewer on this board.
    expectStatus(await alice.call('POST', `/v1/boards/${b.boardId}/members`, { userId: bob.userId, role: 'viewer' }), 201);
    expectStatus(await alice.call('DELETE', `/v1/columns/${b.date}`), 200);

    const bobs = await eventually(async () => {
      const r = expectStatus(await alice.call('GET', `/v1/automations/${bobsRule.id}`), 200).body;
      return r.enabled ? null : r;
    });
    expect(bobs).toMatchObject({ enabled: false, disabledReason: 'creator_lost_access', disabledMessage: expect.stringContaining('can no longer edit') });
    const col = await eventually(async () => {
      const r = expectStatus(await alice.call('GET', `/v1/automations/${columnRule.id}`), 200).body;
      return r.enabled ? null : r;
    });
    expect(col).toMatchObject({ enabled: false, disabledReason: 'invalid_config', disabledMessage: expect.stringContaining('unknown column') });

    // Disabled rules do not run.
    const itemId = await createItem(alice, b.boardId, b.groups[0], 'After');
    const { rows: dispatched } = await db().query(
      `select id from jobs where queue = 'event:automations.dispatch' and payload->>'eventId' = (select id::text from domain_events where item_id = $1 and type = 'item.created')`,
      [itemId],
    );
    await eventually(() => jobsDone(dispatched.map((r) => Number(r.id))));
    expect(await cellOf(itemId, b.text)).toBeNull();
    expect(await runsOf(alice, bobsRule.id)).toHaveLength(0);

    // Re-enabling Bob's rule hands its authority to Alice.
    const back = expectStatus(await alice.call('POST', `/v1/automations/${bobsRule.id}/enable`), 200).body;
    expect(back).toMatchObject({ enabled: true, disabledReason: null, createdBy: { userId: alice.userId } });
    // The column rule cannot come back until it is fixed.
    const stuck = await alice.call('POST', `/v1/automations/${columnRule.id}/enable`);
    expect(stuck.status).toBe(400);
    expect(stuck.body.code).toBe('invalid_automation');
  });

  it('stops at run time when the creator lost access before the maintenance pass', async () => {
    const alice = await signup();
    const bob = await addMember(alice, 'member');
    const b = await setupBoard(alice);
    const bobsRule = await createRule(bob, b.boardId, {
      trigger: { type: 'item_created' },
      actions: [{ type: 'set_column', columnId: b.text, value: { text: 'touched' } }],
    });
    // Revoke directly in the database (no event), then trigger the rule.
    await db().query(`insert into board_members (board_id, user_id, role) values ($1, $2, 'viewer') on conflict (board_id, user_id) do update set role = 'viewer'`, [
      b.boardId,
      bob.userId,
    ]);
    const itemId = await createItem(alice, b.boardId, b.groups[0], 'Trigger');
    const [run] = await eventually(async () => {
      const runs = await runsOf(alice, bobsRule.id);
      return runs.length && runs[0].status !== 'running' ? runs : null;
    });
    expect(run).toMatchObject({ status: 'stopped', reason: 'creator_lost_access' });
    expect(await cellOf(itemId, b.text)).toBeNull();
    const rule = expectStatus(await alice.call('GET', `/v1/automations/${bobsRule.id}`), 200).body;
    expect(rule).toMatchObject({ enabled: false, disabledReason: 'creator_lost_access' });
  });
});
