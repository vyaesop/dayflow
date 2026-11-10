import { describe, expect, it } from 'vitest';
import { AutomationConfigError, parseRuleInput, validateRuleConfig, type BoardShape } from './automation-config';
import { buildFromRecipe, RECIPES } from './recipes';

const ALICE = '11111111-1111-4111-8111-111111111111';
const BOB = '22222222-2222-4222-8222-222222222222';
const STRANGER = '33333333-3333-4333-8333-333333333333';
const OTHER_BOARD = '44444444-4444-4444-8444-444444444444';

const shape: BoardShape = {
  boardId: 'board-1',
  columns: [
    {
      id: 'status',
      type: 'status',
      title: 'Status',
      position: 1,
      scope: 'items',
      settings: {
        labels: [
          { id: 'working', label: 'Working on it', color: 'amber', isDone: false },
          { id: 'done', label: 'Done', color: 'green', isDone: true },
          { id: 'stuck', label: 'Stuck', color: 'red', isDone: false },
        ],
      },
    },
    { id: 'owner', type: 'people', title: 'Owner', position: 2, scope: 'items', settings: {} },
    { id: 'due', type: 'date', title: 'Due', position: 3, scope: 'items', settings: {} },
    { id: 'notes', type: 'text', title: 'Notes', position: 4, scope: 'items', settings: {} },
    { id: 'done_box', type: 'checkbox', title: 'Done?', position: 5, scope: 'items', settings: {} },
    { id: 'serial', type: 'item_id', title: 'ID', position: 6, scope: 'items', settings: {} },
    { id: 'sub_status', type: 'status', title: 'Status', position: 1, scope: 'subitems', settings: { labels: [{ id: 'done', label: 'Done', color: 'green', isDone: true }] } },
  ],
  groups: [
    { id: 'g-todo', title: 'To do' },
    { id: 'g-done', title: 'Done' },
  ],
  memberIds: new Set([ALICE, BOB]),
  boards: new Map([[OTHER_BOARD, { name: 'Archive board', groupIds: ['g-other'] }]]),
};

function validate(raw: unknown) {
  return validateRuleConfig(parseRuleInput(raw), shape);
}

function rejects(raw: unknown, message: RegExp) {
  expect(() => validate(raw)).toThrow(AutomationConfigError);
  expect(() => validate(raw)).toThrow(message);
}

