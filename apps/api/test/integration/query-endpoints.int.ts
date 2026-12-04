import { beforeAll, describe, expect, it } from 'vitest';
import { addMember, apiUrl, db, expectStatus, signup, type Session } from './client';
import { buildBoard, type Fixture } from './board-fixture';
import { Rng } from './random';

/** Creates a board with one group and the given item names; returns ids. */
async function smallBoard(owner: Session, name: string, itemNames: string[], type?: 'main' | 'private' | 'shareable') {
  const workspaces = expectStatus(await owner.call('GET', '/v1/workspaces'), 200);
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId: workspaces.body[0].id, name, type }),
    201,
  );
  let full = expectStatus(await owner.call('GET', `/v1/boards/${board.body.id}`), 200);
  for (const type of ['people', 'status', 'date', 'text']) {
    if (!full.body.columns.some((c: { type: string; scope: string }) => c.type === type && c.scope === 'items')) {
      expectStatus(await owner.call('POST', `/v1/boards/${board.body.id}/columns`, { type, title: type }), 201);
    }
  }
  full = expectStatus(await owner.call('GET', `/v1/boards/${board.body.id}`), 200);
  const groupId: string = full.body.groups[0].id;
  const itemIds: string[] = [];
  for (const itemName of itemNames) {
    const item = expectStatus(await owner.call('POST', `/v1/boards/${board.body.id}/items`, { groupId, name: itemName }), 201);
    itemIds.push(item.body.id);
  }
  return { boardId: board.body.id as string, groupId, itemIds, columns: full.body.columns as Array<{ id: string; type: string; scope: string; settings: { labels?: Array<{ id: string; isDone: boolean }> } }> };
}

async function setCell(session: Session, itemId: string, columnId: string, value: unknown) {
  expectStatus(await session.call('PUT', `/v1/items/${itemId}/columns/${columnId}`, { value }), 200);
}

