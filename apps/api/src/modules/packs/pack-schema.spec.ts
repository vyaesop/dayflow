import { describe, expect, it } from 'vitest';
import { findTemplate, templateGallery } from '../boards/templates.catalog';
import { builtInPacks, findBuiltInPack, packSummary } from './pack-catalog';
import { remapTemplates } from './pack-installer.service';
import {
  compareVersions,
  impliedFeatures,
  PackValidationError,
  parsePack,
  remapAutomationRefs,
  remapColumnSettings,
  remapViewConfigRefs,
  validatePack,
  type PackInput,
} from './pack-schema';

const U1 = '11111111-1111-4111-8111-111111111111';
const U2 = '22222222-2222-4222-8222-222222222222';
const B1 = '33333333-3333-4333-8333-333333333333';

function pack(boards: PackInput['boards'], extra: Partial<PackInput> = {}): PackInput {
  return { format: 'dayflow.pack', formatVersion: 1, manifest: { id: 'test.pack', name: 'Test', version: '1.0.0' }, boards, ...extra };
}

const status = { key: 'status', type: 'status', title: 'Status', settings: { labels: [{ id: 'done', label: 'Done', color: 'green', isDone: true }] } };

function expectInvalid(input: unknown, path: RegExp | string, message?: RegExp) {
  try {
    parsePack(input);
  } catch (err) {
    expect(err).toBeInstanceOf(PackValidationError);
    const e = err as PackValidationError;
    if (typeof path === 'string') expect(e.path).toBe(path);
    else expect(e.path ?? '').toMatch(path);
    if (message) expect(e.message).toMatch(message);
    return;
  }
  throw new Error('expected the pack to be rejected');
}

describe('built-in packs', () => {
  it('every shipped pack validates and has a unique id', () => {
    const packs = builtInPacks();
    expect(packs.length).toBeGreaterThanOrEqual(9);
    expect(new Set(packs.map((p) => p.manifest.id)).size).toBe(packs.length);
  });

  it('the template packs keep the board template gallery (incl. Scrum/Kanban agile setup)', () => {
    const keys = templateGallery().map((t) => t.key);
    expect(keys).toEqual(['blank', 'task_management', 'content_calendar', 'client_projects', 'event_management', 'requests_and_approvals', 'scrum', 'kanban']);
    const scrum = findTemplate('scrum')!;
    expect(scrum.agile?.statusColumn).toBe('Status');
    expect(scrum.agile?.workflows?.[0].column).toBe('Status');
    expect(scrum.agile?.workflows?.[0].transitions[0].conditions?.requiredColumns).toEqual(['Story points']);
    expect(scrum.agile?.itemTypes?.find((t) => t.id === 'bug')?.requiredColumns).toEqual(['Priority']);
    const task = findTemplate('task_management')!;
    expect(task.items[0]).toMatchObject({ name: 'Write the project brief', group: 0, cells: { Status: { labelId: 'working' } } });
  });

  it('the government PMO pack is generic and complete', () => {
    const pmo = findBuiltInPack('dayflow.government-pmo')!;
    const summary = packSummary(pmo);
    expect(summary.kind).toBe('solution');
    expect(summary.contents.boards).toBe(6);
    expect(summary.contents.automations).toBeGreaterThanOrEqual(2);
    expect(summary.contents.workflows).toBe(1);
    expect(summary.requiredFeatures).toEqual(expect.arrayContaining(['automations', 'formulas']));
    expect(JSON.stringify(pmo).toLowerCase()).not.toContain('addis');
  });
});

