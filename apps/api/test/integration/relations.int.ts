import { randomUUID } from 'node:crypto';
import { afterAll, describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, signup, type Session } from './client';

afterAll(async () => {
  await db().end();
});

async function makeBoard(owner: Session, type: 'main' | 'private' = 'main') {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name: `Rel ${randomUUID().slice(0, 6)}`, template: 'blank', type }),
    201,
  ).body;
  const full = expectStatus(await owner.call('GET', `/v1/boards/${board.id}`), 200).body;
  return { id: board.id as string, groupId: full.groups[0].id as string, columns: full.columns as any[] };
}

async function column(owner: Session, boardId: string, type: string, title: string, settings?: unknown) {
  return expectStatus(await owner.call('POST', `/v1/boards/${boardId}/columns`, { type, title, settings }), 201).body;
}

async function item(owner: Session, board: { id: string; groupId: string }, name: string) {
  return expectStatus(await owner.call('POST', `/v1/boards/${board.id}/items`, { groupId: board.groupId, name }), 201).body.id as string;
}

async function setCell(owner: Session, itemId: string, columnId: string, value: unknown, status = 200) {
  return expectStatus(await owner.call('PUT', `/v1/items/${itemId}/columns/${columnId}`, { value }), status).body;
}

async function boardItem(owner: Session, boardId: string, itemId: string) {
  const board = expectStatus(await owner.call('GET', `/v1/boards/${boardId}`), 200).body;
  return board.groups.flatMap((g: any) => g.items).find((i: any) => i.id === itemId);
}

describe('item links', () => {
  it('links both ways, hides items on restricted boards and refuses cycles', async () => {
    const admin = await signup();
    const bob = await addMember(admin, 'member');
    const open = await makeBoard(admin);
    const secret = await makeBoard(admin, 'private');
    const a = await item(admin, open, 'A');
    const b = await item(admin, open, 'B');
    const s = await item(admin, secret, 'Secret plan');

    expectStatus(await admin.call('POST', `/v1/items/${a}/links`, { type: 'blocks', itemId: b }), 201);
    expectStatus(await admin.call('POST', `/v1/items/${a}/links`, { type: 'relates_to', itemId: s }), 201);

    const fromB = expectStatus(await admin.call('GET', `/v1/items/${b}/links`), 200).body;
    expect(fromB.links).toEqual([expect.objectContaining({ type: 'is_blocked_by', restricted: false, item: expect.objectContaining({ id: a, name: 'A' }) })]);

    const asBob = expectStatus(await bob.call('GET', `/v1/items/${a}/links`), 200).body;
    const restricted = asBob.links.find((l: any) => l.type === 'relates_to');
    expect(restricted).toEqual(expect.objectContaining({ restricted: true }));
    expect(JSON.stringify(asBob)).not.toContain('Secret plan');
    expect(JSON.stringify(asBob)).not.toContain(s);
    // Bob cannot link to what he cannot see.
    expectStatus(await bob.call('POST', `/v1/items/${b}/links`, { type: 'relates_to', itemId: s }), 404);

    // b blocks a would close a → b → a.
    const cycle = await admin.call('POST', `/v1/items/${b}/links`, { type: 'blocks', itemId: a });
    expect(cycle.status).toBe(400);
    expect(JSON.stringify(cycle.body)).toMatch(/cycle/);
    expectStatus(await admin.call('POST', `/v1/items/${a}/links`, { type: 'blocks', itemId: b }), 409);
  });

  it('builds a cross-board hierarchy with roll-up, one parent and a depth limit', async () => {
    const admin = await signup();
    const roadmap = await makeBoard(admin);
    const team = await makeBoard(admin);
    const status = team.columns.find((c) => c.type === 'status') ?? (await column(admin, team.id, 'status', 'Status'));
    const epic = await item(admin, roadmap, 'Epic');
    const s1 = await item(admin, team, 'Story 1');
    const s2 = await item(admin, team, 'Story 2');
    expectStatus(await admin.call('POST', `/v1/items/${epic}/links`, { type: 'child', itemId: s1 }), 201);
    expectStatus(await admin.call('POST', `/v1/items/${s2}/links`, { type: 'parent', itemId: epic }), 201);
    const doneId = status.settings.labels.find((l: any) => l.isDone).id;
    await setCell(admin, s1, status.id, { labelId: doneId });

    expect((await boardItem(admin, roadmap.id, epic)).childProgress).toEqual({ done: 1, total: 2 });
    expectStatus(await admin.call('POST', `/v1/items/${s1}/links`, { type: 'parent', itemId: s2 }), 409);
    // Cycle: the epic cannot become a child of its own story.
    expectStatus(await admin.call('POST', `/v1/items/${epic}/links`, { type: 'parent', itemId: s1 }), 400);

    // Depth: epic → s1 → c1 → c2 → c3 is 5 levels; a sixth is refused.
    let parent = s1;
    for (const name of ['c1', 'c2', 'c3']) {
      const child = await item(admin, team, name);
      expectStatus(await admin.call('POST', `/v1/items/${parent}/links`, { type: 'child', itemId: child }), 201);
      parent = child;
    }
    const tooDeep = await item(admin, team, 'c4');
    expectStatus(await admin.call('POST', `/v1/items/${parent}/links`, { type: 'child', itemId: tooDeep }), 400);
  });
});

