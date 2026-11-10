import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, signup, type ApiResponse, type Session } from './client';
import { connectLive } from './ws';

/**
 * Teams, team board membership, team assignment, board permission modes,
 * column permissions and closed workspaces — over HTTP (and one WebSocket),
 * against the real API.
 */

let admin: Session;
let alice: Session; // member, in the Design team
let bob: Session; // member, not in the team
let designTeamId: string;

const tag = () => randomUUID().slice(0, 6);

function expectCode(res: ApiResponse, status: number, code: string): void {
  if (res.status !== status || res.body?.code !== code) {
    throw new Error(`Expected ${status} ${code}, got ${res.status}: ${JSON.stringify(res.body)}`);
  }
}

async function defaultWorkspaceId(session: Session): Promise<string> {
  return expectStatus(await session.call('GET', '/v1/workspaces'), 200).body[0].id;
}

async function makeBoard(owner: Session, options: { type?: string; workspaceId?: string } = {}) {
  const workspaceId = options.workspaceId ?? (await defaultWorkspaceId(owner));
  const board = expectStatus(
    await owner.call('POST', '/v1/boards', { workspaceId, name: `Perm ${tag()}`, template: 'blank', type: options.type ?? 'main' }),
    201,
  ).body;
  const people = expectStatus(await owner.call('POST', `/v1/boards/${board.id}/columns`, { type: 'people', title: 'Owner' }), 201).body;
  const notes = expectStatus(await owner.call('POST', `/v1/boards/${board.id}/columns`, { type: 'text', title: 'Notes' }), 201).body;
  const full = expectStatus(await owner.call('GET', `/v1/boards/${board.id}`), 200).body;
  return { boardId: board.id as string, groupId: full.groups[0].id as string, people, notes, full };
}

async function makeItem(session: Session, boardId: string, groupId: string, name = `Item ${tag()}`) {
  return expectStatus(await session.call('POST', `/v1/boards/${boardId}/items`, { groupId, name }), 201).body;
}

beforeAll(async () => {
  admin = await signup({ fullName: 'Ada Admin' });
  alice = await addMember(admin, 'member');
  bob = await addMember(admin, 'member');
  const team = expectStatus(
    await admin.call('POST', '/v1/teams', { name: `Design ${tag()}`, color: 'purple', memberIds: [alice.userId] }),
    201,
  ).body;
  designTeamId = team.id;
});

afterAll(async () => {
  await db().end();
});

describe('teams', () => {
  it('lets admins create teams and team owners manage membership', async () => {
    expectCode(await bob.call('POST', '/v1/teams', { name: 'Rogue' }), 403, 'admin_required');
    const team = expectStatus(await admin.call('POST', '/v1/teams', { name: `Ops ${tag()}` }), 201).body;
    expect(team).toMatchObject({ color: 'blue', memberCount: 0, members: [] });
    expect(
      (await admin.call('POST', '/v1/teams', { name: team.name.toUpperCase() })).status,
    ).toBe(409);

    // Promote alice to owner; she then manages the team herself.
    expectStatus(await admin.call('POST', `/v1/teams/${team.id}/members`, { userIds: [alice.userId], role: 'owner' }), 201);
    const withBob = expectStatus(await alice.call('POST', `/v1/teams/${team.id}/members`, { userIds: [bob.userId] }), 201).body;
    expect(withBob.members.map((m: any) => [m.userId, m.role])).toEqual(
      expect.arrayContaining([
        [alice.userId, 'owner'],
        [bob.userId, 'member'],
      ]),
    );
    expectCode(await bob.call('POST', `/v1/teams/${team.id}/members`, { userIds: [admin.userId] }), 403, 'team_manager_required');
    expectCode(await bob.call('PATCH', `/v1/teams/${team.id}`, { name: 'Mine now' }), 403, 'team_manager_required');
    expectStatus(await alice.call('PATCH', `/v1/teams/${team.id}`, { color: 'teal', avatarUrl: 'https://cdn.example.test/ops.png' }), 200);
    expect((await alice.call('PATCH', `/v1/teams/${team.id}`, { color: 'chartreuse' })).status).toBe(400);
    expect((await alice.call('PATCH', `/v1/teams/${team.id}`, { avatarUrl: 'javascript:alert(1)' })).status).toBe(400);

    // Anyone may leave.
    expectStatus(await bob.call('DELETE', `/v1/teams/${team.id}/members/${bob.userId}`), 200);
    const listed = expectStatus(await bob.call('GET', '/v1/teams'), 200).body.find((t: any) => t.id === team.id);
    expect(listed).toMatchObject({ memberCount: 1, myRole: null, color: 'teal', canManage: false });

    expectCode(await alice.call('DELETE', `/v1/teams/${team.id}`), 403, 'admin_required');
    expectStatus(await admin.call('DELETE', `/v1/teams/${team.id}`), 200);
    expect((await admin.call('GET', `/v1/teams/${team.id}`)).status).toBe(404);
  });
});