describe('pack schema', () => {
  it('accepts a minimal pack and fills defaults', () => {
    const p = parsePack(pack([{ key: 'b', name: 'B', columns: [status] }]));
    expect(p.manifest).toMatchObject({ kind: 'solution', requiredFeatures: [], locales: ['en'] });
    expect(p.boards[0]).toMatchObject({ type: 'main', groups: [], views: [], automations: [], items: [] });
    expect(p.boards[0].columns[0].scope).toBe('items');
  });

  it('rejects malformed documents with a path', () => {
    expectInvalid({ ...pack([]), format: 'other' }, 'format');
    expectInvalid({ ...pack([]), manifest: { id: 'Bad Id', name: 'x', version: '1.0.0' } }, 'manifest.id');
    expectInvalid({ ...pack([]), manifest: { id: 'a.b', name: 'x', version: 'one' } }, 'manifest.version');
    expectInvalid({ ...pack([]), manifest: { id: 'a.b', name: 'x', version: '1.0.0', requiredFeatures: ['teleport'] } }, /manifest.requiredFeatures/);
    expectInvalid({ ...pack([]), extra: true }, /.*/);
    expectInvalid(pack([], { settings: { branding: { displayName: 'X' } } as never }), /settings/);
  });

  it('refuses packs for a newer platform', () => {
    expectInvalid({ ...pack([]), manifest: { id: 'a.b', name: 'x', version: '1.0.0', minPlatformVersion: '99.0.0' } }, 'manifest.minPlatformVersion');
  });

  it('checks keys are unique and column types are registered (any registered type, no fixed list)', () => {
    expectInvalid(pack([{ key: 'b', name: 'B' }, { key: 'b', name: 'C' }]), 'boards.1.key', /duplicate/);
    expectInvalid(pack([{ key: 'b', name: 'B', columns: [status, { ...status }] }]), 'boards.0.columns.1.key');
    expectInvalid(pack([{ key: 'b', name: 'B', columns: [{ key: 'x', type: 'hologram', title: 'X' }] }]), 'boards.0.columns.0.type', /unknown column type/);
  });

  it('checks references: workspaces, folders, groups, teams, column settings, views, automations, agile', () => {
    expectInvalid(pack([{ key: 'b', name: 'B', workspace: 'nope' }]), 'boards.0.workspace');
    expectInvalid(pack([{ key: 'b', name: 'B', workspace: 'w', folder: 'f' }], { workspaces: [{ key: 'w', name: 'W' }] }), 'boards.0.folder');
    expectInvalid(pack([{ key: 'b', name: 'B', teamRoles: [{ team: 't', role: 'member' }] }]), 'boards.0.teamRoles.0.team');
    expectInvalid(pack([{ key: 'b', name: 'B', items: [{ name: 'i', group: 'g' }] }]), 'boards.0.items.0.group');
    expectInvalid(
      pack([{ key: 'b', name: 'B', columns: [{ key: 'f', type: 'formula', title: 'F', settings: { formula: '{missing} + 1' } }] }]),
      'boards.0.columns.0.settings',
      /missing/,
    );
    expectInvalid(
      pack([{ key: 'b', name: 'B', columns: [{ key: 'c', type: 'connect_boards', title: 'C', settings: { boardIds: ['elsewhere'] } }] }]),
      'boards.0.columns.0.settings',
      /elsewhere/,
    );
    expectInvalid(pack([{ key: 'b', name: 'B', views: [{ key: 'v', type: 'kanban', name: 'V', config: { laneColumnId: 'nope' } }] }]), 'boards.0.views.0.config');
    expectInvalid(
      pack([{ key: 'b', name: 'B', columns: [status], automations: [{ key: 'a', trigger: { type: 'item_created', config: {} }, actions: [{ type: 'move_to_group', groupId: 'nope' }] }] }]),
      'boards.0.automations.0',
    );
    expectInvalid(pack([{ key: 'b', name: 'B', columns: [status], agile: { statusColumn: 'state' } }]), 'boards.0.agile');
    expectInvalid(pack([{ key: 'b', name: 'B', columns: [status], groups: [{ key: 'g', title: 'G' }], items: [{ name: 'i', group: 'g', cells: { nope: {} } }] }]), 'boards.0.items.0.cells');
  });

  it('resolves cross-board references: connect by board key, mirror targets qualified', () => {
    const ok = validatePack(
      pack([
        { key: 'a', name: 'A', columns: [status] },
        {
          key: 'b',
          name: 'B',
          columns: [
            { key: 'link', type: 'connect_boards', title: 'Link', settings: { boardIds: ['a'] } },
            { key: 'm', type: 'mirror', title: 'M', settings: { connectColumnId: 'link', targets: { a: 'a.status' } } },
          ],
        },
      ]),
    );
    expect(ok.ok).toBe(true);
  });
});

