import { describe, expect, it } from 'vitest';
import type { DomainEvent } from '../events/event-types';
import { addedUserIds, causationDepth, cellMatches, isLoop, MAX_CAUSATION_DEPTH, matchesTrigger, withinRateLimit } from './automation-logic';
import { placeholdersIn, renderTemplate } from './automation-template';

type Ev = Pick<DomainEvent, 'type' | 'itemId' | 'payload'>;
const cell = (columnId: string, previous: unknown, value: unknown, columnType = 'status'): Ev =>
  ({ type: 'cell.changed', itemId: 'i1', payload: { itemId: 'i1', columnId, columnType, previous, value, version: 2 } }) as Ev;

describe('loop protection', () => {
  it('reads the causation depth from via, defaulting to 0 for people', () => {
    expect(causationDepth({ payload: { itemId: 'x' } } as never)).toBe(0);
    expect(causationDepth({ payload: { via: { automationId: 'a', depth: 2 } } } as never)).toBe(2);
    expect(causationDepth({ payload: { via: { depth: 'lots' } } } as never)).toBe(0);
  });

  it('stops a chain at depth 3: person → A (1) → B (2) → A (3) → B stops', () => {
    expect(MAX_CAUSATION_DEPTH).toBe(3);
    expect([0, 1, 2].map((d) => isLoop(d))).toEqual([false, false, false]);
    expect(isLoop(3)).toBe(true);
    expect(isLoop(7)).toBe(true);
  });

  it('rate-limits per board', () => {
    expect(withinRateLimit(0, 120)).toBe(true);
    expect(withinRateLimit(119, 120)).toBe(true);
    expect(withinRateLimit(120, 120)).toBe(false);
  });
});

describe('trigger matching', () => {
  it('status changes, from/to', () => {
    const t = { type: 'status_changed' as const, config: { columnId: 'status', fromLabelId: 'working', toLabelId: 'done' } };
    expect(matchesTrigger(t, cell('status', { labelId: 'working' }, { labelId: 'done' }))).toBe(true);
    expect(matchesTrigger(t, cell('status', { labelId: 'stuck' }, { labelId: 'done' }))).toBe(false);
    expect(matchesTrigger(t, cell('other', { labelId: 'working' }, { labelId: 'done' }))).toBe(false);
    const anyToDone = { type: 'status_changed' as const, config: { columnId: 'status', toLabelId: 'done' } };
    expect(matchesTrigger(anyToDone, cell('status', null, { labelId: 'done' }))).toBe(true);
    expect(matchesTrigger(anyToDone, cell('status', { labelId: 'done' }, { labelId: 'done' }))).toBe(false);
  });

  it('column changes: any change ignores rewrites of the same value; "to" fires on entering the value', () => {
    const any = { type: 'column_changed' as const, config: { columnId: 'notes' } };
    expect(matchesTrigger(any, cell('notes', { text: 'a' }, { text: 'b' }, 'text'))).toBe(true);
    expect(matchesTrigger(any, cell('notes', { text: 'a' }, { text: 'a' }, 'text'))).toBe(false);
    const checked = { type: 'column_changed' as const, config: { columnId: 'box', value: { checked: true } } };
    expect(matchesTrigger(checked, cell('box', null, { checked: true }, 'checkbox'))).toBe(true);
    expect(matchesTrigger(checked, cell('box', { checked: true }, null, 'checkbox'))).toBe(false);
    const cleared = { type: 'column_changed' as const, config: { columnId: 'notes', value: null } };
    expect(matchesTrigger(cleared, cell('notes', { text: 'a' }, null, 'text'))).toBe(true);
  });

  it('person assigned fires only for newly added people', () => {
    const t = { type: 'person_assigned' as const, config: { columnId: 'owner' } };
    expect(matchesTrigger(t, cell('owner', { userIds: ['a'] }, { userIds: ['a', 'b'] }, 'people'))).toBe(true);
    expect(matchesTrigger(t, cell('owner', { userIds: ['a', 'b'] }, { userIds: ['a'] }, 'people'))).toBe(false);
    const specific = { type: 'person_assigned' as const, config: { columnId: 'owner', userId: 'c' } };
    expect(matchesTrigger(specific, cell('owner', null, { userIds: ['b'] }, 'people'))).toBe(false);
    expect(addedUserIds({ userIds: ['a'] }, { userIds: ['a', 'c'] })).toEqual(['c']);
  });

  it('item created vs subitem created vs restored', () => {
    const created = (parentItemId: string | null, source?: string): Ev =>
      ({ type: 'item.created', itemId: 'i', payload: { groupId: 'g', item: { id: 'i', parentItemId }, ...(source ? { source } : {}) } }) as unknown as Ev;
    expect(matchesTrigger({ type: 'item_created', config: {} }, created(null))).toBe(true);
    expect(matchesTrigger({ type: 'item_created', config: {} }, created('p'))).toBe(false);
    expect(matchesTrigger({ type: 'subitem_created', config: {} }, created('p'))).toBe(true);
    expect(matchesTrigger({ type: 'item_created', config: {} }, created(null, 'restored'))).toBe(false);
  });

  it('moves, archives and updates', () => {
    const moved = (groupId: string, fromGroupId: string): Ev => ({ type: 'item.moved', itemId: 'i', payload: { itemId: 'i', groupId, fromGroupId } }) as Ev;
    expect(matchesTrigger({ type: 'item_moved_to_group', config: { groupId: 'g2' } }, moved('g2', 'g1'))).toBe(true);
    expect(matchesTrigger({ type: 'item_moved_to_group', config: {} }, moved('g1', 'g1'))).toBe(false);
    const deleted = (reason: string): Ev => ({ type: 'item.deleted', itemId: 'i', payload: { itemId: 'i', reason } }) as Ev;
    expect(matchesTrigger({ type: 'item_archived', config: {} }, deleted('archived'))).toBe(true);
    expect(matchesTrigger({ type: 'item_archived', config: {} }, deleted('trashed'))).toBe(false);
    const update = (itemId: string | null): Ev => ({ type: 'update.created', itemId, payload: { updateId: 'u', itemId } }) as unknown as Ev;
    expect(matchesTrigger({ type: 'update_posted', config: {} }, update('i'))).toBe(true);
    expect(matchesTrigger({ type: 'update_posted', config: {} }, update(null))).toBe(false);
  });

  it('cell matching by type', () => {
    expect(cellMatches('people', { userIds: ['a', 'b'] }, { userIds: ['b'] })).toBe(true);
    expect(cellMatches('dropdown', { optionIds: ['x'] }, { optionIds: ['x', 'y'] })).toBe(false);
    expect(cellMatches('number', { number: 3 }, { number: 3 })).toBe(true);
    expect(cellMatches('date', { date: '2026-01-01', time: '10:00' }, { time: '10:00', date: '2026-01-01' })).toBe(true);
  });
});