describe('board structure and paging', () => {
  let alice: Session;
  let bob: Session;
  let fx: Fixture;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Alice Pager' });
    bob = await addMember(alice, 'member');
    fx = await buildBoard(alice, [bob], new Rng(42), { items: 60, emptiness: 0.3, name: 'Paging board' });
  });

  it('serves structure only, auto, and the original full payload', async () => {
    const full = expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}`), 200).body;
    expect(full.itemsIncluded).toBe(true);
    const fullCount = full.groups.reduce((n: number, g: { items: unknown[] }) => n + g.items.length, 0);
    expect(full.itemCount).toBe(fullCount);
    expect(Object.values(full.groupItemCounts as Record<string, number>).reduce((a, b) => a + b, 0)).toBe(fullCount);

    const bare = expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}?items=none`), 200).body;
    expect(bare.itemsIncluded).toBe(false);
    expect(bare.itemCount).toBe(fullCount);
    expect(bare.groups.every((g: { items: unknown[] }) => g.items.length === 0)).toBe(true);
    expect(bare.columns.length).toBe(full.columns.length);
    expect(bare.views.length).toBeGreaterThan(0);

    const autoSmall = expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}?items=auto&maxItems=10`), 200).body;
    expect(autoSmall.itemsIncluded).toBe(false);
    const autoBig = expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}?items=auto`), 200).body;
    expect(autoBig.itemsIncluded).toBe(true);

    expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}?items=some`), 400);
  });

  it('pages a saved view with the full item shape, cursors and totals', async () => {
    const status = fx.columns.find((c) => c.type === 'status')!;
    const number = fx.columns.find((c) => c.type === 'number')!;
    const view = expectStatus(
      await alice.call('POST', `/v1/boards/${fx.boardId}/views`, {
        type: 'table',
        name: 'Not done, by number',
        config: {
          filters: { conjunction: 'and', rules: [{ id: 'r1', field: status.id, operator: 'is_none_of', value: ['done'] }] },
          sort: [{ field: number.id, direction: 'desc' }],
        },
      }),
      201,
    ).body;

    const full = expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}`), 200).body;
    const byId = new Map<string, { values: Record<string, unknown>; subitems: unknown[] }>(
      full.groups.flatMap((g: { items: Array<{ id: string }> }) => g.items.map((i) => [i.id, i])),
    );

    const seen: string[] = [];
    let cursor: string | null = null;
    let totals: { total: number } | null = null;
    do {
      const qs: string = `viewId=${view.id}&limit=7${cursor ? `&cursor=${cursor}` : ''}`;
      const page = expectStatus(await alice.call('GET', `/v1/boards/${fx.boardId}/items?${qs}`), 200).body;
      expect(page.evaluation).toBe('sql');
      if (!cursor) totals = page.totals;
      else expect(page.totals).toBeNull();
      expect(page.items.length).toBeLessThanOrEqual(7);
      for (const item of page.items) {
        // Same shape as the full payload: values and subitems included.
        expect(item.values).toEqual(byId.get(item.id)!.values);
        expect(item.subitems.map((s: { id: string }) => s.id)).toEqual(
          (byId.get(item.id)!.subitems as Array<{ id: string }>).map((s) => s.id),
        );
        expect((item.values[status.id] as { labelId?: string } | undefined)?.labelId).not.toBe('done');
        seen.push(item.id);
      }
      cursor = page.nextCursor;
    } while (cursor);
    expect(new Set(seen).size).toBe(seen.length);
    expect(seen.length).toBe(totals!.total);
  });

  it('rejects a cursor replayed against another query, and garbage cursors', async () => {
    const first = expectStatus(await alice.call('POST', `/v1/boards/${fx.boardId}/items/query`, { limit: 2 }), 200).body;
    expect(first.nextCursor).toBeTruthy();
    const other = await alice.call('POST', `/v1/boards/${fx.boardId}/items/query`, {
      limit: 2,
      cursor: first.nextCursor,
      sort: [{ field: 'name', direction: 'asc' }],
    });
    expect(other.status).toBe(400);
    expect((await alice.call('POST', `/v1/boards/${fx.boardId}/items/query`, { cursor: 'not-a-cursor' })).status).toBe(400);
    expect((await alice.call('POST', `/v1/boards/${fx.boardId}/items/query`, { limit: 501 })).status).toBe(400);
    expect(
      (
        await alice.call('POST', `/v1/boards/${fx.boardId}/items/query`, {
          filters: { conjunction: 'and', rules: [{ id: 'x', field: 'nope', operator: 'is_empty' }] },
        })
      ).status,
    ).toBe(400);
  });

  it('pages one group only and reports that group in totals', async () => {
    const groupId = fx.groupIds[1];
    const page = expectStatus(await alice.call('POST', `/v1/boards/${fx.boardId}/items/query`, { groupId, limit: 500 }), 200).body;
    expect(page.items.every((i: { groupId: string }) => i.groupId === groupId)).toBe(true);
    expect(page.totals.groups[groupId]).toBe(page.items.length);
    expect(page.totals.total).toBe(page.items.length);
  });
});