describe('reference remapping', () => {
  it('remaps column settings through the type registry in both directions', () => {
    const toIds = new Map([
      ['budget', U1],
      ['spent', U2],
    ]);
    const formula = remapColumnSettings('formula', { formula: '{budget} - {spent}' }, toIds, new Map());
    expect(formula).toEqual({ settings: { formula: `{${U1}} - {${U2}}` }, unresolved: [] });
    const back = remapColumnSettings('formula', formula.settings, new Map([[U1, 'budget'], [U2, 'spent']]), new Map());
    expect(back.settings.formula).toBe('{budget} - {spent}');

    const mirror = remapColumnSettings('mirror', { connectColumnId: 'link', targets: { a: 'a.status' } }, new Map([['link', U1], ['a.status', U2]]), new Map([['a', B1]]));
    expect(mirror.settings).toMatchObject({ connectColumnId: U1, targets: { [B1]: U2 } });

    // Two-way pairings are not portable; unknown references are reported, not guessed.
    const connect = remapColumnSettings('connect_boards', { boardIds: ['a', 'zz'], twoWay: true, pairedColumnId: U2 }, new Map(), new Map([['a', B1]]));
    expect(connect.settings).toEqual({ boardIds: [B1, 'zz'] });
    expect(connect.unresolved).toEqual(['zz']);

    // Types without references pass through untouched (status labels keep their ids).
    expect(remapColumnSettings('status', status.settings, new Map(), new Map())).toEqual({ settings: status.settings, unresolved: [] });
  });

  it('remaps view configs (filters, sort, lanes, hidden columns, group filters)', () => {
    const { config, unresolved } = remapViewConfigRefs(
      {
        filters: { conjunction: 'and', rules: [{ id: 'r', field: 'status', operator: 'is_any_of', value: ['done'] }, { id: 'g', field: 'group', operator: 'is_any_of', value: ['todo'] }] },
        sort: [{ field: 'name', direction: 'asc' }],
        laneColumnId: 'status',
        hiddenColumnIds: ['status', 'ghost'],
      },
      new Map([['status', U1]]),
      new Map([['todo', U2]]),
    );
    expect(config).toMatchObject({
      filters: { rules: [{ field: U1, value: ['done'] }, { field: 'group', value: [U2] }] },
      sort: [{ field: 'name' }],
      laneColumnId: U1,
    });
    expect(unresolved).toEqual(['ghost']);
  });

  it('remaps automations and drops user ids', () => {
    const r = remapAutomationRefs(
      {
        trigger: { type: 'person_assigned', config: { columnId: 'owner', userId: U1 } },
        conditions: { conjunction: 'and', rules: [{ id: 'c', field: 'status', operator: 'is_none_of', value: ['done'] }] },
        actions: [
          { type: 'notify', recipients: { userIds: [U1], peopleColumnIds: ['owner'] }, message: 'Hi {column:status}' },
          { type: 'move_to_board', boardId: 'other', groupId: 'inbox' },
          { type: 'create_item', groupId: 'g', name: 'x', values: { status: { labelId: 'done' } } },
        ],
      },
      {
        columns: new Map([['owner', U1], ['status', U2]]),
        groups: new Map([['g', B1]]),
        boards: new Map([['other', B1]]),
        groupsOfBoard: (k) => (k === 'other' ? new Map([['inbox', U2]]) : undefined),
      },
    );
    expect(r.unresolved).toEqual([]);
    expect(r.trigger).toEqual({ type: 'person_assigned', config: { columnId: U1 } });
    expect(r.conditions).toMatchObject({ rules: [{ field: U2 }] });
    expect(r.actions[0]).toEqual({ type: 'notify', recipients: { peopleColumnIds: [U1] }, message: 'Hi {column:status}' });
    expect(r.actions[1]).toEqual({ type: 'move_to_board', boardId: B1, groupId: U2 });
    expect(r.actions[2].values).toEqual({ [U2]: { labelId: 'done' } });
    expect(remapTemplates(r.actions[0], new Map([['status', U2]])).message).toBe(`Hi {column:${U2}}`);
  });

  it('derives required features from contents and compares versions', () => {
    const p = parsePack(
      pack([
        {
          key: 'b',
          name: 'B',
          columns: [status, { key: 'f', type: 'formula', title: 'F' }],
          automations: [{ key: 'a', trigger: { type: 'item_created', config: {} }, actions: [{ type: 'archive_item' }] }],
        },
      ]),
    );
    expect(impliedFeatures(p).sort()).toEqual(['automations', 'formulas']);
    expect(compareVersions('1.10.0', '1.9.9')).toBeGreaterThan(0);
    expect(compareVersions('1.0.0', '1.0.0')).toBe(0);
  });
});