describe('connect boards and mirror', () => {
  it('connects two-way and mirrors values into the board payload and CSV', async () => {
    const admin = await signup();
    const projects = await makeBoard(admin);
    const tasks = await makeBoard(admin);
    const hours = await column(admin, tasks.id, 'number', 'Hours');
    const connect = await column(admin, projects.id, 'connect_boards', 'Tasks', { boardIds: [tasks.id], twoWay: true });
    expect(connect.settings.pairedColumnId).toBeTruthy();
    const mirror = await column(admin, projects.id, 'mirror', 'Total hours', {
      connectColumnId: connect.id,
      targets: { [tasks.id]: hours.id },
      aggregation: 'sum',
    });
    expect(mirror.settings.resultKind).toBe('number');

    const p = await item(admin, projects, 'Website');
    const t1 = await item(admin, tasks, 'Design');
    const t2 = await item(admin, tasks, 'Build');
    await setCell(admin, t1, hours.id, { number: 3 });
    await setCell(admin, t2, hours.id, { number: 4.5 });
    const written = await setCell(admin, p, connect.id, { itemIds: [t1, t2] });
    expect(written.value).toEqual({ itemIds: [t1, t2] });
    expect(written.computed[mirror.id]).toMatchObject({ number: 7.5 });

    const project = await boardItem(admin, projects.id, p);
    expect(project.values[connect.id]).toMatchObject({ itemIds: [t1, t2], restrictedCount: 0 });
    expect(project.values[mirror.id]).toMatchObject({ kind: 'number', number: 7.5 });

    // The other side shows the link through the paired column.
    const task = await boardItem(admin, tasks.id, t1);
    expect(task.values[connect.settings.pairedColumnId]).toMatchObject({ itemIds: [p], items: [expect.objectContaining({ name: 'Website' })] });

    // Unlinking from the other side updates this side.
    await setCell(admin, t2, connect.settings.pairedColumnId, { itemIds: [] });
    expect((await boardItem(admin, projects.id, p)).values[mirror.id]).toMatchObject({ number: 3 });

    // Ids must be on the connected boards.
    const stray = await item(admin, projects, 'Not a task');
    await setCell(admin, p, connect.id, { itemIds: [stray] }, 400);

    const csv = expectStatus(await admin.call('GET', `/v1/boards/${projects.id}/export.csv`), 200).body as string;
    expect(csv).toContain('Total hours');
    expect(csv).toMatch(/Website,.*Design.*,3/);

    // Read-only.
    await setCell(admin, p, mirror.id, { number: 1 }, 400);
  });
});

describe('formula and progress', () => {
  it('validates formulas at save and computes per item', async () => {
    const admin = await signup();
    const board = await makeBoard(admin);
    const budget = await column(admin, board.id, 'number', 'Budget');
    const bad = await admin.call('POST', `/v1/boards/${board.id}/columns`, { type: 'formula', title: 'F', settings: { formula: '{Nope} * 2' } });
    expect(bad.status).toBe(400);
    const f = await column(admin, board.id, 'formula', 'Double', { formula: '{Budget} * 2' });
    expect(f.settings).toMatchObject({ formula: `{${budget.id}} * 2`, resultType: 'number' });
    const g = await column(admin, board.id, 'formula', 'Ratio', { formula: '100 / {Double}' });
    // Double referencing Ratio would be circular.
    const cyc = await admin.call('PATCH', `/v1/columns/${f.id}`, { settings: { formula: '{Ratio} + 1' } });
    expect(cyc.status).toBe(400);
    expect(JSON.stringify(cyc.body)).toMatch(/circular/);

    const i = await item(admin, board, 'Row');
    const written = await setCell(admin, i, budget.id, { number: 25 });
    expect(written.computed[f.id]).toMatchObject({ type: 'number', value: 50 });
    const row = await boardItem(admin, board.id, i);
    expect(row.values[g.id]).toMatchObject({ value: 2 });
    const empty = await boardItem(admin, board.id, await item(admin, board, 'Empty'));
    expect(empty.values[g.id]).toMatchObject({ type: 'error', error: { code: '#DIV/0!' } });
  });

  it('computes progress from weighted status columns', async () => {
    const admin = await signup();
    const board = await makeBoard(admin);
    const s1 = await column(admin, board.id, 'status', 'Dev');
    const s2 = await column(admin, board.id, 'status', 'QA');
    const progress = await column(admin, board.id, 'progress', 'Progress', {
      columns: [
        { columnId: s1.id, weight: 3 },
        { columnId: s2.id, weight: 1 },
      ],
    });
    const i = await item(admin, board, 'Feature');
    await setCell(admin, i, s1.id, { labelId: 'done' });
    expect((await boardItem(admin, board.id, i)).values[progress.id]).toEqual({ percent: 75 });
  });
});

