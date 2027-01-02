import { randomUUID } from 'node:crypto';
import { beforeAll, describe, expect, it } from 'vitest';
import { addMember, db, eventually, expectStatus, signup, type ApiResponse, type Session } from './client';

/**
 * Approval and currency columns end to end (docs/api/approvals.md,
 * docs/api/currency.md): a two-step chain with a People-column step and an
 * "all approvers" step that includes a team, lock enforcement, reject →
 * resubmit rounds, reassignment, overdue reminders, audit/activity, My Work,
 * the "pending on me" filter, an automation trigger + action, the workflow
 * condition; then currency settings, values, filters and the budget roll-up.
 */

function expectCode(res: ApiResponse, status: number, code: string) {
  expect(res.status, JSON.stringify(res.body)).toBe(status);
  expect(res.body.code).toBe(code);
}

async function jobsDone(ids: number[]): Promise<boolean> {
  const { rows } = await db().query(`select count(*)::int as n from jobs where id = any($1) and status = 'done'`, [ids]);
  return rows[0].n === ids.length;
}

async function approvalNotifications(userId: string, itemId: string, kind: string): Promise<number> {
  const { rows } = await db().query(
    `select count(*)::int as n from notifications where user_id = $1 and type = 'approval' and payload->>'itemId' = $2 and payload->>'kind' = $3`,
    [userId, itemId, kind],
  );
  return rows[0].n;
}

