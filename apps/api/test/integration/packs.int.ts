/**
 * Solution packs end to end: gallery, admin-only install/preview/export,
 * reference remapping on install, feature-flag refusal, workspace-name
 * conflicts, transactional rollback, settings fragments, export → install →
 * export round trip, and upgrades that add without touching user data.
 */
import { describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, signup, type Session } from './client';

const PMO = 'dayflow.government-pmo';

function customPack(version: string, extraBoards: unknown[] = [], extra: Record<string, unknown> = {}) {
  return {
    format: 'dayflow.pack',
    formatVersion: 1,
    manifest: { id: 'test.delivery', name: 'Delivery', version, requiredFeatures: [] },
    workspaces: [{ key: 'ws', name: `Delivery ${Math.random().toString(36).slice(2, 8)}`, folders: [{ key: 'f', name: 'Plans' }] }],
    boards: [
      {
        key: 'tasks',
        name: 'Tasks',
        workspace: 'ws',
        folder: 'f',
        columns: [
          { key: 'status', type: 'status', title: 'Status', settings: { labels: [{ id: 'open', label: 'Open', color: 'red', isDone: false }, { id: 'done', label: 'Done', color: 'green', isDone: true }] } },
          { key: 'cost', type: 'number', title: 'Cost' },
        ],
        groups: [{ key: 'todo', title: 'To do', color: 'blue' }],
        views: [{ key: 'main', type: 'table', name: 'Main', isDefault: true, config: { sort: [{ field: 'cost', direction: 'desc' }] } }],
        items: [{ name: 'Seed task', group: 'todo', cells: { status: { labelId: 'open' }, cost: { number: 5 } } }],
      },
      ...extraBoards,
    ],
    ...extra,
  };
}

async function board(s: Session, id: string) {
  return expectStatus(await s.call('GET', `/v1/boards/${id}`), 200).body;
}

const colByTitle = (b: any, title: string) => b.columns.find((c: any) => c.title === title);