describe('strict dependencies', () => {
  it('shifts dependents with the blocker and refuses an early dependent', async () => {
    const admin = await signup();
    const board = await makeBoard(admin);
    const timeline = await column(admin, board.id, 'timeline', 'Timeline');
    const dep = await column(admin, board.id, 'dependency', 'Depends on', { mode: 'strict' });
    expect(dep.settings.dateColumnId).toBe(timeline.id);
    const a = await item(admin, board, 'Design');
    const b = await item(admin, board, 'Build');
    const c = await item(admin, board, 'Ship');
    await setCell(admin, a, timeline.id, { from: '2026-03-01', to: '2026-03-05' });
    await setCell(admin, b, timeline.id, { from: '2026-03-07', to: '2026-03-10' });
    await setCell(admin, c, timeline.id, { from: '2026-03-12', to: '2026-03-12' });
    await setCell(admin, b, dep.id, { itemIds: [a] });
    await setCell(admin, c, dep.id, { itemIds: [b] });

    // A ends 3 days later → B and C move 3 days, keeping their gaps.
    await setCell(admin, a, timeline.id, { from: '2026-03-01', to: '2026-03-08' });
    expect((await boardItem(admin, board.id, b)).values[timeline.id]).toEqual({ from: '2026-03-10', to: '2026-03-13' });
    expect((await boardItem(admin, board.id, c)).values[timeline.id]).toEqual({ from: '2026-03-15', to: '2026-03-15' });
    expect((await boardItem(admin, board.id, b)).values[dep.id]).toMatchObject({ itemIds: [a], conflicts: [] });

    // The shift is an ordinary recorded change.
    const { rows } = await db().query(
      `select count(*)::int as n from domain_events where board_id = $1 and type = 'cell.changed' and item_id = $2 and payload->>'columnId' = $3`,
      [board.id, c, timeline.id],
    );
    expect(rows[0].n).toBe(2);

    await setCell(admin, b, timeline.id, { from: '2026-03-02', to: '2026-03-04' }, 400);
    // A dependency cycle is refused.
    await setCell(admin, a, dep.id, { itemIds: [c] }, 400);
  });
});

describe('time tracking', () => {
  it('starts and stops timers, adds manual entries and totals them', async () => {
    const admin = await signup();
    const bob = await addMember(admin, 'member');
    const board = await makeBoard(admin);
    const time = await column(admin, board.id, 'time_tracking', 'Time');
    const i = await item(admin, board, 'Work');
    const base = `/v1/items/${i}/columns/${time.id}`;

    const started = expectStatus(await admin.call('POST', `${base}/timer/start`), 201).body;
    expect(started.entry.running).toBe(true);
    expectStatus(await admin.call('POST', `${base}/timer/start`), 409);
    const stopped = expectStatus(await admin.call('POST', `${base}/timer/stop`), 201).body;
    expect(stopped.entry.running).toBe(false);
    expectStatus(await admin.call('POST', `${base}/timer/stop`), 409);

    const manual = expectStatus(
      await bob.call('POST', `${base}/time-entries`, { startedAt: '2026-01-01T09:00:00Z', durationSeconds: 5400, note: 'Pairing' }),
      201,
    ).body;
    expect(manual.entry).toMatchObject({ durationSeconds: 5400, source: 'manual' });
    expectStatus(await bob.call('POST', `${base}/time-entries`, { startedAt: '2026-01-01T09:00:00Z', endedAt: '2026-01-01T08:00:00Z' }), 400);
    expectStatus(await bob.call('POST', `${base}/time-entries`, { startedAt: '2099-01-01T09:00:00Z', durationSeconds: 60 }), 400);

    // Only the owner (or a board owner/admin) edits an entry.
    const member2 = await addMember(admin, 'member');
    expectStatus(await member2.call('PATCH', `/v1/time-entries/${manual.entry.id}`, { note: 'mine now' }), 403);
    expectStatus(await admin.call('PATCH', `/v1/time-entries/${manual.entry.id}`, { durationSeconds: 3600 }), 200);

    const row = await boardItem(admin, board.id, i);
    expect(row.values[time.id].totalSeconds).toBeGreaterThanOrEqual(3600);
    expect(row.values[time.id]).toMatchObject({ entryCount: 2, running: [] });
    const list = expectStatus(await admin.call('GET', `${base}/time-entries`), 200).body;
    expect(list.entries).toHaveLength(2);
    expectStatus(await admin.call('DELETE', `/v1/time-entries/${manual.entry.id}`), 200);
    await setCell(admin, i, time.id, { totalSeconds: 1 }, 400);
  });
});