describe('rule validation', () => {
  it('accepts the canonical "status → Done: notify and move" rule', () => {
    const config = validate({
      trigger: { type: 'status_changed', config: { columnId: 'status', toLabelId: 'done' } },
      actions: [
        { type: 'notify', recipients: { userIds: [ALICE, ALICE], peopleColumnIds: ['owner'] }, message: '{item.name} is {column:status}' },
        { type: 'move_to_group', groupId: 'g-done' },
      ],
    });
    expect(config.timezone).toBe('UTC');
    expect(config.actions[0]).toEqual({
      type: 'notify',
      recipients: { userIds: [ALICE], peopleColumnIds: ['owner'] },
      message: '{item.name} is {column:status}',
    });
  });

  it('rejects unknown fields, columns, labels and groups', () => {
    rejects({ trigger: { type: 'item_created', config: {} }, actions: [{ type: 'archive_item', extra: 1 }] }, /Unrecognized key/);
    rejects({ trigger: { type: 'status_changed', config: { columnId: 'nope' } }, actions: [{ type: 'archive_item' }] }, /unknown column "nope"/);
    rejects({ trigger: { type: 'status_changed', config: { columnId: 'status', toLabelId: 'blocked' } }, actions: [{ type: 'archive_item' }] }, /unknown label "blocked"/);
    rejects({ trigger: { type: 'item_created', config: {} }, actions: [{ type: 'move_to_group', groupId: 'g-gone' }] }, /unknown group "g-gone"/);
    rejects({ trigger: { type: 'status_changed', config: { columnId: 'owner' } }, actions: [{ type: 'archive_item' }] }, /must be a status column/);
    rejects({ trigger: { type: 'nope', config: {} }, actions: [{ type: 'archive_item' }] }, /trigger/);
  });

  it('validates set_column values through the column-type registry', () => {
    const ok = validate({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'status', value: { labelId: 'working' } }] });
    expect(ok.actions[0]).toEqual({ type: 'set_column', columnId: 'status', value: { labelId: 'working' } });
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'status', value: { labelId: 'nah' } }] }, /Unknown status label/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'due', value: { date: '2026-02-31' } }] }, /not a real date/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'serial', value: {} }] }, /cannot be set/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'owner', value: { userIds: [STRANGER] } }] }, /not an active member/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'notes', value: null }] }, /value is required|value or dynamic/);
  });

  it('accepts dynamic values only on the right column types', () => {
    const ok = validate({
      trigger: { type: 'item_created' },
      actions: [
        { type: 'set_column', columnId: 'due', dynamic: { kind: 'today', offsetDays: 3 } },
        { type: 'set_column', columnId: 'owner', dynamic: { kind: 'trigger_user' }, mode: 'add' },
      ],
    });
    expect(ok.actions).toHaveLength(2);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'set_column', columnId: 'notes', dynamic: { kind: 'today' } }] }, /must be a date column/);
    rejects(
      { trigger: { type: 'recurring', config: { frequency: 'daily', time: '09:00' } }, actions: [{ type: 'create_item', groupId: 'g-todo', name: 'x' }, { type: 'set_column', columnId: 'owner', dynamic: { kind: 'trigger_user' } }] },
      /no "person who triggered"/,
    );
  });

  it('reuses the saved-view filter rules for conditions', () => {
    const ok = validate({
      trigger: { type: 'item_created' },
      conditions: { conjunction: 'and', rules: [{ id: 'c1', field: 'status', operator: 'is_any_of', value: ['done'] }] },
      actions: [{ type: 'archive_item' }],
    });
    expect(ok.conditions).toEqual({ conjunction: 'and', rules: [{ id: 'c1', field: 'status', operator: 'is_any_of', value: ['done'] }] });
    rejects(
      { trigger: { type: 'item_created' }, conditions: { rules: [{ id: 'c1', field: 'status', operator: 'gt', value: 1 }] }, actions: [{ type: 'archive_item' }] },
      /conditions:.*not valid for a choice field/,
    );
    rejects(
      { trigger: { type: 'item_created' }, conditions: { rules: [{ id: 'c1', field: 'gone', operator: 'is_empty' }] }, actions: [{ type: 'archive_item' }] },
      /unknown field "gone"/,
    );
  });

  it('orders actions sensibly', () => {
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'archive_item' }, { type: 'duplicate_item' }] }, /nothing can follow "archive_item"/);
    rejects({ trigger: { type: 'item_archived' }, actions: [{ type: 'set_column', columnId: 'notes', value: { text: 'x' } }] }, /archived item/);
    rejects({ trigger: { type: 'item_created' }, actions: [] }, /at least 1/);
  });

  it('requires recurring rules to create an item before acting on one', () => {
    const recurring = { type: 'recurring', config: { frequency: 'weekly', time: '09:00', weekdays: [5, 1, 1] } };
    const ok = validate({ trigger: recurring, actions: [{ type: 'create_item', groupId: 'g-todo', name: 'Weekly sync' }, { type: 'assign_creator', columnId: 'owner' }] });
    expect(ok.trigger).toEqual({ type: 'recurring', config: { frequency: 'weekly', time: '09:00', weekdays: [1, 5] } });
    rejects({ trigger: recurring, actions: [{ type: 'archive_item' }] }, /needs an item/);
    rejects({ trigger: { type: 'recurring', config: { frequency: 'monthly', time: '09:00' } }, actions: [{ type: 'create_item', groupId: 'g-todo', name: 'x' }] }, /dayOfMonth/);
    rejects({ trigger: { type: 'recurring', config: { frequency: 'daily', time: '25:00' } }, actions: [{ type: 'create_item', groupId: 'g-todo', name: 'x' }] }, /HH:MM/);
    rejects(
      { trigger: recurring, conditions: { rules: [{ id: 'c', field: 'status', operator: 'is_empty' }] }, actions: [{ type: 'create_item', groupId: 'g-todo', name: 'x' }] },
      /cannot have conditions/,
    );
  });

  it('checks move-to-board targets, templates, recipients and the time zone', () => {
    expect(validate({ trigger: { type: 'item_created' }, actions: [{ type: 'move_to_board', boardId: OTHER_BOARD, groupId: 'g-other' }] }).actions).toHaveLength(1);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'move_to_board', boardId: OTHER_BOARD, groupId: 'g-x' }] }, /unknown group/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'move_to_board', boardId: STRANGER, groupId: 'g-x' }] }, /inaccessible board/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'notify', recipients: { userIds: [ALICE] }, message: 'Hi {column:ghost}' }] }, /unknown column "ghost"/);
    rejects({ trigger: { type: 'item_created' }, actions: [{ type: 'notify', recipients: {}, message: 'Hi' }] }, /at least one recipient/);
    rejects({ trigger: { type: 'item_created' }, timezone: 'Atlantis/Capital', actions: [{ type: 'archive_item' }] }, /unknown time zone/);
  });

  it('scopes subitem triggers to subitem columns', () => {
    expect(validate({ trigger: { type: 'subitem_created' }, actions: [{ type: 'set_column', columnId: 'sub_status', value: { labelId: 'done' } }] }).actions).toHaveLength(1);
    rejects({ trigger: { type: 'subitem_created' }, actions: [{ type: 'set_column', columnId: 'status', value: { labelId: 'done' } }] }, /belongs to the board's items/);
    rejects({ trigger: { type: 'subitem_created' }, actions: [{ type: 'create_subitem', name: 'x' }] }, /subitems cannot have subitems/);
  });

  it('normalises "changes to" trigger values (and null = cleared)', () => {
    const checked = validate({ trigger: { type: 'column_changed', config: { columnId: 'done_box', value: { checked: true } } }, actions: [{ type: 'archive_item' }] });
    expect(checked.trigger).toEqual({ type: 'column_changed', config: { columnId: 'done_box', value: { checked: true } } });
    const cleared = validate({ trigger: { type: 'column_changed', config: { columnId: 'notes', value: null } }, actions: [{ type: 'archive_item' }] });
    expect(cleared.trigger).toEqual({ type: 'column_changed', config: { columnId: 'notes', value: null } });
    const any = validate({ trigger: { type: 'column_changed', config: { columnId: 'notes' } }, actions: [{ type: 'archive_item' }] });
    expect('value' in any.trigger.config).toBe(false);
  });

  it('turns a deleted column into a revalidation error (the rule gets disabled)', () => {
    const raw = { trigger: { type: 'status_changed', config: { columnId: 'status', toLabelId: 'done' } }, actions: [{ type: 'archive_item' }] };
    expect(() => validate(raw)).not.toThrow();
    const without: BoardShape = { ...shape, columns: shape.columns.filter((c) => c.id !== 'status') };
    expect(() => validateRuleConfig(parseRuleInput(raw), without)).toThrow(/unknown column "status"/);
  });
});