describe('solution packs', () => {
  it('lists the gallery; install, preview, export and the installed list are admin-only', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    const gallery = expectStatus(await member.call('GET', '/v1/packs'), 200).body;
    expect(gallery.map((p: any) => p.id)).toEqual(expect.arrayContaining([PMO, 'dayflow.template.scrum']));
    expect(gallery.find((p: any) => p.id === PMO).contents.boards).toBe(6);
    expect(expectStatus(await member.call('GET', `/v1/packs/${PMO}`), 200).body.manifest.id).toBe(PMO);

    for (const [method, path, body] of [
      ['POST', '/v1/packs/install', { packId: PMO }],
      ['POST', '/v1/packs/preview', { packId: PMO }],
      ['POST', '/v1/packs/export', { workspaceIds: [] }],
      ['GET', '/v1/packs/installed', undefined],
    ] as const) {
      const res = await member.call(method, path, body);
      expect(res.status, path).toBe(403);
      expect(res.body.code).toBe('admin_only');
    }
    const { rows } = await db().query('select count(*)::int as n from installed_packs where account_id = $1', [admin.accountId]);
    expect(rows[0].n).toBe(0);
  });

  it('installs the PMO pack with every reference remapped to the new ids', async () => {
    const admin = await signup();
    const preview = expectStatus(await admin.call('POST', '/v1/packs/preview', { packId: PMO }), 201).body;
    expect(preview).toMatchObject({ mode: 'install', dryRun: true, installed: false, missingFeatures: [], conflicts: [] });
    expect(preview.create.boards).toHaveLength(6);
    expect(preview.create.automations).toBe(6);
    // The rehearsal rolled back.
    const before = await db().query('select count(*)::int as n from boards where account_id = $1', [admin.accountId]);

    const result = expectStatus(await admin.call('POST', '/v1/packs/install', { packId: PMO }), 201).body;
    expect(result.installed).toBe(true);
    const after = await db().query('select count(*)::int as n from boards where account_id = $1', [admin.accountId]);
    expect(after.rows[0].n - before.rows[0].n).toBe(6);

    const ids = result.mapping.boards;
    const programmes = await board(admin, ids.programmes);
    const projects = await board(admin, ids.projects);
    const connect = colByTitle(projects, 'Programme');
    expect(connect.settings.boardIds).toEqual([ids.programmes]);
    const mirror = colByTitle(projects, 'Programme health');
    expect(mirror.settings.connectColumnId).toBe(connect.id);
    expect(mirror.settings.targets).toEqual({ [ids.programmes]: colByTitle(programmes, 'Health').id });
    expect(mirror.settings.resultKind).toBe('status');
    const remaining = colByTitle(projects, 'Remaining');
    expect(remaining.settings.formula).toBe(`{${colByTitle(projects, 'Budget').id}} - {${colByTitle(projects, 'Spent').id}}`);
    expect(remaining.settings.resultType).toBe('number');
    expect(colByTitle(projects, 'Progress').settings.columns[0].columnId).toBe(colByTitle(projects, 'Status').id);

    // Workflow, views, automations (creator = installing admin), team roles, folder.
    const wf = await db().query('select config from status_workflows where board_id = $1', [ids.projects]);
    expect(wf.rows[0].config.initialLabelIds).toEqual(['not_started']);
    const views = await db().query('select type, config from board_views where board_id = $1 order by position', [ids.projects]);
    expect(views.rows.map((v) => v.type)).toEqual(['table', 'kanban', 'calendar', 'table']);
    expect(views.rows[1].config.laneColumnId).toBe(colByTitle(projects, 'Status').id);
    const rules = await db().query('select trigger, actions, created_by_user_id from automation_rules where board_id = $1 order by name', [ids.projects]);
    expect(rules.rows).toHaveLength(2);
    expect(rules.rows.every((r) => r.created_by_user_id === admin.userId)).toBe(true);
    const closing = projects.groups.find((g: any) => g.title === 'Closing');
    expect(rules.rows.find((r) => r.actions[0].type === 'move_to_group').actions[0].groupId).toBe(closing.id);
    const roles = await db().query('select t.name, r.role from board_team_members r join teams t on t.id = r.team_id where r.board_id = $1 order by t.name', [ids.projects]);
    expect(roles.rows).toEqual([
      { name: 'Executive sponsors', role: 'viewer' },
      { name: 'Programme office', role: 'owner' },
      { name: 'Project managers', role: 'member' },
    ]);
    const folder = await db().query('select f.name from boards b join folders f on f.id = b.folder_id where b.id = $1', [ids.risks]);
    expect(folder.rows[0].name).toBe('Governance');

    const installed = expectStatus(await admin.call('GET', '/v1/packs/installed'), 200).body;
    expect(installed).toEqual([expect.objectContaining({ packId: PMO, version: '1.0.0', upgradeAvailable: false })]);
    const audit = await db().query("select action from audit_log where account_id = $1 and action like 'pack.%'", [admin.accountId]);
    expect(audit.rows.map((r) => r.action)).toEqual(['pack.installed']);

    const again = await admin.call('POST', '/v1/packs/install', { packId: PMO });
    expect(again.status).toBe(409);
    expect(again.body.code).toBe('pack_already_installed');
  });

  it('refuses a pack whose features are switched off', async () => {
    const admin = await signup();
    expectStatus(await admin.call('PATCH', '/v1/account/settings', { features: { agile: false } }), 200);
    const preview = expectStatus(await admin.call('POST', '/v1/packs/preview', { packId: 'dayflow.template.scrum' }), 201).body;
    expect(preview.missingFeatures).toEqual(['agile']);
    const res = await admin.call('POST', '/v1/packs/install', { packId: 'dayflow.template.scrum' });
    expect(res.status).toBe(403);
    expect(res.body).toMatchObject({ code: 'pack_features_disabled', features: ['agile'] });
  });

  it('reports workspace-name conflicts and renames on request', async () => {
    const admin = await signup();
    const pack = customPack('1.0.0');
    expectStatus(await admin.call('POST', '/v1/workspaces', { name: pack.workspaces[0].name }), 201);
    const preview = expectStatus(await admin.call('POST', '/v1/packs/preview', { pack }), 201).body;
    expect(preview.conflicts).toEqual([expect.objectContaining({ kind: 'workspace', key: 'ws', resolution: 'fail' })]);
    const refused = await admin.call('POST', '/v1/packs/install', { pack });
    expect(refused.status).toBe(409);
    expect(refused.body.code).toBe('pack_conflicts');
    const ok = expectStatus(await admin.call('POST', '/v1/packs/install', { pack, onConflict: 'rename' }), 201).body;
    expect(ok.create.workspaces[0].name).toBe(`${pack.workspaces[0].name} (2)`);
  });

  it('installs all or nothing: a failure late in the pack leaves no trace', async () => {
    const admin = await signup();
    const bad = customPack('1.0.0', [
      {
        key: 'broken',
        name: 'Broken',
        workspace: 'ws',
        columns: [{ key: 'state', type: 'status', title: 'State', settings: { labels: [{ id: 'a', label: 'A', color: 'red', isDone: false }] } }],
        groups: [{ key: 'g', title: 'G' }],
        items: [{ name: 'Bad cell', group: 'g', cells: { state: { labelId: 'no_such_label' } } }],
      },
    ]);
    const count = async () =>
      (await db().query('select (select count(*) from workspaces where account_id = $1)::int as w, (select count(*) from boards where account_id = $1)::int as b, (select count(*) from teams where account_id = $1)::int as t', [admin.accountId])).rows[0];
    const before = await count();
    const res = await admin.call('POST', '/v1/packs/install', { pack: bad });
    expect(res.status).toBe(400);
    expect(res.body).toMatchObject({ code: 'invalid_pack', path: 'boards.1.items.0.cells.state' });
    expect(await count()).toEqual(before);
    const installed = await db().query('select count(*)::int as n from installed_packs where account_id = $1', [admin.accountId]);
    expect(installed.rows[0].n).toBe(0);

    // The dry run finds the same problem.
    const dry = await admin.call('POST', '/v1/packs/preview', { pack: bad });
    expect(dry.status).toBe(400);
    expect(dry.body.path).toBe('boards.1.items.0.cells.state');

    // Schema problems are reported before anything runs.
    const invalid = await admin.call('POST', '/v1/packs/install', { pack: { ...bad, formatVersion: 7 } });
    expect(invalid.status).toBe(400);
    expect(invalid.body.code).toBe('invalid_pack');
  });

  it('applies the settings fragment (terminology, locale) and audits it', async () => {
    const admin = await signup();
    const pack = customPack('1.0.0', [], {
      settings: { terminology: { en: { board: { singular: 'Register', plural: 'Registers' } } }, locale: { currency: 'ETB', timezone: 'Africa/Nairobi' } },
    });
    expectStatus(await admin.call('POST', '/v1/packs/install', { pack }), 201);
    const settings = expectStatus(await admin.call('GET', '/v1/account/settings'), 200).body;
    expect(settings.locale).toMatchObject({ currency: 'ETB', timezone: 'Africa/Nairobi' });
    expect(settings.terminology.en.board).toEqual({ singular: 'Register', plural: 'Registers' });
    const audit = await db().query("select metadata from audit_log where account_id = $1 and action = 'account.settings_updated'", [admin.accountId]);
    expect(audit.rows[0].metadata.via).toEqual({ pack: 'test.delivery' });
  });

  it('round-trips: export → install into a fresh account → export gives the same pack', async () => {
    const a = await signup();
    const installed = expectStatus(await a.call('POST', '/v1/packs/install', { packId: PMO }), 201).body;
    const workspaceId = installed.mapping.workspaces.programme_office;
    const manifest = { id: 'acme.pmo', name: 'Acme PMO', version: '2.0.0', author: 'Acme' };
    const first = expectStatus(await a.call('POST', '/v1/packs/export', { workspaceIds: [workspaceId], includeItems: true, manifest }), 201).body;
    expect(first.manifest).toMatchObject({ id: 'acme.pmo', version: '2.0.0', kind: 'solution' });
    expect(first.boards).toHaveLength(6);
    expect(JSON.stringify(first)).not.toMatch(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/);
    const projects = first.boards.find((b: any) => b.name === 'Projects');
    expect(projects.columns.find((c: any) => c.title === 'Programme health').settings).toMatchObject({ connectColumnId: 'programme', targets: { programmes: 'programmes.health' } });
    expect(projects.agile.workflows[0].column).toBe('status');
    expect(first.teams.map((t: any) => t.name)).toEqual(['Executive sponsors', 'Programme office', 'Project managers']);

    const b = await signup();
    expectStatus(await b.call('POST', '/v1/packs/install', { pack: first }), 201);
    const bWorkspace = (await db().query('select id from workspaces where account_id = $1 and name = $2', [b.accountId, 'Programme office'])).rows[0].id;
    const second = expectStatus(await b.call('POST', '/v1/packs/export', { workspaceIds: [bWorkspace], includeItems: true, manifest }), 201).body;
    expect(second).toEqual(first);
  });

  it('upgrades add new boards, columns and automations without touching existing data', async () => {
    const admin = await signup();
    const v1 = customPack('1.0.0');
    const first = expectStatus(await admin.call('POST', '/v1/packs/install', { pack: v1 }), 201).body;
    const tasksId = first.mapping.boards.tasks;
    const tasks = await board(admin, tasksId);
    // The organisation uses the board: renames it, edits the seed item, adds one.
    expectStatus(await admin.call('PATCH', `/v1/boards/${tasksId}`, { name: 'Our tasks' }), 200);
    const groupId = tasks.groups[0].id;
    const mine = expectStatus(await admin.call('POST', `/v1/boards/${tasksId}/items`, { groupId, name: 'My own task' }), 201).body;
    const itemsBefore = (await db().query('select id, name from items where board_id = $1 order by name', [tasksId])).rows;
    const valuesBefore = (await db().query('select item_id, column_id, value from column_values cv join items i on i.id = cv.item_id where i.board_id = $1 order by item_id, column_id', [tasksId])).rows;

    const v2 = customPack('1.1.0', [
      {
        key: 'risks',
        name: 'Risks',
        workspace: 'ws',
        columns: [{ key: 'task', type: 'connect_boards', title: 'Task', settings: { boardIds: ['tasks'] } }],
        groups: [{ key: 'open', title: 'Open' }],
        items: [{ name: 'Sample risk', group: 'open' }],
      },
    ]);
    v2.workspaces[0].name = v1.workspaces[0].name;
    (v2.boards[0] as any).columns.push({ key: 'due', type: 'date', title: 'Due' });
    (v2.boards[0] as any).automations = [
      { key: 'done_rule', name: 'Done moves nowhere', trigger: { type: 'status_changed', config: { columnId: 'status', toLabelId: 'done' } }, actions: [{ type: 'clear_column', columnId: 'due' }] },
    ];
    (v2.boards[0] as any).items.push({ name: 'Should not be added', group: 'todo', cells: {} });

    const preview = expectStatus(await admin.call('POST', '/v1/packs/preview', { pack: v2 }), 201).body;
    expect(preview).toMatchObject({ mode: 'upgrade', installedVersion: '1.0.0', conflicts: [] });
    expect(preview.create.boards.map((x: any) => x.key)).toEqual(['risks']);
    expect(preview.create.columns).toBe(2);
    expect(preview.create.automations).toBe(1);

    const up = expectStatus(await admin.call('POST', '/v1/packs/install', { pack: v2 }), 201).body;
    expect(up.mode).toBe('upgrade');
    const risks = await board(admin, up.mapping.boards.risks);
    expect(colByTitle(risks, 'Task').settings.boardIds).toEqual([tasksId]);

    const after = await board(admin, tasksId);
    expect(after.name).toBe('Our tasks');
    expect(after.columns.map((c: any) => c.title)).toEqual(['Status', 'Cost', 'Due']);
    expect((await db().query('select id, name from items where board_id = $1 order by name', [tasksId])).rows).toEqual(itemsBefore);
    expect(itemsBefore.some((i) => i.id === mine.id)).toBe(true);
    expect(
      (await db().query('select item_id, column_id, value from column_values cv join items i on i.id = cv.item_id where i.board_id = $1 order by item_id, column_id', [tasksId])).rows,
    ).toEqual(valuesBefore);
    const rules = await db().query('select name from automation_rules where board_id = $1', [tasksId]);
    expect(rules.rows.map((r) => r.name)).toEqual(['Done moves nowhere']);

    const listed = expectStatus(await admin.call('GET', '/v1/packs/installed'), 200).body;
    expect(listed[0]).toMatchObject({ version: '1.1.0' });
    expect((await admin.call('POST', '/v1/packs/install', { pack: v1 })).status).toBe(409);
  });

  it('keeps board creation from the (now pack-based) templates', async () => {
    const admin = await signup();
    const ws = expectStatus(await admin.call('GET', '/v1/workspaces'), 200).body[0].id;
    const created = expectStatus(await admin.call('POST', '/v1/boards', { workspaceId: ws, name: 'Sprints', template: 'scrum' }), 201).body;
    const full = await board(admin, created.id);
    expect(full.columns.filter((c: any) => c.scope === 'items').map((c: any) => c.title)).toEqual(['Status', 'Type', 'Story points', 'Sprint', 'Assignee', 'Priority']);
    const agile = expectStatus(await admin.call('GET', `/v1/boards/${created.id}/agile`), 200).body;
    expect(agile.sprintsEnabled).toBe(true);
    const templates = expectStatus(await admin.call('GET', '/v1/templates'), 200).body;
    expect(templates.filter((t: any) => !t.isCustom).map((t: any) => t.key)).toContain('kanban');
  });
});