describe('cross-board query, My Work and access rules', () => {
  let alice: Session;
  let bob: Session;
  let carol: Session;
  let open: Awaited<ReturnType<typeof smallBoard>>;
  let secret: Awaited<ReturnType<typeof smallBoard>>;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Alice Cross' });
    bob = await addMember(alice, 'member');
    carol = await addMember(alice, 'member');
    open = await smallBoard(alice, 'Open roadmap', ['Plan falcon launch', 'Draft budget', 'Hire designer']);
    secret = await smallBoard(alice, 'Secret falcon board', ['Secret falcon merger', 'Quiet hire'], 'private');
    // Bob is on the private board; Carol is not.
    expectStatus(await alice.call('POST', `/v1/boards/${secret.boardId}/members`, { userId: bob.userId }), 201);

    for (const board of [open, secret]) {
      const people = board.columns.find((c) => c.type === 'people' && c.scope === 'items');
      const status = board.columns.find((c) => c.type === 'status' && c.scope === 'items');
      const date = board.columns.find((c) => c.type === 'date' && c.scope === 'items');
      expect(people && status && date, 'template has people/status/date columns').toBeTruthy();
      for (const [i, itemId] of board.itemIds.entries()) {
        await setCell(alice, itemId, people!.id, { userIds: [bob.userId, carol.userId] });
        const done = status!.settings.labels!.find((l) => l.isDone)!;
        const notDone = status!.settings.labels!.find((l) => !l.isDone)!;
        await setCell(alice, itemId, status!.id, { labelId: i === 0 ? done.id : notDone.id });
        await setCell(alice, itemId, date!.id, { date: `2026-12-${String(10 + i).padStart(2, '0')}` });
      }
    }
  });

  const ids = (body: { items: Array<{ id: string }> }) => body.items.map((i) => i.id);

  it('finds assigned items across boards, filtered by done and date, and pages them', async () => {
    const all = expectStatus(await bob.call('POST', '/v1/items/query', { assigneeIds: ['me'], withTotal: true }), 200).body;
    expect(new Set(ids(all))).toEqual(new Set([...open.itemIds, ...secret.itemIds]));
    expect(all.total).toBe(5);
    // Default sort: primary date ascending.
    const dates = all.items.map((i: { date: string }) => i.date);
    expect(dates).toEqual([...dates].sort());

    const notDone = expectStatus(await bob.call('POST', '/v1/items/query', { assigneeIds: ['me'], done: false }), 200).body;
    expect(ids(notDone).sort()).toEqual([...open.itemIds.slice(1), ...secret.itemIds.slice(1)].sort());
    expect(notDone.items.every((i: { status: { isDone: boolean } }) => i.status && !i.status.isDone)).toBe(true);

    const inRange = expectStatus(
      await bob.call('POST', '/v1/items/query', { assigneeIds: ['me'], dateFrom: '2026-12-11', dateTo: '2026-12-11' }),
      200,
    ).body;
    expect(ids(inRange).sort()).toEqual([open.itemIds[1], secret.itemIds[1]].sort());

    const named = expectStatus(await bob.call('POST', '/v1/items/query', { q: 'FALCON', boardIds: [open.boardId] }), 200).body;
    expect(ids(named)).toEqual([open.itemIds[0]]);

    const paged: string[] = [];
    let cursor: string | undefined;
    do {
      const page = expectStatus(
        await bob.call('POST', '/v1/items/query', { assigneeIds: ['me'], sort: 'name', limit: 2, cursor }),
        200,
      ).body;
      paged.push(...ids(page));
      cursor = page.nextCursor ?? undefined;
    } while (cursor);
    expect(paged).toEqual(ids(expectStatus(await bob.call('POST', '/v1/items/query', { assigneeIds: ['me'], sort: 'name' }), 200).body));
    expect(paged.length).toBe(5);
  });

  it('never shows a private board\'s items to a non-member: query, paging, My Work, search', async () => {
    const carolItems = expectStatus(await carol.call('POST', '/v1/items/query', { assigneeIds: ['me'] }), 200).body;
    expect(ids(carolItems).sort()).toEqual([...open.itemIds].sort());
    const carolAll = expectStatus(await carol.call('POST', '/v1/items/query', { q: 'secret' }), 200).body;
    expect(carolAll.items).toEqual([]);
    const explicit = expectStatus(await carol.call('POST', '/v1/items/query', { boardIds: [secret.boardId] }), 200).body;
    expect(explicit.items).toEqual([]);

    expect((await carol.call('GET', `/v1/boards/${secret.boardId}/items`)).status).toBe(404);

    const myWork = expectStatus(await carol.call('GET', '/v1/my-work?includeDone=true'), 200).body;
    const myWorkIds = [...myWork.overdue, ...myWork.today, ...myWork.thisWeek, ...myWork.later, ...myWork.noDate, ...myWork.done].map(
      (i: { id: string }) => i.id,
    );
    expect(myWorkIds.sort()).toEqual([...open.itemIds].sort());

    const search = expectStatus(await carol.call('GET', '/v1/search/full?q=falcon'), 200).body;
    expect(search.items.map((i: { id: string }) => i.id)).toEqual([open.itemIds[0]]);
    expect(search.boards.map((b: { id: string }) => b.id)).not.toContain(secret.boardId);
    const legacy = expectStatus(await carol.call('GET', '/v1/search?q=secret'), 200).body;
    expect(legacy).toEqual({ boards: [], items: [] });

    // Bob is a member of the private board and sees it everywhere.
    const bobSearch = expectStatus(await bob.call('GET', '/v1/search/full?q=falcon'), 200).body;
    expect(bobSearch.items.map((i: { id: string }) => i.id).sort()).toEqual([open.itemIds[0], secret.itemIds[0]].sort());
    expect(bobSearch.boards.map((b: { id: string }) => b.id)).toContain(secret.boardId);
  });

  it('keeps My Work buckets and done counts', async () => {
    const myWork = expectStatus(await bob.call('GET', '/v1/my-work'), 200).body;
    expect(myWork.doneCount).toBe(2);
    expect(myWork.done).toEqual([]);
    const listed = [...myWork.overdue, ...myWork.today, ...myWork.thisWeek, ...myWork.later, ...myWork.noDate];
    expect(listed.length).toBe(3);
    expect(listed[0]).toMatchObject({ boardName: expect.any(String), groupTitle: expect.any(String), isSubitem: false });
  });
});

