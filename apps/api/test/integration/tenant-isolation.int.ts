import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { addMember, apiUrl, db, expectStatus, request, signup, type Session } from './client';
import { PNG_1PX, uploadMultipart } from './files-helpers';
import { connectLive } from './ws';

/**
 * Tenant-isolation sweep (see docs/security/tenant-isolation.md).
 *
 * Two independent accounts. Account B gets a bit of everything (workspace,
 * folder, boards, items, subitems, updates, files, views, teams, members,
 * notifications), every name carrying a marker string. Then every GET route
 * of the API — enumerated from the live OpenAPI document, so routes added
 * later are swept automatically — is called with account A's token and each
 * of B's ids in every path/query parameter. Each answer must be a refusal
 * (400/401/403/404) or a success that contains neither the marker nor any of
 * B's ids.
 */

/** Routes deliberately reachable without tenant checks, with the reason. */
const EXCLUDED: Record<string, string> = {
  // Unguessable-id URLs so image widgets can load without a bearer token
  // (documented in files.service.ts); access control is the 122-bit id.
  'GET /v1/files/{id}/content': 'capability URL by design',
  'GET /v1/files/{id}/versions/{versionId}/content': 'capability URL by design (version id + file id)',
  // Public invite landing page keyed by a secret token, not a tenant id.
  'GET /invite/{token}': 'public page keyed by a secret token',
};

let a: Session;
let b: Session;
const marker = `ZZTENANT${randomUUID().replace(/-/g, '').slice(0, 12)}`;
const bIds = new Map<string, string>(); // label -> id

beforeAll(async () => {
  a = await signup({ fullName: 'Alpha Admin' });
  b = await signup({ fullName: `Bravo ${marker}` });
  const bMember = await addMember(b, 'member');
  bIds.set('bUser', b.userId);
  bIds.set('bMember', bMember.userId);
  bIds.set('bAccount', b.accountId);

  const ws = expectStatus(await b.call('POST', '/v1/workspaces', { name: `WS ${marker}`, kind: 'closed' }), 201).body;
  bIds.set('workspace', ws.id);
  const folder = expectStatus(await b.call('POST', `/v1/workspaces/${ws.id}/folders`, { name: `Folder ${marker}` }), 201).body;
  bIds.set('folder', folder.id);
  const board = expectStatus(
    await b.call('POST', '/v1/boards', { workspaceId: ws.id, folderId: folder.id, name: `Board ${marker}`, template: 'blank' }),
    201,
  ).body;
  bIds.set('board', board.id);
  const privateBoard = expectStatus(
    await b.call('POST', '/v1/boards', { workspaceId: ws.id, name: `Private ${marker}`, type: 'private' }),
    201,
  ).body;
  bIds.set('privateBoard', privateBoard.id);

  const people = expectStatus(await b.call('POST', `/v1/boards/${board.id}/columns`, { type: 'people', title: `People ${marker}` }), 201).body;
  const text = expectStatus(await b.call('POST', `/v1/boards/${board.id}/columns`, { type: 'text', title: 'Notes' }), 201).body;
  bIds.set('column', people.id);
  const full = expectStatus(await b.call('GET', `/v1/boards/${board.id}`), 200).body;
  bIds.set('group', full.groups[0].id);
  const item = expectStatus(await b.call('POST', `/v1/boards/${board.id}/items`, { groupId: full.groups[0].id, name: `Item ${marker}` }), 201).body;
  bIds.set('item', item.id);
  const sub = expectStatus(await b.call('POST', `/v1/items/${item.id}/subitems`, { name: `Sub ${marker}` }), 201).body;
  bIds.set('subitem', sub.id);
  expectStatus(await b.call('PUT', `/v1/items/${item.id}/columns/${text.id}`, { value: { text: `Cell ${marker}` } }), 200);
  const team = expectStatus(await b.call('POST', '/v1/teams', { name: `Team ${marker}`, memberIds: [bMember.userId] }), 201).body;
  bIds.set('team', team.id);
  expectStatus(await b.call('PUT', `/v1/items/${item.id}/columns/${people.id}`, { value: { userIds: [b.userId], teamIds: [team.id] } }), 200);
  expectStatus(await b.call('POST', `/v1/boards/${privateBoard.id}/teams`, { teamId: team.id }), 201);
  const update = expectStatus(
    await b.call('POST', `/v1/items/${item.id}/updates`, { body: `Update ${marker} @[M](user:${bMember.userId})` }),
    201,
  ).body;
  bIds.set('update', update.id);
  const boardUpdate = expectStatus(await b.call('POST', `/v1/boards/${board.id}/updates`, { body: `Board talk ${marker}` }), 201).body;
  bIds.set('boardUpdate', boardUpdate.id);
  const view = expectStatus(await b.call('POST', `/v1/boards/${board.id}/views`, { type: 'kanban', name: `View ${marker}` }), 201).body;
  bIds.set('view', view.id);
  const file = expectStatus(
    await uploadMultipart(apiUrl(), b.accessToken, '/v1/files', { name: `${marker}.png`, type: 'image/png', bytes: PNG_1PX }, { itemId: item.id }),
    201,
  ).body;
  bIds.set('file', file.id);
  const document = expectStatus(await b.call('POST', '/v1/documents', { title: `Doc ${marker}`, access: 'edit' }), 201).body;
  bIds.set('document', document.id);
  const invite = expectStatus(await b.call('POST', '/v1/invitations', { email: `${marker.toLowerCase()}@example.test` }), 201).body;
  if (invite?.id) bIds.set('invitation', invite.id);
  const activity = expectStatus(await b.call('GET', `/v1/boards/${board.id}/activity`), 200).body;
  bIds.set('activity', activity.entries[0].id);
  const notifications = await db().query('select id from notifications where user_id = $1 limit 1', [bMember.userId]);
  if (notifications.rows[0]) bIds.set('notification', notifications.rows[0].id);
  // An archived and a trashed item, so archive/trash listings have B rows.
  const archived = expectStatus(await b.call('POST', `/v1/boards/${board.id}/items`, { groupId: full.groups[0].id, name: `Archived ${marker}` }), 201).body;
  expectStatus(await b.call('POST', `/v1/items/${archived.id}/archive`), 201);
  bIds.set('archivedItem', archived.id);
}, 120_000);