describe('approval columns', () => {
  let alice: Session; // admin, board owner
  let ann: Session; // manager (via the Requester People column)
  let bob: Session; // finance approver
  let cat: Session; // member of the Finance team
  let dan: Session; // submitter
  let boardId: string;
  let groupId: string;
  let people: string;
  let budget: string;
  let notes: string;
  let status: string;
  let approval: string;
  let financeTeam: string;
  let labels: Array<{ id: string; label: string }>;

  const act = (s: Session, itemId: string, action: string, body?: unknown) => s.call('POST', `/v1/items/${itemId}/approvals/${approval}/${action}`, body ?? {});
  const newItem = async (name: string) => {
    const id: string = expectStatus(await dan.call('POST', `/v1/boards/${boardId}/items`, { groupId, name }), 201).body.id;
    expectStatus(await dan.call('PUT', `/v1/items/${id}/columns/${people}`, { value: { userIds: [ann.userId] } }), 200);
    return id;
  };

  beforeAll(async () => {
    alice = await signup({ fullName: 'Alice Admin' });
    [ann, bob, cat, dan] = await Promise.all([addMember(alice), addMember(alice), addMember(alice), addMember(alice)]);
    expectStatus(await alice.call('PATCH', '/v1/account/settings', { locale: { currency: 'ETB' } }), 200);
    financeTeam = expectStatus(await alice.call('POST', '/v1/teams', { name: `Finance ${randomUUID().slice(0, 6)}`, memberIds: [cat.userId] }), 201).body.id;
    const ws = expectStatus(await alice.call('GET', '/v1/workspaces'), 200).body[0].id;
    boardId = expectStatus(await alice.call('POST', '/v1/boards', { workspaceId: ws, name: 'Programme', template: 'blank' }), 201).body.id;
    for (const s of [ann, bob, cat, dan]) expectStatus(await alice.call('POST', `/v1/boards/${boardId}/members`, { userId: s.userId }), 201);
    people = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'people', title: 'Requester' }), 201).body.id;
    notes = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'Notes' }), 201).body.id;
    const budgetCol = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'currency', title: 'Budget', settings: { budgetRole: 'budget' } }), 201).body;
    budget = budgetCol.id;
    // The organisation's default currency fills in.
    expect(budgetCol.settings).toMatchObject({ currency: 'ETB', decimals: 2, display: 'symbol', budgetRole: 'budget' });
    const full = expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body;
    groupId = full.groups[0].id;
    const statusCol = full.columns.find((c: any) => c.type === 'status' && c.scope === 'items');
    status = statusCol.id;
    labels = statusCol.settings.labels;
  });

  it('validates settings against the board and account', async () => {
    const bad = (settings: unknown) => alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'approval', title: 'Bad', settings });
    expect((await bad({ steps: [{ name: 'X', approvers: { userIds: [randomUUID()] } }] })).status).toBe(400);
    expect((await bad({ steps: [{ name: 'X', approvers: { teamIds: [randomUUID()] } }] })).status).toBe(400);
    expect((await bad({ steps: [{ name: 'X', approvers: { peopleColumnIds: [notes] } }] })).status).toBe(400);
    expect((await bad({ steps: [{ name: 'X', approvers: { boardRoles: ['owner'] } }], lockColumnIds: [randomUUID()] })).status).toBe(400);

    approval = expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/columns`, {
        type: 'approval',
        title: 'Sign-off',
        settings: {
          steps: [
            { name: 'Manager', approvers: { peopleColumnIds: [people] }, rule: 'any', dueInDays: 1 },
            { name: 'Finance', approvers: { userIds: [bob.userId], teamIds: [financeTeam] }, rule: 'all' },
          ],
          lockColumnIds: [budget],
          requireRejectComment: true,
        },
      }),
      201,
    ).body.id;
  });

  let itemId: string;

  it('submit → manager → finance (all approvers incl. a team) with locks, notifications, My Work and the "me" filter', async () => {
    itemId = await newItem('Road resurfacing');
    expectStatus(await dan.call('PUT', `/v1/items/${itemId}/columns/${budget}`, { value: { amount: '1250.5' } }), 200);
    // Never a plain cell write.
    expect((await dan.call('PUT', `/v1/items/${itemId}/columns/${approval}`, { value: { state: 'approved' } })).status).toBe(400);
    expect((await ann.call('GET', `/v1/items/${itemId}/approvals/${approval}`)).body.viewer).toMatchObject({ canSubmit: true, canApprove: false });

    const submitted = expectStatus(await act(dan, itemId, 'submit'), 200).body;
    expect(submitted.value).toMatchObject({ state: 'pending', step: 0, round: 1, awaitingUserIds: [ann.userId] });
    expect(submitted.viewer).toMatchObject({ canWithdraw: true, canApprove: false });
    expect(await approvalNotifications(ann.userId, itemId, 'requested')).toBe(1);
    expectCode(await act(dan, itemId, 'submit'), 409, 'approval_invalid_state');

    // Locked while pending; other columns stay editable.
    expectCode(await dan.call('PUT', `/v1/items/${itemId}/columns/${budget}`, { value: { amount: '9' } }), 409, 'approval_locked');
    expectCode(
      await dan.call('POST', `/v1/boards/${boardId}/items/batch`, { itemIds: [itemId], action: 'set_cell', columnId: budget, value: { amount: '9' } }),
      409,
      'approval_locked',
    );
    expectStatus(await dan.call('PUT', `/v1/items/${itemId}/columns/${notes}`, { value: { text: 'still editable' } }), 200);

    expectCode(await act(bob, itemId, 'approve'), 403, 'approval_not_an_approver');
    const step2 = expectStatus(await act(ann, itemId, 'approve', { comment: 'Looks right' }), 200).body.value;
    expect(step2).toMatchObject({ state: 'pending', step: 1, awaitingUserIds: [bob.userId], awaitingTeamIds: [financeTeam] });
    expect(await approvalNotifications(bob.userId, itemId, 'requested')).toBe(1);
    expect(await approvalNotifications(cat.userId, itemId, 'requested')).toBe(1);

    // Cat is awaited through her team: My Work and the "pending on me" filter (in SQL).
    const work = expectStatus(await cat.call('GET', '/v1/my-work'), 200).body;
    expect(work.awaitingApproval.map((a: any) => [a.itemId, a.stepName, a.step])).toContainEqual([itemId, 'Finance', 1]);
    expect(expectStatus(await dan.call('GET', '/v1/my-work'), 200).body.awaitingApproval).toEqual([]);
    const mine = expectStatus(
      await cat.call('POST', `/v1/boards/${boardId}/items/query`, {
        filters: { conjunction: 'and', rules: [{ id: 'r', field: approval, operator: 'is_any_of', value: ['me'] }] },
        limit: 50,
      }),
      200,
    ).body;
    expect(mine.evaluation).toBe('sql');
    expect(mine.items.map((i: any) => i.id)).toEqual([itemId]);

    const byTeam = expectStatus(await act(cat, itemId, 'approve'), 200).body.value;
    expect(byTeam).toMatchObject({ state: 'pending', step: 1, awaitingUserIds: [bob.userId], awaitingTeamIds: [] });
    expectCode(await act(cat, itemId, 'approve'), 403, 'approval_not_an_approver');
  });

  it('reject (comment required) → resubmit as round 2, overdue reminders, reassign, approve', async () => {
    expectCode(await act(bob, itemId, 'reject'), 422, 'approval_comment_required');
    const rejected = expectStatus(await act(bob, itemId, 'reject', { comment: 'Needs a quote' }), 200).body.value;
    expect(rejected).toMatchObject({ state: 'rejected', step: 1 });
    expect(await approvalNotifications(dan.userId, itemId, 'rejected')).toBe(1);
    // Unlocked once decided.
    expectStatus(await dan.call('PUT', `/v1/items/${itemId}/columns/${budget}`, { value: { amount: '1180' } }), 200);

    const round2 = expectStatus(await act(dan, itemId, 'resubmit'), 200).body.value;
    expect(round2).toMatchObject({ state: 'pending', step: 0, round: 2 });
    expect(round2.rounds.map((r: any) => r.outcome)).toEqual(['rejected', null]);

    // Overdue reminder: the job is scheduled at the step's due time; drive the clock.
    const { rows } = await db().query(
      `select id, payload from jobs where queue = 'approvals.reminder' and payload->>'itemId' = $1 and (payload->>'round')::int = 2 and (payload->>'n')::int = 1`,
      [itemId],
    );
    expect(rows).toHaveLength(1);
    await db().query('update jobs set run_at = now() where id = $1', [rows[0].id]);
    await eventually(() => jobsDone([Number(rows[0].id)]));
    expect(await approvalNotifications(ann.userId, itemId, 'reminder')).toBe(1);
    const { rows: cell } = await db().query('select value from column_values where item_id = $1 and column_id = $2', [itemId, approval]);
    expect(cell[0].value.remindersSent).toBe(1);
    // Idempotent: the same reminder again (a retried/duplicated job) sends nothing.
    const { rows: dup } = await db().query(`insert into jobs (queue, payload) values ('approvals.reminder', $1) returning id`, [rows[0].payload]);
    await eventually(() => jobsDone([Number(dup[0].id)]));
    expect(await approvalNotifications(ann.userId, itemId, 'reminder')).toBe(1);
    // The next one is queued a day later.
    const { rows: next } = await db().query(`select run_at from jobs where queue = 'approvals.reminder' and payload->>'itemId' = $1 and (payload->>'n')::int = 2`, [itemId]);
    expect(next).toHaveLength(1);

    expectCode(await act(ann, itemId, 'withdraw'), 403, 'approval_forbidden');
    expectCode(await act(dan, itemId, 'reassign', { userIds: [cat.userId] }), 403, 'approval_forbidden');
    const moved = expectStatus(await act(alice, itemId, 'reassign', { userIds: [cat.userId] }), 200).body.value;
    expect(moved.awaitingUserIds).toEqual([cat.userId]);
    expectCode(await act(ann, itemId, 'approve'), 403, 'approval_not_an_approver');
    expectStatus(await act(cat, itemId, 'approve'), 200);
    expectStatus(await act(bob, itemId, 'approve'), 200);
    const done = expectStatus(await act(cat, itemId, 'approve'), 200).body;
    expect(done.value).toMatchObject({ state: 'approved', round: 2 });
    expect(done.value.rounds[1].outcome).toBe('approved');
    expect(await approvalNotifications(dan.userId, itemId, 'approved')).toBe(1);
  });

  it('audit-logs every decision and records it in item activity', async () => {
    const audit = expectStatus(await alice.call('GET', '/v1/admin/audit-log?action=approval.*&limit=100'), 200).body;
    const entries = audit.entries.filter((e: any) => e.targetId === itemId);
    const actions = entries.map((e: any) => e.action);
    expect(actions.filter((a: string) => a === 'approval.approved')).toHaveLength(5);
    for (const a of ['approval.submitted', 'approval.rejected', 'approval.resubmitted', 'approval.reassigned']) expect(actions).toContain(a);
    expect(entries.find((e: any) => e.action === 'approval.rejected').metadata.comment).toBe('Needs a quote');
    const { rows } = await db().query(`select payload from activity_log where item_id = $1 and event = 'approval_action' order by created_at`, [itemId]);
    expect(rows.map((r) => r.payload.action)).toEqual(['submit', 'approve', 'approve', 'reject', 'resubmit', 'reassign', 'approve', 'approve', 'approve']);
  });

  it('withdraw, duplicates start fresh, and the workflow condition "requires approval approved"', async () => {
    const working = labels.find((l) => !/done/i.test(l.label))!;
    const done = labels.find((l) => /done/i.test(l.label))!;
    expectStatus(
      await alice.call('PUT', `/v1/columns/${status}/workflow`, {
        initialLabelIds: [working.id],
        transitions: [
          { from: '*', to: [done.id], conditions: { approvedColumnIds: [approval] } },
          { from: '*', to: [working.id] },
        ],
      }),
      200,
    );
    const other = await newItem('Street lights');
    expectStatus(await dan.call('PUT', `/v1/items/${other}/columns/${status}`, { value: { labelId: working.id } }), 200);
    const refused = await dan.call('PUT', `/v1/items/${other}/columns/${status}`, { value: { labelId: done.id } });
    expectCode(refused, 422, 'workflow_condition_failed');
    expect(refused.body.failures).toEqual([{ kind: 'approval_required', columnIds: [approval] }]);
    // The approved item may move to done.
    expectStatus(await dan.call('PUT', `/v1/items/${itemId}/columns/${status}`, { value: { labelId: working.id } }), 200);
    expectStatus(await dan.call('PUT', `/v1/items/${itemId}/columns/${status}`, { value: { labelId: done.id } }), 200);

    expectStatus(await act(dan, other, 'submit'), 200);
    const withdrawn = expectStatus(await act(dan, other, 'withdraw'), 200).body.value;
    expect(withdrawn).toMatchObject({ state: 'not_started', round: 1 });
    expect(withdrawn.rounds[0].outcome).toBe('withdrawn');

    const copy = expectStatus(await dan.call('POST', `/v1/items/${itemId}/duplicate`), 201).body;
    expect(copy.values?.[approval] ?? null).toBeNull();
  });

  it('automations: "submit for approval" action and an "approval approved" trigger', async () => {
    const submitRule = expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/automations`, {
        trigger: { type: 'person_assigned', config: { columnId: people } },
        actions: [{ type: 'submit_for_approval', columnId: approval }],
      }),
      201,
    ).body;
    const approvedRule = expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/automations`, {
        trigger: { type: 'approval_approved', config: { columnId: approval } },
        actions: [{ type: 'set_column', columnId: notes, value: { text: 'Approved — release funds' } }],
      }),
      201,
    ).body;
    expect((await alice.call('POST', `/v1/boards/${boardId}/automations`, {
      trigger: { type: 'approval_rejected', config: { columnId: notes } },
      actions: [{ type: 'archive_item' }],
    })).status).toBe(400);

    const auto = await newItem('Bridge repair'); // assigning Ann fires the submit rule
    const pending = await eventually(async () => {
      const { rows } = await db().query('select value from column_values where item_id = $1 and column_id = $2', [auto, approval]);
      return rows[0]?.value?.state === 'pending' ? rows[0].value : null;
    });
    expect(pending.rounds[0].submittedBy).toBe(alice.userId); // the rule's creator
    expectStatus(await act(ann, auto, 'approve'), 200);
    expectStatus(await act(bob, auto, 'approve'), 200);
    expectStatus(await act(cat, auto, 'approve'), 200);
    await eventually(async () => {
      const { rows } = await db().query('select value from column_values where item_id = $1 and column_id = $2', [auto, notes]);
      return rows[0]?.value?.text === 'Approved — release funds';
    });
    // The run is marked succeeded after its writes commit, so it can trail the cell by a moment.
    await eventually(async () => {
      const runs = expectStatus(await alice.call('GET', `/v1/automations/${approvedRule.id}/runs`), 200).body;
      return runs.some((r: any) => r.status === 'succeeded');
    });
    expect(submitRule.id).toBeTruthy();
  });
});

describe('currency columns and the budget roll-up', () => {
  let owner: Session;
  let boardId: string;
  let groups: string[];
  let budget: string;
  let actual: string;
  let committed: string;

  beforeAll(async () => {
    owner = await signup({ fullName: 'Budget Owner' });
    const ws = expectStatus(await owner.call('GET', '/v1/workspaces'), 200).body[0].id;
    boardId = expectStatus(await owner.call('POST', '/v1/boards', { workspaceId: ws, name: 'Budget', template: 'blank' }), 201).body.id;
    expectStatus(await owner.call('POST', `/v1/boards/${boardId}/groups`, { title: 'Phase 2' }), 201);
    const col = async (title: string, settings: unknown) => expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type: 'currency', title, settings }), 201).body;
    const b = await col('Budget', { currency: 'ETB', budgetRole: 'budget' });
    budget = b.id;
    actual = (await col('Actual', { currency: 'ETB', budgetRole: 'actual' })).id;
    committed = (await col('Committed', { currency: 'ETB', budgetRole: 'committed', decimals: 0 })).id;
    // No org currency set: USD default.
    expect((await col('Plain', {})).settings.currency).toBe('USD');
    groups = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200).body.groups.map((g: any) => g.id);
  });

  it('validates and stores exact decimal strings', async () => {
    const item = expectStatus(await owner.call('POST', `/v1/boards/${boardId}/items`, { groupId: groups[0], name: 'x' }), 201).body.id;
    const set = (value: unknown) => owner.call('PUT', `/v1/items/${item}/columns/${budget}`, { value });
    expect(expectStatus(await set({ amount: '0.125' }), 200).body.value).toEqual({ amount: '0.13', currency: 'ETB' });
    expect(expectStatus(await set({ amount: '10', currency: 'usd' }), 200).body.value).toEqual({ amount: '10.00', currency: 'USD' });
    expect((await set({ amount: 'ten' })).status).toBe(400);
    expect((await set({ amount: '1', currency: 'XXQ' })).status).toBe(400);
    expect((await owner.call('PATCH', `/v1/columns/${budget}`, { settings: { currency: 'NOPE' } })).status).toBe(400);
    expectStatus(await owner.call('DELETE', `/v1/items/${item}`), 200);
  });

  it('sums budget vs committed vs actual per currency, per board and group; filters as a number in SQL', async () => {
    const add = async (group: string, name: string, values: Record<string, unknown>) => {
      const id = expectStatus(await owner.call('POST', `/v1/boards/${boardId}/items`, { groupId: group, name }), 201).body.id;
      for (const [columnId, value] of Object.entries(values)) expectStatus(await owner.call('PUT', `/v1/items/${id}/columns/${columnId}`, { value }), 200);
      return id;
    };
    await add(groups[0], 'Design', { [budget]: { amount: '200000000.10' }, [committed]: { amount: '150000000' }, [actual]: { amount: '0.10' } });
    await add(groups[0], 'Survey', { [budget]: { amount: '0.20' }, [actual]: { amount: '0.10' } });
    const usd = await add(groups[1], 'Import', { [budget]: { amount: '1000', currency: 'USD' }, [actual]: { amount: '1200.5', currency: 'USD' } });

    const summary = expectStatus(await owner.call('GET', `/v1/boards/${boardId}/budget-summary`), 200).body;
    expect(summary.columns.map((c: any) => c.role)).toEqual(['budget', 'actual', 'committed']);
    expect(summary.totals).toEqual([
      { currency: 'ETB', budget: '200000000.30', committed: '150000000.00', actual: '0.20', available: '50000000.10', itemCount: 2 },
      { currency: 'USD', budget: '1000.00', committed: '0.00', actual: '1200.50', available: '-200.50', itemCount: 1 },
    ]);
    expect(summary.groups[1].totals.map((t: any) => t.currency)).toEqual(['USD']);

    const res = expectStatus(
      await owner.call('POST', `/v1/boards/${boardId}/items/query`, {
        filters: { conjunction: 'and', rules: [{ id: 'r', field: actual, operator: 'gt', value: 1000 }] },
        sort: [{ field: budget, direction: 'desc' }],
        limit: 50,
      }),
      200,
    ).body;
    expect(res.evaluation).toBe('sql');
    expect(res.items.map((i: any) => i.id)).toEqual([usd]);

    const csv = await owner.call('GET', `/v1/boards/${boardId}/export.csv`);
    expect(csv.status).toBe(200);
    expect(String(csv.body)).toContain('200000000.10');
  });
});