describe('duplicate and move', () => {
  it('copies connect cells on duplicate and re-homes them on move', async () => {
    const admin = await signup();
    const source = await makeBoard(admin);
    const target = await makeBoard(admin);
    const other = await makeBoard(admin);
    const time = await column(admin, source.id, 'time_tracking', 'Time');
    await column(admin, target.id, 'time_tracking', 'Time');
    const connect = await column(admin, source.id, 'connect_boards', 'Refs', { boardIds: [other.id] });
    const targetConnect = await column(admin, target.id, 'connect_boards', 'Refs', { boardIds: [other.id] });
    const ref = await item(admin, other, 'Reference');
    const i = await item(admin, source, 'Item');
    const blocker = await item(admin, source, 'Blocker');
    await setCell(admin, i, connect.id, { itemIds: [ref] });
    expectStatus(await admin.call('POST', `/v1/items/${blocker}/links`, { type: 'blocks', itemId: i }), 201);
    expectStatus(
      await admin.call('POST', `/v1/items/${i}/columns/${time.id}/time-entries`, { startedAt: '2026-01-01T09:00:00Z', durationSeconds: 60 }),
      201,
    );

    const copy = expectStatus(await admin.call('POST', `/v1/items/${i}/duplicate`), 201).body;
    const copied = await boardItem(admin, source.id, copy.id);
    expect(copied.values[connect.id]).toMatchObject({ itemIds: [ref] });
    expect(copied.values[time.id] ?? null).toBeNull();
    const copyLinks = expectStatus(await admin.call('GET', `/v1/items/${copy.id}/links`), 200).body;
    expect(copyLinks.links).toHaveLength(0);

    expectStatus(await admin.call('POST', `/v1/items/${i}/move-to-board`, { boardId: target.id, groupId: target.groupId }), 201);
    const moved = await boardItem(admin, target.id, i);
    expect(moved.values[targetConnect.id]).toMatchObject({ itemIds: [ref] });
    const targetTime = (await boardItem(admin, target.id, i)).values;
    expect(Object.values(targetTime).some((v: any) => v && v.totalSeconds === 60)).toBe(true);
    // The typed link survives the move (now cross-board).
    const links = expectStatus(await admin.call('GET', `/v1/items/${i}/links`), 200).body;
    expect(links.links).toEqual([expect.objectContaining({ type: 'is_blocked_by' })]);
  });
});