describe('full-text search', () => {
  let alice: Session;
  let board: Awaited<ReturnType<typeof smallBoard>>;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Zoë Searcher' });
    board = await smallBoard(alice, 'Café operations', ['Launch the espresso menu', 'Order beans', 'Repaint façade']);
    const text = board.columns.find((c) => c.type === 'text' && c.scope === 'items')!;
    await setCell(alice, board.itemIds[1], text.id, { text: 'Ask the roaster about Ethiopian Yirgacheffe' });
    expectStatus(
      await alice.call('POST', `/v1/items/${board.itemIds[2]}/updates`, { body: 'Contractor confirmed the scaffolding for Tuesday' }),
      201,
    );
    const form = new FormData();
    form.append('file', new Blob(['hello'], { type: 'text/plain' }), 'Quarterly-Espresso-report.txt');
    form.append('itemId', board.itemIds[0]);
    const upload = await fetch(`${apiUrl()}/v1/files`, { method: 'POST', body: form, headers: { authorization: `Bearer ${alice.accessToken}` } });
    expect(upload.status).toBe(201);
  });

  const search = async (q: string, extra = '') =>
    expectStatus(await alice.call('GET', `/v1/search/full?q=${encodeURIComponent(q)}${extra}`), 200).body;

  it('matches prefixes, folds accents and highlights', async () => {
    const res = await search('espr');
    const item = res.items.find((i: { id: string }) => i.id === board.itemIds[0]);
    expect(item).toBeTruthy();
    const [start, end] = item.highlight.ranges[0];
    expect(item.highlight.text.slice(start, end)).toBe('espresso');

    const cafe = await search('cafe');
    expect(cafe.boards.map((b: { id: string }) => b.id)).toContain(board.boardId);
    const hl = cafe.boards.find((b: { id: string }) => b.id === board.boardId).highlight;
    expect(hl.text.slice(hl.ranges[0][0], hl.ranges[0][1])).toBe('Café');

    expect((await search('facade')).items.map((i: { id: string }) => i.id)).toContain(board.itemIds[2]);
  });

  it('finds typos by trigram, cell text, update bodies, files and people', async () => {
    expect((await search('espreso')).items.map((i: { id: string }) => i.id)).toContain(board.itemIds[0]);

    const cell = await search('yirgacheffe');
    const hit = cell.items.find((i: { id: string }) => i.id === board.itemIds[1]);
    expect(hit.cell.columnTitle).toBeTruthy();
    expect(hit.cell.snippet.ranges.length).toBeGreaterThan(0);

    const update = await search('scaffolding');
    expect(update.updates[0].itemId).toBe(board.itemIds[2]);
    const s = update.updates[0].snippet;
    expect(s.text.slice(s.ranges[0][0], s.ranges[0][1])).toBe('scaffolding');

    const file = await search('quarterly espresso', '&types=files');
    expect(file.files.map((f: { fileName: string }) => f.fileName)).toContain('Quarterly-Espresso-report.txt');
    expect(file.items).toEqual([]);

    const people = await search('zoe', '&types=people');
    expect(people.people.map((p: { userId: string }) => p.userId)).toContain(alice.userId);
  });

  it('hides archived items unless asked, and filters by board', async () => {
    expectStatus(await alice.call('POST', `/v1/items/${board.itemIds[1]}/archive`), 201);
    expect((await search('beans')).items).toEqual([]);
    expect((await search('beans', '&includeArchived=true')).items.map((i: { id: string; archived: boolean }) => [i.id, i.archived])).toEqual([
      [board.itemIds[1], true],
    ]);
    const other = '00000000-0000-4000-8000-000000000000';
    expect((await search('espresso', `&boardIds=${other}`)).items).toEqual([]);
    expect((await search('espresso', `&boardTypes=private`)).items).toEqual([]);
  });

  it('keeps GET /search backward compatible', async () => {
    const legacy = expectStatus(await alice.call('GET', '/v1/search?q=espresso'), 200).body;
    expect(Object.keys(legacy).sort()).toEqual(['boards', 'items']);
    expect(legacy.items[0]).toMatchObject({ id: board.itemIds[0], boardId: board.boardId });
  });
});