describe('recipes', () => {
  const params: Record<string, unknown> = {
    status: 'status',
    label: 'done',
    from: 'working',
    to: 'done',
    people: [ALICE],
    peopleColumn: 'owner',
    date: 'due',
    group: 'g-done',
    target: { boardId: OTHER_BOARD, groupId: 'g-other' },
    days: 2,
    time: '08:30',
    frequency: 'weekly',
    weekdays: [1],
    name: 'Standup {board.name}',
    column: 'notes',
    checkbox: 'done_box',
  };

  it('lists about twenty recipes with fields for every blank', () => {
    expect(RECIPES.length).toBeGreaterThanOrEqual(20);
    for (const recipe of RECIPES) {
      for (const blank of recipe.sentence.matchAll(/\{(\w+)\}/g)) {
        expect(recipe.fields.some((f) => f.key === blank[1]), `${recipe.key}: {${blank[1]}}`).toBe(true);
      }
    }
    expect(new Set(RECIPES.map((r) => r.key)).size).toBe(RECIPES.length);
  });

  it.each(RECIPES.map((r) => r.key))('instantiates %s into a valid rule', (key) => {
    const built = buildFromRecipe(key, params);
    expect(built.recipeKey).toBe(key);
    expect(() => validateRuleConfig(parseRuleInput(built), shape)).not.toThrow();
  });

  it('points {column:<field>} markers in text answers at the chosen column', () => {
    const built = buildFromRecipe('status_change_notify', { status: 'status', label: 'done', people: [ALICE], message: 'Now {column:<status>}' });
    expect((built.actions[0] as { message: string }).message).toBe('Now {column:status}');
  });

  it('reports missing parameters', () => {
    expect(() => buildFromRecipe('status_change_move_group', { status: 'status' })).toThrow(/"label" is required/);
    expect(() => buildFromRecipe('nope', {})).toThrow(/unknown recipe/);
  });
});