afterAll(async () => {
  await db().end();
});

interface Operation {
  method: string;
  path: string;
  pathParams: string[];
  queryParams: string[];
}

async function getOperations(): Promise<Operation[]> {
  const res = await request('GET', '/docs-json');
  expect(res.status).toBe(200);
  const doc = res.body as { paths: Record<string, Record<string, { parameters?: Array<{ name: string; in: string }> }>> };
  const ops: Operation[] = [];
  for (const [path, methods] of Object.entries(doc.paths)) {
    for (const [method, op] of Object.entries(methods)) {
      if (method.toLowerCase() !== 'get') continue;
      const params = op.parameters ?? [];
      ops.push({
        method: 'GET',
        path,
        pathParams: params.filter((p) => p.in === 'path').map((p) => p.name),
        queryParams: params.filter((p) => p.in === 'query').map((p) => p.name),
      });
    }
  }
  return ops;
}

function fill(path: string, values: Record<string, string>): string {
  return path.replace(/\{([^}]+)\}/g, (_, name: string) => encodeURIComponent(values[name] ?? ''));
}

function leaks(body: unknown): string | null {
  // Search echoes the query string it was given; that is A's own input.
  if (body && typeof body === 'object' && (body as { query?: unknown }).query === marker) {
    body = { ...(body as Record<string, unknown>), query: null };
  }
  const text = typeof body === 'string' ? body : JSON.stringify(body ?? '');
  if (text.includes(marker)) return 'marker';
  for (const [label, id] of bIds) if (text.includes(id)) return label;
  return null;
}

