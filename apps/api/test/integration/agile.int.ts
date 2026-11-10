import { beforeAll, describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, signup, type Session } from './client';

/**
 * Agile features end to end: workflow enforcement on single and batch
 * writes (and create / move to board), item types, the sprint lifecycle,
 * releases with release notes, and every report endpoint.
 */

interface ScrumBoard {
  boardId: string;
  groupId: string;
  col: Record<string, string>;
}

const today = () => new Date().toISOString().slice(0, 10);
const daysFromNow = (n: number) => new Date(Date.now() + n * 86_400_000).toISOString().slice(0, 10);

async function scrumBoard(owner: Session, template = 'scrum', name = 'Scrum board'): Promise<ScrumBoard> {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const created = expectStatus(await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name, template }), 201);
  const full = expectStatus(await owner.call('GET', `/v1/boards/${created.body.id}`), 200);
  const col: Record<string, string> = {};
  for (const c of full.body.columns) if (c.scope === 'items') col[c.title] = c.id;
  return { boardId: created.body.id, groupId: full.body.groups[0].id, col };
}

async function createItem(s: Session, b: ScrumBoard, name: string, values?: Record<string, unknown>) {
  return s.call('POST', `/v1/boards/${b.boardId}/items`, { groupId: b.groupId, name, ...(values ? { values } : {}) });
}

async function setStatus(s: Session, b: ScrumBoard, itemId: string, labelId: string | null) {
  return s.call('PUT', `/v1/items/${itemId}/columns/${b.col.Status}`, { value: labelId ? { labelId } : null });
}

/** Walks an item through the template workflow to `done`. */
async function finish(s: Session, b: ScrumBoard, itemId: string) {
  expectStatus(await setStatus(s, b, itemId, 'in_progress'), 200);
  expectStatus(await setStatus(s, b, itemId, 'in_review'), 200);
  expectStatus(await setStatus(s, b, itemId, 'done'), 200);
}