describe('computed values in cross-board query and templates', () => {
  it('returns formula and progress values in POST /items/query, respecting column permissions', async () => {
    const admin = await signup();
    const bob = await addMember(admin, 'member');
    const board = await makeBoard(admin);
    const budget = await column(admin, board.id, 'number', 'Budget');
    const secret = await column(admin, board.id, 'number', 'Secret');
    const double = await column(admin, board.id, 'formula', 'Double', { formula: '{Budget} * 2' });
    const leak = await column(admin, board.id, 'formula', 'Leak', { formula: '{Secret} + 1' });
    const privateF = await column(admin, board.id, 'formula', 'Private', { formula: '{Budget} + 1' });
    const dev = await column(admin, board.id, 'status', 'Dev');
    const progress = await column(admin, board.id, 'progress', 'Progress', { columns: [{ columnId: dev.id, weight: 1 }] });
    const i = await item(admin, board, 'Costed row');
    await setCell(admin, i, budget.id, { number: 25 });
    await setCell(admin, i, secret.id, { number: 41 });
    await setCell(admin, i, dev.id, { labelId: 'done' });
    for (const c of [secret, privateF]) {
      expectStatus(await admin.call('PUT', `/v1/columns/${c.id}/permissions`, { permissions: { view: { userIds: [admin.userId] } } }), 200);
    }

    const find = async (who: Session) => {
      const page = expectStatus(await who.call('POST', '/v1/items/query', { boardIds: [board.id] }), 200).body;
      return page.items.find((x: any) => x.id === i);
    };
    const asAdmin = await find(admin);
    expect(asAdmin.computed[double.id]).toMatchObject({ type: 'number', value: 50 });
    expect(asAdmin.computed[leak.id]).toMatchObject({ type: 'number', value: 42 });
    expect(asAdmin.computed[privateF.id]).toMatchObject({ value: 26 });
    expect(asAdmin.computed[progress.id]).toEqual({ percent: 100 });
    // Stored cells are not part of `computed`.
    expect(asAdmin.computed[budget.id]).toBeUndefined();

    const asBob = await find(bob);
    expect(asBob.computed[double.id]).toMatchObject({ type: 'number', value: 50 });
    // A formula over a hidden column cannot read it; a hidden formula is absent.
    expect(asBob.computed[leak.id]).toMatchObject({ type: 'error', error: { code: '#REF!' } });
    expect(asBob.computed).not.toHaveProperty(privateF.id);
    expect(JSON.stringify(asBob.computed)).not.toMatch(/"value":(42|41|26)[,}]/);
    expect(asBob.computed[progress.id]).toEqual({ percent: 100 });
  });

  it('remaps formula, progress and dependency settings when a board is created from a saved template', async () => {
    const admin = await signup();
    const board = await makeBoard(admin);
    const srcBudget = await column(admin, board.id, 'number', 'Budget');
    await column(admin, board.id, 'formula', 'Double', { formula: '{Budget} * 2' });
    const dev = await column(admin, board.id, 'status', 'Dev');
    await column(admin, board.id, 'progress', 'Progress', { columns: [{ columnId: dev.id, weight: 2 }] });
    const timeline = await column(admin, board.id, 'timeline', 'Timeline');
    await column(admin, board.id, 'dependency', 'Depends on', { mode: 'flexible', dateColumnId: timeline.id });
    const src = await item(admin, board, 'Template row');
    await setCell(admin, src, srcBudget.id, { number: 21 });

    const template = expectStatus(
      await admin.call('POST', `/v1/boards/${board.id}/save-as-template`, { name: `Costing ${randomUUID().slice(0, 6)}`, includeItems: true }),
      201,
    ).body;
    const workspaces = expectStatus(await admin.call('GET', '/v1/workspaces'), 200).body;
    const created = expectStatus(
      await admin.call('POST', '/v1/boards', { workspaceId: workspaces[0].id, name: 'From template', template: template.key }),
      201,
    ).body;
    const fresh = expectStatus(await admin.call('GET', `/v1/boards/${created.id}`), 200).body;
    const byTitle = (title: string) => fresh.columns.find((c: any) => c.title === title);
    const ownIds = new Set(fresh.columns.map((c: any) => c.id));
    expect(byTitle('Double').settings.formula).toBe(`{${byTitle('Budget').id}} * 2`);
    expect(byTitle('Progress').settings.columns).toEqual([{ columnId: byTitle('Dev').id, weight: 2 }]);
    expect(byTitle('Depends on').settings.dateColumnId).toBe(byTitle('Timeline').id);
    for (const c of fresh.columns) expect(JSON.stringify(c.settings)).not.toContain(srcBudget.id);
    expect(ownIds.size).toBe(fresh.columns.length);

    // The copied item evaluates (no #REF!), and so does a new one.
    const copied = fresh.groups.flatMap((g: any) => g.items).find((x: any) => x.name === 'Template row');
    expect(copied.values[byTitle('Double').id]).toMatchObject({ type: 'number', value: 42 });
    const row = await item(admin, { id: created.id, groupId: fresh.groups[0].id }, 'New row');
    await setCell(admin, row, byTitle('Budget').id, { number: 5 });
    await setCell(admin, row, byTitle('Dev').id, { labelId: 'done' });
    const values = (await boardItem(admin, created.id, row)).values;
    expect(values[byTitle('Double').id]).toMatchObject({ type: 'number', value: 10 });
    expect(values[byTitle('Progress').id]).toEqual({ percent: 100 });
  });
});