describe('tenant isolation', () => {
  it('every GET route refuses or hides account B data from account A', async () => {
    const ops = await getOperations();
    // Sanity: the sweep really enumerated the API.
    expect(ops.length).toBeGreaterThan(25);
    expect(ops.map((o) => o.path)).toEqual(expect.arrayContaining(['/v1/boards/{id}', '/v1/items/{id}', '/v1/teams/{id}']));

    const candidates = [...bIds.values()];
    const failures: string[] = [];
    let calls = 0;

    for (const op of ops) {
      const key = `${op.method} ${op.path}`;
      if (EXCLUDED[key]) continue;
      if (/^\/(docs|healthz|readyz|metrics)/.test(op.path)) continue;

      // Every combination of B ids for the path params (≤2 params in practice).
      const combos: Array<Record<string, string>> = [{}];
      for (const param of op.pathParams) {
        const next: Array<Record<string, string>> = [];
        for (const combo of combos) for (const id of candidates) next.push({ ...combo, [param]: id });
        combos.splice(0, combos.length, ...next);
      }
      // Query params: B ids for id-like ones, the marker for free text.
      const queryVariants: Array<Record<string, string>> = [{}];
      for (const q of op.queryParams) {
        if (/id$/i.test(q)) for (const id of candidates) queryVariants.push({ [q]: id });
        else queryVariants.push({ [q]: q === 'q' ? marker : 'true' });
      }

      for (const combo of combos) {
        for (const query of op.pathParams.length ? [{}] : queryVariants) {
          const qs = new URLSearchParams(query).toString();
          const url = fill(op.path, combo) + (qs ? `?${qs}` : '');
          const res = await a.call('GET', url);
          calls += 1;
          if ([400, 401, 403, 404].includes(res.status)) continue;
          if (res.status >= 500) {
            failures.push(`${url} -> ${res.status}`);
            continue;
          }
          const leaked = leaks(res.body);
          if (leaked) failures.push(`${url} -> ${res.status} leaks ${leaked}`);
        }
      }
    }
    expect(calls).toBeGreaterThan(100);
    expect(failures).toEqual([]);
  }, 300_000);

  it('A cannot pass B ids into A-owned routes (query parameters)', async () => {
    const workspaces = expectStatus(await a.call('GET', '/v1/workspaces'), 200).body;
    const board = expectStatus(await a.call('POST', '/v1/boards', { workspaceId: workspaces[0].id, name: 'A board' }), 201).body;
    const full = expectStatus(await a.call('GET', `/v1/boards/${board.id}`), 200).body;
    const item = expectStatus(await a.call('POST', `/v1/boards/${board.id}/items`, { groupId: full.groups[0].id, name: 'A item' }), 201).body;
    expect((await a.call('GET', `/v1/items/${item.id}/move-preview?boardId=${bIds.get('board')}`)).status).toBe(404);
    expect((await a.call('GET', `/v1/boards/${board.id}/export.csv?viewId=${bIds.get('view')}`)).status).toBe(404);
    expect((await a.call('GET', `/v1/boards/${board.id}/activity?itemId=${bIds.get('item')}`)).body.entries).toEqual([]);
    const cross = await a.call('POST', '/v1/items/query', { boardIds: [bIds.get('board')], assigneeIds: [b.userId], q: 'Item' });
    expect(cross.status).toBeLessThan(500);
    expect(leaks(cross.body)).toBeNull();
    expect((await a.call('POST', `/v1/items/${item.id}/move-to-board`, { boardId: bIds.get('board'), groupId: bIds.get('group') })).status).toBe(404);
  });

  it('A cannot write into B through any id', async () => {
    const writes: Array<[string, string, unknown?]> = [
      ['PATCH', `/v1/boards/${bIds.get('board')}`, { name: 'pwned' }],
      ['POST', `/v1/boards/${bIds.get('board')}/items`, { groupId: bIds.get('group'), name: 'pwned' }],
      ['PUT', `/v1/items/${bIds.get('item')}/columns/${bIds.get('column')}`, { value: { userIds: [a.userId] } }],
      ['PATCH', `/v1/items/${bIds.get('item')}`, { name: 'pwned' }],
      ['DELETE', `/v1/items/${bIds.get('item')}`],
      ['POST', `/v1/items/${bIds.get('item')}/updates`, { body: 'pwned' }],
      ['PATCH', `/v1/updates/${bIds.get('update')}`, { body: 'pwned' }],
      ['DELETE', `/v1/updates/${bIds.get('update')}`],
      ['POST', `/v1/boards/${bIds.get('board')}/members`, { userId: a.userId, role: 'owner' }],
      ['POST', `/v1/boards/${bIds.get('board')}/teams`, { teamId: bIds.get('team') }],
      ['PUT', `/v1/columns/${bIds.get('column')}/permissions`, { permissions: null }],
      ['DELETE', `/v1/columns/${bIds.get('column')}`],
      ['DELETE', `/v1/groups/${bIds.get('group')}`],
      ['PATCH', `/v1/views/${bIds.get('view')}`, { name: 'pwned' }],
      ['PATCH', `/v1/teams/${bIds.get('team')}`, { name: 'pwned' }],
      ['POST', `/v1/teams/${bIds.get('team')}/members`, { userIds: [a.userId] }],
      ['DELETE', `/v1/teams/${bIds.get('team')}`],
      ['PATCH', `/v1/workspaces/${bIds.get('workspace')}`, { name: 'pwned' }],
      ['POST', `/v1/workspaces/${bIds.get('workspace')}/members`, { userIds: [a.userId] }],
      ['DELETE', `/v1/workspaces/${bIds.get('workspace')}`],
      ['PATCH', `/v1/folders/${bIds.get('folder')}`, { name: 'pwned' }],
      ['POST', `/v1/boards/${bIds.get('board')}/move`, { folderId: null }],
      ['POST', '/v1/boards', { workspaceId: bIds.get('workspace'), name: 'pwned' }],
      ['POST', `/v1/activity/${bIds.get('activity')}/undo`],
      ['DELETE', `/v1/files/${bIds.get('file')}`],
      ['PATCH', `/v1/members/${bIds.get('bMember')}`, { role: 'viewer' }],
    ];
    const allowed = [400, 403, 404];
    for (const [method, path, body] of writes) {
      const res = await a.call(method, path, body);
      expect(allowed, `${method} ${path} -> ${res.status} ${JSON.stringify(res.body)}`).toContain(res.status);
    }
    const { rows } = await db().query(
      `select (select name from boards where id = $1) as board, (select name from teams where id = $2) as team,
              (select name from workspaces where id = $3) as ws, (select count(*)::int from items where board_id = $1 and name = 'pwned') as items`,
      [bIds.get('board'), bIds.get('team'), bIds.get('workspace')],
    );
    expect(rows[0]).toMatchObject({ board: `Board ${marker}`, team: `Team ${marker}`, ws: `WS ${marker}`, items: 0 });
  });

  it('A cannot subscribe to B boards over realtime', async () => {
    const live = await connectLive(a.accessToken);
    live.send({ action: 'subscribe', boardId: bIds.get('board') });
    const answer = await live.waitFor((f) => f.boardId === bIds.get('board'));
    expect(answer.type).toBe('subscribe.error');
    await live.close();
  });
});