describe('teams as board members', () => {
  it('grants access through the team, effective role = max(direct, team roles)', async () => {
    const { boardId, groupId } = await makeBoard(admin, { type: 'private' });
    expect((await alice.call('GET', `/v1/boards/${boardId}`)).status).toBe(404);

    const added = expectStatus(await admin.call('POST', `/v1/boards/${boardId}/teams`, { teamId: designTeamId, role: 'viewer' }), 201).body;
    expect(added.teams).toEqual([expect.objectContaining({ teamId: designTeamId, role: 'viewer', memberCount: 1 })]);
    const asViewer = expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body;
    expect(asViewer.me).toMatchObject({ role: 'viewer', canEdit: false, teamIds: [designTeamId] });
    expect(asViewer.teams[0]).toMatchObject({ teamId: designTeamId, role: 'viewer' });
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'nope' }), 403, 'board_viewer');
    // Bob is not in the team: still invisible.
    expect((await bob.call('GET', `/v1/boards/${boardId}`)).status).toBe(404);

    // Being added to the board as a team notified alice.
    const { rows } = await db().query(
      `select count(*)::int as n from notifications where user_id = $1 and type = 'board_invite' and payload->>'boardId' = $2`,
      [alice.userId, boardId],
    );
    expect(rows[0].n).toBe(1);

    // A higher direct role wins over the team's viewer role.
    expectStatus(await admin.call('POST', `/v1/boards/${boardId}/members`, { userId: alice.userId, role: 'member' }), 201);
    expect(expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body.me.role).toBe('member');
    await makeItem(alice, boardId, groupId);

    // …and a higher team role wins over the direct member role: owners manage.
    expectStatus(await admin.call('PATCH', `/v1/boards/${boardId}/teams/${designTeamId}`, { role: 'owner' }), 200);
    const asOwner = expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body;
    expect(asOwner.me).toMatchObject({ role: 'owner', canManage: true });
    expectStatus(await alice.call('PATCH', `/v1/boards/${boardId}`, { permissionMode: 'edit_content' }), 200);

    // Without the team, the direct membership remains.
    expectStatus(await admin.call('DELETE', `/v1/boards/${boardId}/teams/${designTeamId}`), 200);
    expect(expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body.me.role).toBe('member');
    expectStatus(await admin.call('DELETE', `/v1/boards/${boardId}/members/${alice.userId}`), 200);
    expect((await alice.call('GET', `/v1/boards/${boardId}`)).status).toBe(404);
  });
});