describe('parameter limits', () => {
  it('loads, duplicates and pages a board with more than 65,535 items', { timeout: 900_000 }, async () => {
    const owner = await signup({ fullName: 'Big Board' });
    const big = await smallBoard(owner, 'Huge board', []);
    const text = big.columns.find((c) => c.type === 'text' && c.scope === 'items')!;
    const n = 66_000;
    await db().query(
      `insert into items (board_id, group_id, name, position, serial)
       select $1, $2, 'bulk ' || g, g, g from generate_series(1, $3) g`,
      [big.boardId, big.groupId, n],
    );
    await db().query(
      `insert into column_values (item_id, column_id, value)
       select id, $2, jsonb_build_object('text', name) from items where board_id = $1 and serial % 1000 = 0`,
      [big.boardId, text.id],
    );
    const full = expectStatus(await owner.call('GET', `/v1/boards/${big.boardId}`), 200).body;
    expect(full.itemCount).toBe(n);
    expect(full.groups[0].items.length).toBe(n);

    const page = expectStatus(
      await owner.call('POST', `/v1/boards/${big.boardId}/items/query`, {
        filters: { conjunction: 'and', rules: [{ id: 'r', field: text.id, operator: 'is_not_empty' }] },
        limit: 500,
      }),
      200,
    ).body;
    expect(page.totals.total).toBe(66);

    // Too big to copy inside the request: 202 and a background job.
    const started = Date.now();
    const queued = expectStatus(await owner.call('POST', `/v1/boards/${big.boardId}/duplicate`, { mode: 'items' }), 202).body;
    expect(queued).toMatchObject({ jobId: expect.any(String), boardId: expect.any(String), status: 'queued', totalItems: n });
    let status = queued;
    while (status.status === 'queued' || status.status === 'running') {
      if (status.status === 'running') {
        // The copy is one transaction: the board does not exist until it completes.
        expect((await owner.call('GET', `/v1/boards/${queued.boardId}?items=none`)).status).toBe(404);
      }
      await new Promise((resolve) => setTimeout(resolve, 250));
      status = expectStatus(await owner.call('GET', `/v1/boards/duplications/${queued.jobId}`), 200).body;
    }
    // Was ~61 s (row-by-row inserts, per-row trigger lookups) before the set-based copy.
    console.log(`Duplicate of ${n} items completed in ${Date.now() - started} ms (job)`);
    expect(status).toMatchObject({ status: 'completed', copiedItems: n, boardId: queued.boardId });
    const copied = expectStatus(await owner.call('GET', `/v1/boards/${queued.boardId}?items=none`), 200).body;
    expect(copied.itemCount).toBe(n);
    const copiedCells = expectStatus(
      await owner.call('POST', `/v1/boards/${queued.boardId}/items/query`, {
        filters: { conjunction: 'and', rules: [{ id: 'r', field: copied.columns.find((c: { type: string; scope: string }) => c.type === 'text' && c.scope === 'items').id, operator: 'is_not_empty' }] },
        limit: 500,
      }),
      200,
    ).body;
    expect(copiedCells.totals.total).toBe(66);
    const feed = expectStatus(await owner.call('GET', '/v1/notifications'), 200).body;
    expect(feed.notifications.find((x: { type: string }) => x.type === 'board_duplicated')).toMatchObject({
      payload: { kind: 'completed', boardId: queued.boardId },
    });
    // Someone else cannot follow the job.
    const stranger = await signup({ fullName: 'Not The Copier' });
    expect((await stranger.call('GET', `/v1/boards/duplications/${queued.jobId}`)).status).toBe(404);
  });
});