describe('templates', () => {
  const columns = [
    { id: 'status', type: 'status', title: 'Status', position: 1, settings: { labels: [{ id: 'done', label: 'Done' }] } },
    { id: 'owner', type: 'people', title: 'Owner', position: 2, settings: {} },
    { id: 'due', type: 'date', title: 'Due', position: 3, settings: {} },
  ];

  it('renders item, board, group, columns and the triggering user', () => {
    const text = renderTemplate('{user.name}: “{item.name}” ({item.id}) on {board.name}/{group.name} is {column:status}, owned by {column:owner}, due {column:due}', {
      item: { name: 'Launch', serial: 7, values: { status: { labelId: 'done' }, owner: { userIds: ['u1', 'u2'] }, due: { date: '2026-05-01' } } },
      groupName: 'Q2',
      boardName: 'Roadmap',
      columns,
      memberNames: { u1: 'Ada', u2: 'Grace', u3: 'Linus' },
      triggerUserId: 'u3',
    });
    expect(text).toBe('Linus: “Launch” (#7) on Roadmap/Q2 is Done, owned by Ada; Grace, due 2026-05-01');
  });

  it('leaves unknown placeholders and empties missing values', () => {
    const text = renderTemplate('{item.name} {nope} {column:status} {update.text}', { item: { name: 'X', values: {} }, boardName: 'B', columns, memberNames: {} });
    expect(text).toBe('X {nope}');
  });

  it('caps the length', () => {
    expect(renderTemplate('{item.name}', { item: { name: 'a'.repeat(50), values: {} }, boardName: '', columns, memberNames: {} }, 10)).toHaveLength(10);
  });

  it('lists placeholders for validation', () => {
    expect(placeholdersIn('{item.name} {column:abc-1} {board.name}').map((p) => (p.kind === 'column' ? p.columnId : p.kind))).toEqual([
      'item.name',
      'abc-1',
      'board.name',
    ]);
  });
});