describe('teams in People columns and mentions', () => {
  it('assigns a team, counts it in My Work and notifies the team once', async () => {
    const { boardId, groupId, people } = await makeBoard(admin);
    const item = await makeItem(admin, boardId, groupId, `Team task ${tag()}`);

    expect(
      (await admin.call('PUT', `/v1/items/${item.id}/columns/${people.id}`, { value: { teamIds: [randomUUID()] } })).status,
    ).toBe(400);
    expect((await admin.call('PUT', `/v1/items/${item.id}/columns/${people.id}`, { value: { teamIds: ['design'] } })).status).toBe(400);
    const set = expectStatus(
      await admin.call('PUT', `/v1/items/${item.id}/columns/${people.id}`, { value: { userIds: [alice.userId], teamIds: [designTeamId] } }),
      200,
    ).body;
    expect(set.value).toEqual({ userIds: [alice.userId], teamIds: [designTeamId] });

    // Alice was assigned directly and via her team: one notification.
    const assigned = await db().query(
      `select count(*)::int as n from notifications where user_id = $1 and type = 'assigned' and payload->>'itemId' = $2`,
      [alice.userId, item.id],
    );
    expect(assigned.rows[0].n).toBe(1);

    // Team-only assignment still lands in My Work.
    expectStatus(await admin.call('PUT', `/v1/items/${item.id}/columns/${people.id}`, { value: { teamIds: [designTeamId] } }), 200);
    const work = expectStatus(await alice.call('GET', '/v1/my-work'), 200).body;
    const all = [...work.overdue, ...work.today, ...work.thisWeek, ...work.later, ...work.noDate];
    expect(all.map((i: any) => i.id)).toContain(item.id);
    const bobWork = expectStatus(await bob.call('GET', '/v1/my-work'), 200).body;
    expect([...bobWork.noDate].map((i: any) => i.id)).not.toContain(item.id);

    // CSV export renders the team by name.
    const csv = expectStatus(await admin.call('GET', `/v1/boards/${boardId}/export.csv`), 200).body as string;
    expect(csv).toMatch(/Design/);

    // Mentioning the team and alice directly notifies her once.
    const update = expectStatus(
      await admin.call('POST', `/v1/items/${item.id}/updates`, {
        body: `@[Design](team:${designTeamId}) and @[Alice](user:${alice.userId}) please look`,
      }),
      201,
    ).body;
    expect(update.markdown).toContain(`@[Design](team:${designTeamId})`);
    const mentions = await db().query(
      `select count(*)::int as n from notifications where user_id = $1 and type = 'mention' and payload->>'updateId' = $2`,
      [alice.userId, update.id],
    );
    expect(mentions.rows[0].n).toBe(1);
    const bobMentions = await db().query(
      `select count(*)::int as n from notifications where user_id = $1 and payload->>'updateId' = $2`,
      [bob.userId, update.id],
    );
    expect(bobMentions.rows[0].n).toBe(0);
  });
});