describe('board duplication (in the request)', () => {
  it('copies a small board set-based: cells, subitems and updates, with a fresh owner', async () => {
    const owner = await signup({ fullName: 'Dup Owner' });
    const b = await smallBoard(owner, 'Small dup', ['one', 'two', 'three']);
    const text = b.columns.find((c) => c.type === 'text' && c.scope === 'items')!;
    await setCell(owner, b.itemIds[0], text.id, { text: 'hello copy' });
    expectStatus(await owner.call('POST', `/v1/items/${b.itemIds[1]}/subitems`, { name: 'child' }), 201);
    expectStatus(await owner.call('POST', `/v1/items/${b.itemIds[2]}/updates`, { body: 'An update to copy' }), 201);

    const copy = expectStatus(await owner.call('POST', `/v1/boards/${b.boardId}/duplicate`, { mode: 'items_and_updates', name: 'Copied' }), 201).body;
    expect(copy).toMatchObject({ id: expect.any(String), name: 'Copied' });
    expect(copy.jobId).toBeUndefined();

    const full = expectStatus(await owner.call('GET', `/v1/boards/${copy.id}`), 200).body;
    type Item = { id: string; name: string; values: Record<string, unknown>; subitems: Item[] };
    const all: Item[] = full.groups.flatMap((g: { items: Item[] }) => g.items);
    expect(all.map((i) => i.name).sort()).toEqual(['one', 'three', 'two']);
    expect(all.every((i) => !b.itemIds.includes(i.id))).toBe(true);
    const copiedText = full.columns.find((c: { type: string; scope: string }) => c.type === 'text' && c.scope === 'items');
    expect(copiedText.id).not.toBe(text.id);
    expect(all.find((i) => i.name === 'one')!.values[copiedText.id]).toEqual({ text: 'hello copy' });
    expect(all.find((i) => i.name === 'two')!.subitems.map((s) => s.name)).toEqual(['child']);
    const three = expectStatus(await owner.call('GET', `/v1/items/${all.find((i) => i.name === 'three')!.id}`), 200).body;
    expect(three.updates.map((u: { body: string }) => u.body)).toEqual(['An update to copy']);

    // The source is untouched, and the copy rows belong to the owner's account (RLS triggers trusted the bulk insert).
    const rows = await db().query(`select count(*)::int as n from items where board_id = $1 and account_id = (select account_id from boards where id = $2)`, [copy.id, b.boardId]);
    expect(rows.rows[0].n).toBe(4);
  });
});