describe('agile: workflows and item types', () => {
  let alice: Session;
  let bob: Session;
  let board: ScrumBoard;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Alice Agile' });
    bob = await addMember(alice, 'member');
    board = await scrumBoard(alice);
  });

  it('applies the Scrum template: settings, item types and the status workflow', async () => {
    const settings = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/agile`), 200).body;
    expect(settings.sprintsEnabled).toBe(true);
    expect(settings.sprintColumnId).toBe(board.col.Sprint);
    expect(settings.estimateColumnId).toBe(board.col['Story points']);
    expect(settings.itemTypeColumnId).toBe(board.col.Type);
    expect(settings.itemTypes.map((t: { id: string }) => t.id)).toEqual(['epic', 'story', 'task', 'bug', 'subtask']);
    expect(settings.doneLabelIds).toEqual(['done']);
    const wf = expectStatus(await alice.call('GET', `/v1/columns/${board.col.Status}/workflow`), 200).body;
    expect(wf.workflow.initialLabelIds).toEqual(['todo']);
    expect(wf.workflow.transitions[0].conditions.requiredColumnIds).toEqual([board.col['Story points']]);
  });

  it('enters new items at the initial label with the default type', async () => {
    const item = expectStatus(await createItem(alice, board, 'Fresh story'), 201).body;
    expect(item.values[board.col.Status]).toEqual({ labelId: 'todo' });
    expect(item.values[board.col.Type]).toEqual({ typeId: 'story' });
    const history = expectStatus(await alice.call('GET', `/v1/items/${item.id}/status-history`), 200).body;
    expect(history).toMatchObject([{ fromLabelId: null, toLabelId: 'todo', source: 'create' }]);
  });

  it('enforces transitions and conditions on single cell writes', async () => {
    const item = expectStatus(await createItem(alice, board, 'Story without points'), 201).body;

    const skip = expectStatus(await setStatus(alice, board, item.id, 'done'), 422).body;
    expect(skip.code).toBe('workflow_transition_not_allowed');
    expect(skip.allowedLabelIds).toEqual([]);
    expect(skip.blocked).toEqual([
      { labelId: 'in_progress', failures: [{ kind: 'required_columns', columnIds: [board.col['Story points']] }] },
    ]);

    const noPoints = expectStatus(await setStatus(alice, board, item.id, 'in_progress'), 422).body;
    expect(noPoints.code).toBe('workflow_condition_failed');
    expect(noPoints.failures).toEqual([{ kind: 'required_columns', columnIds: [board.col['Story points']] }]);

    expectStatus(await alice.call('PUT', `/v1/items/${item.id}/columns/${board.col['Story points']}`, { value: { number: 3 } }), 200);
    expectStatus(await setStatus(alice, board, item.id, 'in_progress'), 200);

    const options = expectStatus(await alice.call('GET', `/v1/items/${item.id}/transitions`), 200).body;
    const status = options.columns.find((c: { columnId: string }) => c.columnId === board.col.Status);
    expect(status).toMatchObject({ hasWorkflow: true, currentLabelId: 'in_progress', allowedLabelIds: ['todo', 'in_review'], canClear: false });

    // Clearing is not a transition the workflow allows.
    expect(expectStatus(await setStatus(alice, board, item.id, null), 422).body.code).toBe('workflow_transition_not_allowed');

    const history = expectStatus(await alice.call('GET', `/v1/items/${item.id}/status-history`), 200).body;
    expect(history.map((h: { toLabelId: string }) => h.toLabelId)).toEqual(['in_progress', 'todo']);
  });

  it('enforces the workflow on batch set_cell atomically', async () => {
    const a = expectStatus(await createItem(alice, board, 'Batch A', { [board.col['Story points']]: { number: 1 } }), 201).body;
    const b = expectStatus(await createItem(alice, board, 'Batch B', { [board.col['Story points']]: { number: 2 } }), 201).body;
    expectStatus(await setStatus(alice, board, a.id, 'in_progress'), 200);

    // b is still To do, so To do → In review is refused — and nothing changes for a either.
    const refused = expectStatus(
      await alice.call('POST', `/v1/boards/${board.boardId}/items/batch`, {
        itemIds: [a.id, b.id],
        action: 'set_cell',
        columnId: board.col.Status,
        value: { labelId: 'in_review' },
      }),
      422,
    ).body;
    expect(refused).toMatchObject({ code: 'workflow_transition_not_allowed', itemId: b.id, fromLabelId: 'todo', toLabelId: 'in_review' });
    const { rows } = await db().query(`select value from column_values where item_id = $1 and column_id = $2`, [a.id, board.col.Status]);
    expect(rows[0].value).toEqual({ labelId: 'in_progress' });

    expectStatus(await setStatus(alice, board, b.id, 'in_progress'), 200);
    expectStatus(
      await alice.call('POST', `/v1/boards/${board.boardId}/items/batch`, {
        itemIds: [a.id, b.id],
        action: 'set_cell',
        columnId: board.col.Status,
        value: { labelId: 'in_review' },
      }),
      201,
    );
  });

  it('applies owner-only and assignee-only conditions, and only owners edit workflows', async () => {
    const current = expectStatus(await alice.call('GET', `/v1/columns/${board.col.Status}/workflow`), 200).body.workflow;
    const strict = {
      ...current,
      transitions: [
        ...current.transitions.filter((t: { from: string }) => t.from !== 'in_review' && t.from !== 'in_progress'),
        { from: 'in_progress', to: ['in_review'], conditions: { onlyAssignees: true, assigneeColumnId: board.col.Assignee } },
        { from: 'in_review', to: ['done'], conditions: { onlyBoardOwners: true } },
      ],
    };
    expectStatus(await bob.call('PUT', `/v1/columns/${board.col.Status}/workflow`, strict), 403);
    expectStatus(await alice.call('PUT', `/v1/columns/${board.col.Status}/workflow`, strict), 200);

    const item = expectStatus(await createItem(alice, board, 'Guarded', { [board.col['Story points']]: { number: 2 } }), 201).body;
    expectStatus(await setStatus(bob, board, item.id, 'in_progress'), 200);
    const notAssigned = expectStatus(await setStatus(bob, board, item.id, 'in_review'), 422).body;
    expect(notAssigned.failures).toEqual([{ kind: 'only_assignees' }]);
    expectStatus(await bob.call('PUT', `/v1/items/${item.id}/columns/${board.col.Assignee}`, { value: { userIds: [bob.userId] } }), 200);
    expectStatus(await setStatus(bob, board, item.id, 'in_review'), 200);
    expect(expectStatus(await setStatus(bob, board, item.id, 'done'), 422).body.failures).toEqual([{ kind: 'only_board_owners' }]);
    expectStatus(await setStatus(alice, board, item.id, 'done'), 200);

    // Restore the template workflow for the other tests.
    expectStatus(await alice.call('PUT', `/v1/columns/${board.col.Status}/workflow`, current), 200);
  });

  it('validates item-type required columns on create and update, flagging grandfathered items', async () => {
    const old = expectStatus(await createItem(alice, board, 'Old bug'), 201).body;

    const missing = expectStatus(await createItem(alice, board, 'Bug without priority', { [board.col.Type]: { typeId: 'bug' } }), 422).body;
    expect(missing).toMatchObject({ code: 'item_type_required_columns', typeId: 'bug', missingColumnIds: [board.col.Priority] });

    const bug = expectStatus(
      await createItem(alice, board, 'Proper bug', { [board.col.Type]: { typeId: 'bug' }, [board.col.Priority]: { labelId: 'high' } }),
      201,
    ).body;
    expect(bug.values[board.col.Type]).toEqual({ typeId: 'bug' });
    const cleared = expectStatus(await alice.call('PUT', `/v1/items/${bug.id}/columns/${board.col.Priority}`, { value: null }), 422).body;
    expect(cleared.code).toBe('item_type_required_columns');

    // Switching an existing item to Bug needs a priority first.
    expectStatus(await alice.call('PUT', `/v1/items/${old.id}/columns/${board.col.Type}`, { value: { typeId: 'bug' } }), 422);
    expectStatus(await alice.call('PUT', `/v1/items/${old.id}/columns/${board.col.Type}`, { value: { typeId: 'nope' } }), 400);

    // A rule added later grandfathers existing items: they are flagged, not blocked.
    const settings = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/agile`), 200).body;
    const types = settings.itemTypes.map((t: { id: string; requiredColumnIds: string[] }) =>
      t.id === 'story' ? { ...t, requiredColumnIds: [board.col.Assignee] } : t,
    );
    expectStatus(await alice.call('PATCH', `/v1/boards/${board.boardId}/agile`, { itemTypes: types }), 200);
    const info = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/agile/items`), 200).body;
    const flagged = info.items.find((i: { itemId: string }) => i.itemId === old.id);
    expect(flagged.missingRequiredColumnIds).toEqual([board.col.Assignee]);
    expectStatus(await alice.call('PUT', `/v1/items/${old.id}/columns/${board.col['Story points']}`, { value: { number: 1 } }), 200);
    expectStatus(await alice.call('PATCH', `/v1/boards/${board.boardId}/agile`, { itemTypes: settings.itemTypes }), 200);
  });

  it('checks arriving statuses against the target workflow when moving between boards', async () => {
    const target = await scrumBoard(alice, 'scrum', 'Target scrum');
    const item = expectStatus(await createItem(alice, board, 'Mover', { [board.col['Story points']]: { number: 5 } }), 201).body;
    expectStatus(await setStatus(alice, board, item.id, 'in_progress'), 200);

    const refused = expectStatus(
      await alice.call('POST', `/v1/items/${item.id}/move-to-board`, { boardId: target.boardId, groupId: target.groupId }),
      422,
    ).body;
    expect(refused).toMatchObject({ code: 'workflow_transition_not_allowed', columnId: target.col.Status, allowedLabelIds: ['todo'] });

    expectStatus(
      await alice.call('POST', `/v1/items/${item.id}/move-to-board`, {
        boardId: target.boardId,
        groupId: target.groupId,
        statusLabels: { [target.col.Status]: 'todo' },
      }),
      201,
    );
    const moved = expectStatus(await alice.call('GET', `/v1/boards/${target.boardId}`), 200).body;
    const arrived = moved.groups.flatMap((g: { items: Array<{ id: string; values: Record<string, unknown> }> }) => g.items).find((i: { id: string }) => i.id === item.id);
    expect(arrived.values[target.col.Status]).toEqual({ labelId: 'todo' });
    expect(arrived.values[target.col.Type]).toEqual({ typeId: 'story' });
    expect(arrived.values[target.col['Story points']]).toEqual({ number: 5 });
  });
});

describe('agile: sprints, backlog and releases', () => {
  let alice: Session;
  let board: ScrumBoard;
  const ids: Record<string, string> = {};
  let sprint1: string;
  let sprint2: string;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Scrum Master' });
    board = await scrumBoard(alice);
    for (const [name, points] of [['A', 3], ['B', 5], ['C', 2], ['D', 1]] as const) {
      ids[name] = expectStatus(await createItem(alice, board, `Story ${name}`, { [board.col['Story points']]: { number: points } }), 201).body.id;
    }
  });

  it('plans and starts a sprint, one active per board', async () => {
    sprint1 = expectStatus(
      await alice.call('POST', `/v1/boards/${board.boardId}/sprints`, { goal: 'Ship sign-up', endDate: daysFromNow(13), capacityPoints: 7 }),
      201,
    ).body.id;
    sprint2 = expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/sprints`, {}), 201).body.id;
    expectStatus(await alice.call('POST', `/v1/sprints/${sprint1}/items`, { itemIds: [ids.A, ids.B] }), 200);

    const planned = expectStatus(await alice.call('GET', `/v1/sprints/${sprint1}`), 200).body;
    expect(planned).toMatchObject({ name: 'Sprint 1', state: 'planned', itemCount: 2, points: 8, capacityPoints: 7, overCapacityBy: 1 });

    const started = expectStatus(await alice.call('POST', `/v1/sprints/${sprint1}/start`, {}), 200).body;
    expect(started).toMatchObject({ state: 'active', startDate: today(), committed: { count: 2, points: 8 } });

    const second = expectStatus(await alice.call('POST', `/v1/sprints/${sprint2}/start`, { endDate: daysFromNow(20) }), 409).body;
    expect(second).toMatchObject({ code: 'sprint_already_active', activeSprintId: sprint1 });
  });

  it('tracks scope changes, completion and the burndown while active', async () => {
    expectStatus(await alice.call('POST', `/v1/sprints/${sprint1}/items`, { itemIds: [ids.C] }), 200);
    expectStatus(await alice.call('POST', `/v1/sprints/${sprint1}/items/remove`, { itemIds: [ids.B] }), 200);
    // An estimate change inside the active sprint is a scope change too.
    expectStatus(await alice.call('PUT', `/v1/items/${ids.A}/columns/${board.col['Story points']}`, { value: { number: 4 } }), 200);
    await finish(alice, board, ids.A);

    const burndown = expectStatus(await alice.call('GET', `/v1/sprints/${sprint1}/burndown`), 200).body;
    expect(burndown).toMatchObject({ unit: 'points', committed: 8, scopeAtEnd: 6, completedAtEnd: 4, remainingAtEnd: 2, added: 2, removed: 5 });
    expect(burndown.scopeChanges.map((c: { kind: string; delta: number }) => [c.kind, c.delta])).toEqual([
      ['added', 2],
      ['removed', -5],
      ['estimate', 1],
    ]);
    expect(burndown.days[0]).toMatchObject({ date: today(), ideal: 8, remaining: 2 });
    expect(burndown.days).toHaveLength(14);

    const byCount = expectStatus(await alice.call('GET', `/v1/sprints/${sprint1}/burndown?unit=count`), 200).body;
    expect(byCount).toMatchObject({ committed: 2, scopeAtEnd: 2, completedAtEnd: 1 });
  });

  it('shows the backlog by rank and re-ranks items', async () => {
    const backlog = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/backlog`), 200).body;
    expect(backlog.sprints.map((s: { id: string; state: string }) => [s.id, s.state])).toEqual([
      [sprint1, 'active'],
      [sprint2, 'planned'],
    ]);
    expect(backlog.sprints[0].items.map((i: { itemId: string }) => i.itemId)).toEqual([ids.A, ids.C]);
    // The template's sample stories rank first (they were there before); ours follow in creation order.
    const ours = (list: Array<{ itemId: string }>) => list.map((i) => i.itemId).filter((id) => Object.values(ids).includes(id));
    expect(ours(backlog.backlog.items)).toEqual([ids.B, ids.D]);
    expect(backlog.backlog.items).toHaveLength(6);

    expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/backlog/rank`, { itemIds: [ids.D], afterItemId: null }), 200);
    const reranked = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/backlog`), 200).body;
    expect(reranked.backlog.items[0].itemId).toBe(ids.D);
    expect(ours(reranked.backlog.items)).toEqual([ids.D, ids.B]);
    expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/backlog/rank`, { itemIds: [ids.D], afterItemId: ids.D }), 400);
  });

  it('completes the sprint, carrying unfinished items into a new sprint', async () => {
    const done = expectStatus(await alice.call('POST', `/v1/sprints/${sprint1}/complete`, { moveOpenItemsTo: 'new_sprint' }), 200).body;
    expect(done.sprint.state).toBe('closed');
    expect(done.committed).toEqual({ points: 8, count: 2 });
    expect(done.completed).toEqual({ points: 4, count: 1 });
    expect(done.movedItemIds).toEqual([ids.C]);
    const nextId = done.movedTo.sprintId;
    expect(nextId).toBeTruthy();

    const info = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/agile/items`), 200).body;
    const sprintOf = (id: string) => info.items.find((i: { itemId: string }) => i.itemId === id).sprintId;
    expect(sprintOf(ids.C)).toBe(nextId);
    expect(sprintOf(ids.A)).toBe(sprint1);

    expect(expectStatus(await alice.call('POST', `/v1/sprints/${sprint1}/items`, { itemIds: [ids.D] }), 422).body.code).toBe('sprint_closed');
    const cached = expectStatus(await alice.call('GET', `/v1/sprints/${sprint1}/burndown`), 200).body;
    expect(cached).toMatchObject({ cached: true, completedAtEnd: 4 });

    const velocity = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/reports/velocity`), 200).body;
    expect(velocity.sprints).toEqual([expect.objectContaining({ sprintId: sprint1, committed: 8, completed: 4 })]);
    expect(velocity.averageCompleted).toBe(4);

    // The next sprint can start now; deleting the planned one returns its items.
    expectStatus(await alice.call('POST', `/v1/sprints/${sprint2}/items`, { itemIds: [ids.D] }), 200);
    expectStatus(await alice.call('DELETE', `/v1/sprints/${sprint2}`), 200);
    const after = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/agile/items`), 200).body;
    expect(after.items.find((i: { itemId: string }) => i.itemId === ids.D).sprintId).toBeNull();
    expectStatus(await alice.call('POST', `/v1/sprints/${nextId}/start`, { endDate: daysFromNow(14) }), 200);
  });

  it('manages versions, release notes and releasing with unresolved items', async () => {
    const v1 = expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/releases`, { name: 'v1.0', releaseDate: daysFromNow(7) }), 201).body;
    const v2 = expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/releases`, { name: 'v1.1' }), 201).body;
    expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/releases`, { name: 'V1.0' }), 409);

    const bug = expectStatus(
      await createItem(alice, board, 'Login bug', { [board.col.Type]: { typeId: 'bug' }, [board.col.Priority]: { labelId: 'high' } }),
      201,
    ).body;
    expectStatus(await alice.call('POST', `/v1/releases/${v1.id}/items`, { itemIds: [ids.A, ids.C] }), 200);
    expectStatus(await alice.call('PUT', `/v1/items/${bug.id}/fix-versions`, { releaseIds: [v1.id, v2.id] }), 200);

    const notes = expectStatus(await alice.call('GET', `/v1/releases/${v1.id}/notes`), 200).body;
    expect(notes.totals).toEqual({ items: 3, done: 1 });
    expect(notes.groups.map((g: { name: string; items: unknown[] }) => [g.name, g.items.length])).toEqual([
      ['Story', 2],
      ['Bug', 1],
    ]);
    expect(notes.groups[0].items.find((i: { itemId: string }) => i.itemId === ids.A).status).toMatchObject({ labelId: 'done', label: 'Done' });
    expect(notes.markdown).toContain('# v1.0');
    expect(notes.markdown).toContain('## Bug');
    expect(notes.markdown).toContain('- Story A');

    const blocked = expectStatus(await alice.call('POST', `/v1/releases/${v1.id}/release`, {}), 422).body;
    expect(blocked.code).toBe('release_has_unresolved_items');
    expect(blocked.unresolvedItems.map((i: { itemId: string }) => i.itemId).sort()).toEqual([ids.C, bug.id].sort());

    const released = expectStatus(
      await alice.call('POST', `/v1/releases/${v1.id}/release`, { unresolved: 'move', moveToReleaseId: v2.id }),
      200,
    ).body;
    expect(released.release).toMatchObject({ released: true, itemCount: 1, doneCount: 1 });
    const info = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/agile/items`), 200).body;
    const versionsOf = (id: string) => info.items.find((i: { itemId: string }) => i.itemId === id).fixVersionIds;
    expect(versionsOf(ids.C)).toEqual([v2.id]);
    expect(versionsOf(bug.id)).toEqual([v2.id]);
    expect(versionsOf(ids.A)).toEqual([v1.id]);

    const list = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/releases`), 200).body;
    expect(list.map((r: { name: string; itemCount: number }) => [r.name, r.itemCount])).toEqual([
      ['v1.0', 1],
      ['v1.1', 2],
    ]);
  });
});