describe('board permission modes', () => {
  it('enforces edit_everything / edit_content / edit_assigned_rows / view_only on representative writes', async () => {
    const { boardId, groupId, people, notes } = await makeBoard(admin);
    const extraGroup = expectStatus(await admin.call('POST', `/v1/boards/${boardId}/groups`, { title: 'Spare' }), 201).body;
    const mine = await makeItem(admin, boardId, groupId, 'Mine');
    const theirs = await makeItem(admin, boardId, groupId, 'Theirs');
    const ours = await makeItem(admin, boardId, groupId, 'Ours (team)');
    expectStatus(await admin.call('PUT', `/v1/items/${mine.id}/columns/${people.id}`, { value: { userIds: [alice.userId] } }), 200);
    expectStatus(await admin.call('PUT', `/v1/items/${ours.id}/columns/${people.id}`, { value: { teamIds: [designTeamId] } }), 200);
    const editNotes = (itemId: string, text: string) => alice.call('PUT', `/v1/items/${itemId}/columns/${notes.id}`, { value: { text } });

    // edit_everything (default): members change anything.
    const col = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'number', title: 'Points' }), 201).body;
    expectStatus(await alice.call('DELETE', `/v1/columns/${col.id}`), 200);

    // Only owners/admins pick the mode.
    expectCode(await alice.call('PATCH', `/v1/boards/${boardId}`, { permissionMode: 'edit_content' }), 403, 'board_owner_required');
    expect((await admin.call('PATCH', `/v1/boards/${boardId}`, { assignedColumnId: notes.id })).status).toBe(400);

    // edit_content: items and values, not structure.
    expectStatus(await admin.call('PATCH', `/v1/boards/${boardId}`, { permissionMode: 'edit_content' }), 200);
    await makeItem(alice, boardId, groupId);
    expectStatus(await editNotes(theirs.id, 'content ok'), 200);
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'X' }), 403, 'board_structure_locked');
    expectCode(await alice.call('DELETE', `/v1/groups/${extraGroup.id}`), 403, 'board_structure_locked');
    expectCode(await alice.call('PATCH', `/v1/boards/${boardId}`, { name: 'Renamed' }), 403, 'board_structure_locked');
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/views`, { type: 'table', name: 'Mine' }), 403, 'board_structure_locked');
    const board = expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body;
    expect(board).toMatchObject({ permissionMode: 'edit_content' });
    expect(board.me).toMatchObject({ canEdit: true, canEditStructure: false, canCreateItems: true, canManage: false });

    // edit_assigned_rows: only rows assigned to alice (or her team).
    expectStatus(await admin.call('PATCH', `/v1/boards/${boardId}`, { permissionMode: 'edit_assigned_rows', assignedColumnId: people.id }), 200);
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'new' }), 403, 'board_assigned_rows_only');
    expectStatus(await editNotes(mine.id, 'assigned ok'), 200);
    expectStatus(await editNotes(ours.id, 'team-assigned ok'), 200);
    expectCode(await editNotes(theirs.id, 'not mine'), 403, 'board_assigned_rows_only');
    expectCode(await alice.call('PATCH', `/v1/items/${theirs.id}`, { name: 'hijack' }), 403, 'board_assigned_rows_only');
    expectCode(
      await alice.call('POST', `/v1/boards/${boardId}/items/batch`, {
        itemIds: [mine.id, theirs.id],
        action: 'set_cell',
        columnId: notes.id,
        value: { text: 'batch' },
      }),
      403,
      'board_assigned_rows_only',
    );
    expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/items/batch`, { itemIds: [mine.id], action: 'set_cell', columnId: notes.id, value: { text: 'batch' } }),
      201,
    );
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'X' }), 403, 'board_structure_locked');
    // Updates (comments) stay open in every mode.
    expectStatus(await alice.call('POST', `/v1/items/${theirs.id}/updates`, { body: 'Can I take this?' }), 201);
    const item = expectStatus(await alice.call('GET', `/v1/items/${theirs.id}`), 200).body;
    expect(item.canEdit).toBe(false);
    expect(expectStatus(await alice.call('GET', `/v1/items/${mine.id}`), 200).body.canEdit).toBe(true);

    // view_only: nothing but updates for members; owners unaffected.
    expectStatus(await admin.call('PATCH', `/v1/boards/${boardId}`, { permissionMode: 'view_only' }), 200);
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/items`, { groupId, name: 'new' }), 403, 'board_view_only');
    expectCode(await editNotes(mine.id, 'blocked'), 403, 'board_view_only');
    expectCode(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'X' }), 403, 'board_view_only');
    expectCode(await alice.call('DELETE', `/v1/groups/${extraGroup.id}`), 403, 'board_view_only');
    expectStatus(await alice.call('POST', `/v1/items/${mine.id}/updates`, { body: 'Still allowed' }), 201);
    await makeItem(admin, boardId, groupId);
    expectStatus(await admin.call('DELETE', `/v1/groups/${extraGroup.id}`), 200);
  });
});

describe('column permissions', () => {
  it('restricts editing and hides restricted columns from every covered read path', async () => {
    const { boardId, groupId, notes } = await makeBoard(admin);
    const salary = expectStatus(await admin.call('POST', `/v1/boards/${boardId}/columns`, { type: 'number', title: 'Salary' }), 201).body;
    const item = await makeItem(admin, boardId, groupId, 'Payroll row');
    const SECRET = 987654321;

    expectCode(
      await alice.call('PUT', `/v1/columns/${salary.id}/permissions`, { permissions: { view: { userIds: [alice.userId] } } }),
      403,
      'board_owner_required',
    );
    expect(
      (await admin.call('PUT', `/v1/columns/${salary.id}/permissions`, { permissions: { view: { userIds: [randomUUID()] } } })).status,
    ).toBe(400);
    expect((await admin.call('PUT', `/v1/columns/${salary.id}/permissions`, { permissions: { view: { everyone: true } } })).status).toBe(400);
    expectStatus(await admin.call('PUT', `/v1/columns/${salary.id}/permissions`, { permissions: { view: { userIds: [bob.userId] } } }), 200);
    expectStatus(await admin.call('PUT', `/v1/columns/${notes.id}/permissions`, { permissions: { edit: { teamIds: [designTeamId] } } }), 200);

    // Alice subscribes before the secret is written, to check realtime.
    const live = await connectLive(alice.accessToken, `alice-${tag()}`);
    await live.subscribe(boardId);

    // Bob may see and edit the salary; he may not edit notes (team-only).
    expectStatus(await bob.call('PUT', `/v1/items/${item.id}/columns/${salary.id}`, { value: { number: SECRET } }), 200);
    expectCode(await bob.call('PUT', `/v1/items/${item.id}/columns/${notes.id}`, { value: { text: 'x' } }), 403, 'column_edit_restricted');
    expectStatus(await alice.call('PUT', `/v1/items/${item.id}/columns/${notes.id}`, { value: { text: 'design note' } }), 200);
    expectCode(
      await alice.call('PUT', `/v1/items/${item.id}/columns/${salary.id}`, { value: { number: 1 } }),
      403,
      'column_view_restricted',
    );
    expectCode(
      await bob.call('POST', `/v1/boards/${boardId}/items/batch`, { itemIds: [item.id], action: 'set_cell', columnId: notes.id, value: { text: 'y' } }),
      403,
      'column_edit_restricted',
    );

    // Realtime: alice gets the cell.changed frame, blanked.
    const frame = await live.waitFor((f) => f.type === 'cell.changed' && f.columnId === salary.id);
    expect(frame).toMatchObject({ value: null, previous: null, redacted: true });
    await live.close();

    const leaks = (body: unknown) => JSON.stringify(body).includes(String(SECRET));

    // Board payload: column absent, value stripped; other columns flagged.
    const asAlice = expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body;
    expect(asAlice.columns.map((c: any) => c.id)).not.toContain(salary.id);
    expect(asAlice.columns.find((c: any) => c.id === notes.id)).toMatchObject({ canEdit: true });
    expect(leaks(asAlice)).toBe(false);
    const asBob = expectStatus(await bob.call('GET', `/v1/boards/${boardId}`), 200).body;
    expect(asBob.columns.find((c: any) => c.id === notes.id)).toMatchObject({ canEdit: false });
    expect(leaks(asBob)).toBe(true);

    // Item card (values + activity), board activity, CSV export.
    const card = expectStatus(await alice.call('GET', `/v1/items/${item.id}`), 200).body;
    expect(card.columns.map((c: any) => c.id)).not.toContain(salary.id);
    expect(leaks(card)).toBe(false);
    expect(card.activity.some((a: any) => a.payload?.columnId === salary.id && a.payload.redacted === true)).toBe(true);
    const activity = expectStatus(await alice.call('GET', `/v1/boards/${boardId}/activity`), 200).body;
    expect(leaks(activity)).toBe(false);
    const csv = expectStatus(await alice.call('GET', `/v1/boards/${boardId}/export.csv`), 200).body as string;
    expect(csv).not.toContain('Salary');
    expect(csv).not.toContain(String(SECRET));
    expect(expectStatus(await bob.call('GET', `/v1/boards/${boardId}/export.csv`), 200).body).toContain(String(SECRET));

    // Paged items, cross-board query and full-text search strip / skip it too.
    const secretText = expectStatus(await admin.call('POST', `/v1/boards/${boardId}/columns`, { type: 'text', title: 'Secret notes' }), 201).body;
    expectStatus(await admin.call('PUT', `/v1/columns/${secretText.id}/permissions`, { permissions: { view: { userIds: [bob.userId] } } }), 200);
    const word = `zebrafish${tag()}`;
    expectStatus(await admin.call('PUT', `/v1/items/${item.id}/columns/${secretText.id}`, { value: { text: `the ${word} plan` } }), 200);
    const paged = expectStatus(await alice.call('GET', `/v1/boards/${boardId}/items`), 200).body;
    expect(paged.items.length).toBeGreaterThan(0);
    expect(leaks(paged) || JSON.stringify(paged).includes(word)).toBe(false);
    expect(leaks(expectStatus(await bob.call('GET', `/v1/boards/${boardId}/items`), 200).body)).toBe(true);
    const cross = await alice.call('POST', '/v1/items/query', { boardIds: [boardId] });
    expect(cross.status).toBeLessThan(300);
    expect(leaks(cross.body)).toBe(false);
    const found = expectStatus(await alice.call('GET', `/v1/search/full?q=${word}`), 200).body;
    expect(found.items).toEqual([]);
    expect(JSON.stringify(expectStatus(await bob.call('GET', `/v1/search/full?q=${word}`), 200).body)).toContain(item.id);

    // Duplicating returns the copy stripped too.
    const dup = expectStatus(await alice.call('POST', `/v1/items/${item.id}/duplicate`), 201).body;
    expect(leaks(dup)).toBe(false);

    // A hidden column cannot be restructured by someone who cannot see it.
    expect((await alice.call('PATCH', `/v1/columns/${salary.id}`, { title: 'Pay' })).status).toBe(404);

    // Lifting the restriction shows it again.
    expectStatus(await admin.call('PUT', `/v1/columns/${salary.id}/permissions`, { permissions: null }), 200);
    expect(leaks(expectStatus(await alice.call('GET', `/v1/boards/${boardId}`), 200).body)).toBe(true);
  });
});

describe('workspaces', () => {
  it('closed workspaces hide their main boards from non-members; folders and moves work', async () => {
    const ws = expectStatus(await admin.call('POST', '/v1/workspaces', { name: `Secret ${tag()}`, kind: 'closed' }), 201).body;
    expect(ws).toMatchObject({ kind: 'closed', myRole: 'owner', isMember: true });
    const main = await makeBoard(admin, { workspaceId: ws.id });
    const priv = await makeBoard(admin, { workspaceId: ws.id, type: 'private' });
    expectStatus(await admin.call('POST', `/v1/boards/${priv.boardId}/members`, { userId: bob.userId, role: 'member' }), 201);

    // Alice: neither the workspace nor its main board.
    expect(expectStatus(await alice.call('GET', '/v1/workspaces'), 200).body.map((w: any) => w.id)).not.toContain(ws.id);
    expect((await alice.call('GET', `/v1/boards/${main.boardId}`)).status).toBe(404);
    expect((await alice.call('GET', `/v1/workspaces/${ws.id}`)).status).toBe(404);
    expectCode(await alice.call('POST', '/v1/boards', { workspaceId: ws.id, name: 'sneak' }), 403, 'workspace_closed');
    // Bob reaches only the private board he was added to.
    const bobWs = expectStatus(await bob.call('GET', '/v1/workspaces'), 200).body.find((w: any) => w.id === ws.id);
    expect(bobWs).toMatchObject({ isMember: false, folders: [] });
    expect(bobWs.boards.map((b: any) => b.id)).toEqual([priv.boardId]);
    expect((await bob.call('GET', `/v1/boards/${main.boardId}`)).status).toBe(404);
    expectCode(await bob.call('POST', '/v1/boards', { workspaceId: ws.id, name: 'sneak' }), 403, 'workspace_closed');

    // Membership opens it up; only owners manage it.
    expectStatus(await admin.call('POST', `/v1/workspaces/${ws.id}/members`, { userIds: [alice.userId] }), 201);
    expectStatus(await alice.call('GET', `/v1/boards/${main.boardId}`), 200);
    expectCode(await alice.call('PATCH', `/v1/workspaces/${ws.id}`, { name: 'Mine' }), 403, 'workspace_owner_required');
    expectStatus(await admin.call('PATCH', `/v1/workspaces/${ws.id}`, { name: `Renamed ${tag()}` }), 200);

    // Folders: one level of nesting.
    const folder = expectStatus(await alice.call('POST', `/v1/workspaces/${ws.id}/folders`, { name: 'Q3', color: 'teal' }), 201).body;
    const sub = expectStatus(await alice.call('POST', `/v1/workspaces/${ws.id}/folders`, { name: 'Sprint', parentFolderId: folder.id }), 201).body;
    expect((await alice.call('POST', `/v1/workspaces/${ws.id}/folders`, { name: 'Too deep', parentFolderId: sub.id })).status).toBe(400);
    expectStatus(await admin.call('POST', `/v1/boards/${main.boardId}/move`, { folderId: sub.id }), 201);
    expectCode(await alice.call('POST', `/v1/boards/${main.boardId}/move`, { folderId: folder.id }), 403, 'board_owner_required');
    let listed = expectStatus(await alice.call('GET', '/v1/workspaces'), 200).body.find((w: any) => w.id === ws.id);
    expect(listed.boards.find((b: any) => b.id === main.boardId).folderId).toBe(sub.id);
    expect(listed.folders.map((f: any) => f.id).sort()).toEqual([folder.id, sub.id].sort());
    // Deleting a folder moves its boards up a level.
    expectStatus(await alice.call('DELETE', `/v1/folders/${sub.id}`), 200);
    listed = expectStatus(await alice.call('GET', '/v1/workspaces'), 200).body.find((w: any) => w.id === ws.id);
    expect(listed.boards.find((b: any) => b.id === main.boardId).folderId).toBe(folder.id);

    // Moving a board into another workspace.
    const home = await defaultWorkspaceId(admin);
    expectStatus(await admin.call('POST', `/v1/boards/${priv.boardId}/move`, { workspaceId: home }), 201);
    expect(expectStatus(await bob.call('GET', `/v1/boards/${priv.boardId}`), 200).body.workspace.id).toBe(home);

    // Deleting a non-empty workspace needs a destination for its boards.
    expectCode(await admin.call('DELETE', `/v1/workspaces/${ws.id}`), 409, 'workspace_not_empty');
    expectStatus(await admin.call('DELETE', `/v1/workspaces/${ws.id}?moveBoardsTo=${home}`), 200);
    // Now in an open workspace: visible to bob as a main board.
    expectStatus(await bob.call('GET', `/v1/boards/${main.boardId}`), 200);
  });
});