describe('agile: reports on a seeded board', () => {
  let alice: Session;
  let board: ScrumBoard;
  const item: Record<string, string> = {};

  beforeAll(async () => {
    alice = await signup({ fullName: 'Report Reader' });
    board = await scrumBoard(alice, 'kanban', 'Flow board');
    for (const name of ['P', 'Q', 'R']) item[name] = expectStatus(await createItem(alice, board, `Work ${name}`), 201).body.id;
    await finish(alice, board, item.P);
    await finish(alice, board, item.Q);
    // Reopened after done, then done again.
    expectStatus(await setStatus(alice, board, item.Q, 'in_progress'), 200);
    expectStatus(await setStatus(alice, board, item.Q, 'in_review'), 200);
    expectStatus(await setStatus(alice, board, item.Q, 'done'), 200);
    expectStatus(await setStatus(alice, board, item.R, 'in_progress'), 200);
  });

  it('cumulative flow: items per status per day', async () => {
    const cfd = expectStatus(
      await alice.call('GET', `/v1/boards/${board.boardId}/reports/cumulative-flow?from=${daysFromNow(-2)}&to=${today()}`),
      200,
    ).body;
    expect(cfd.columnId).toBe(board.col.Status);
    expect(cfd.days.map((d: { date: string }) => d.date)).toEqual([daysFromNow(-2), daysFromNow(-1), today()]);
    expect(cfd.days[0].counts).toEqual({});
    // The template's two items plus the three created here.
    expect(cfd.days[2].counts).toEqual({ todo: 2, done: 2, in_progress: 1 });
    expect(cfd.labels.map((l: { id: string }) => l.id)).toContain('in_review');
  });

  it('cycle and lead time: distribution and percentiles of finished items', async () => {
    const report = expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/reports/cycle-time?from=${today()}&to=${today()}`), 200).body;
    expect(report.initialLabelIds).toEqual(['todo']);
    expect(report.cycle.count).toBe(2);
    expect(report.lead.count).toBe(2);
    expect(report.cycle.p50).toBeGreaterThanOrEqual(0);
    expect(report.items.map((i: { itemId: string }) => i.itemId).sort()).toEqual([item.P, item.Q].sort());
  });

  it('created vs resolved per day (a reopened item resolves twice)', async () => {
    const report = expectStatus(
      await alice.call('GET', `/v1/boards/${board.boardId}/reports/created-vs-resolved?from=${daysFromNow(-1)}&to=${today()}`),
      200,
    ).body;
    expect(report.days).toEqual([
      { date: daysFromNow(-1), created: 0, resolved: 0, cumulativeCreated: 0, cumulativeResolved: 0 },
      { date: today(), created: 5, resolved: 3, cumulativeCreated: 5, cumulativeResolved: 3 },
    ]);
    expectStatus(await alice.call('GET', `/v1/boards/${board.boardId}/reports/created-vs-resolved?from=${today()}&to=${daysFromNow(-3)}`), 400);
  });

  it('backfills older status changes from the activity log', async () => {
    const old = item.R;
    const ago = (n: number) => new Date(Date.now() - n * 86_400_000).toISOString();
    await db().query(`update items set created_at = $2 where id = $1`, [old, ago(12)]);
    await db().query(
      `insert into activity_log (board_id, item_id, actor_user_id, event, payload, created_at) values
       ($1, $2, $3, 'column_value_changed', $4, $5), ($1, $2, $3, 'column_value_changed', $6, $7)`,
      [
        board.boardId,
        old,
        alice.userId,
        JSON.stringify({ columnId: board.col.Status, columnTitle: 'Status', from: null, to: { labelId: 'todo' } }),
        ago(10),
        JSON.stringify({ columnId: board.col.Status, columnTitle: 'Status', from: { labelId: 'todo' }, to: { labelId: 'in_review' } }),
        ago(8),
      ],
    );
    const first = expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/agile/backfill-history`), 200).body;
    expect(first.inserted).toBe(2);
    const again = expectStatus(await alice.call('POST', `/v1/boards/${board.boardId}/agile/backfill-history`), 200).body;
    expect(again.inserted).toBe(0);

    const cfd = expectStatus(
      await alice.call('GET', `/v1/boards/${board.boardId}/reports/cumulative-flow?from=${daysFromNow(-9)}&to=${daysFromNow(-7)}`),
      200,
    ).body;
    expect(cfd.days.map((d: { counts: Record<string, number> }) => d.counts)).toEqual([{ todo: 1 }, { in_review: 1 }, { in_review: 1 }]);
  });
});
