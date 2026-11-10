import { describe, expect, it } from 'vitest';
import { applyView, displayValue, matchesRule, type QueryColumn } from '../boards/view-query';
import { computeValues, emptyRelationData, progressPercent } from './computed';
import {
  addDaysIso,
  conflictingBlockers,
  planDependencyShift,
  shiftCell,
  spanOfCell,
  wouldCreateCycle,
  type Span,
} from './dependency-shift';
import { aggregateMirror, mirrorKindOf, type MirrorSource } from './mirror';
import { remapRelationSettings } from './relations-transfer';

const STATUS_SETTINGS = {
  labels: [
    { id: 'w', label: 'Working', color: 'amber', isDone: false },
    { id: 'd', label: 'Done', color: 'green', isDone: true },
  ],
};
const num = (n: number | null): MirrorSource => ({ column: { type: 'number', settings: {} }, value: n === null ? null : { number: n } });
const status = (labelId: string | null): MirrorSource => ({ column: { type: 'status', settings: STATUS_SETTINGS }, value: labelId ? { labelId } : null });

describe('mirror aggregation', () => {
  it('maps column types to kinds', () => {
    expect(mirrorKindOf('rating')).toBe('number');
    expect(mirrorKindOf('timeline')).toBe('date');
    expect(mirrorKindOf('tags')).toBe('text');
    expect(mirrorKindOf('files')).toBeNull();
    expect(mirrorKindOf('formula')).toBeNull();
  });

  it.each([
    ['sum', 6],
    ['avg', 2],
    ['min', 1],
    ['max', 3],
    ['count', 3],
  ])('numbers: %s', (aggregation, expected) => {
    expect(aggregateMirror('number', aggregation, [num(1), num(2), num(3), num(null)])).toMatchObject({ number: expected, count: 3 });
  });

  it('numbers default to sum and ignore unknown aggregations', () => {
    expect(aggregateMirror('number', 'median', [num(1), num(2)])).toMatchObject({ aggregation: 'sum', number: 3 });
  });

  it('returns null when no linked item has a value', () => {
    expect(aggregateMirror('number', 'sum', [num(null)])).toBeNull();
    expect(aggregateMirror('status', 'list', [])).toBeNull();
  });

  it('status list keeps one entry per item', () => {
    const v = aggregateMirror('status', 'list', [status('d'), status('w'), status('d'), status(null)]);
    expect(v).toMatchObject({ display: 'Done, Working, Done' });
  });

  it('status battery counts labels and done', () => {
    const v = aggregateMirror('status', 'battery', [status('d'), status('w'), status('d')]);
    expect(v).toMatchObject({ done: 2, total: 3, display: '2/3 done' });
    expect(v && 'battery' in v ? v.battery.map((b) => b.count) : []).toEqual([2, 1]);
  });

  it('dates: earliest, latest, range over dates and timelines', () => {
    const sources: MirrorSource[] = [
      { column: { type: 'date', settings: {} }, value: { date: '2026-03-05' } },
      { column: { type: 'timeline', settings: {} }, value: { from: '2026-02-01', to: '2026-04-01' } },
    ];
    expect(aggregateMirror('date', 'earliest', sources)).toMatchObject({ from: '2026-02-01', to: '2026-02-01' });
    expect(aggregateMirror('date', 'latest', sources)).toMatchObject({ from: '2026-04-01' });
    expect(aggregateMirror('date', 'range', sources)).toMatchObject({ display: '2026-02-01 → 2026-04-01' });
  });

  it('people: union without duplicates', () => {
    const p = (ids: string[]): MirrorSource => ({ column: { type: 'people', settings: {} }, value: { userIds: ids } });
    expect(aggregateMirror('people', 'union', [p(['a', 'b']), p(['b', 'c'])])).toMatchObject({ userIds: ['a', 'b', 'c'], display: '3 people' });
  });

  it('text: joined, or counted; dropdown labels resolve', () => {
    const t = (text: string): MirrorSource => ({ column: { type: 'text', settings: {} }, value: { text } });
    const d: MirrorSource = { column: { type: 'dropdown', settings: { options: [{ id: 'o1', label: 'High' }] } }, value: { optionIds: ['o1'] } };
    expect(aggregateMirror('text', 'join', [t('a'), t(''), d])).toMatchObject({ text: 'a, High', count: 2 });
    expect(aggregateMirror('text', 'count', [t('a'), t('b')])).toMatchObject({ text: '2' });
  });

  it('ignores sources of another kind', () => {
    expect(aggregateMirror('number', 'sum', [num(2), status('d')])).toMatchObject({ number: 2 });
  });
});

describe('dependency shifting', () => {
  const span = (start: string, end: string): Span => ({ start, end });

  it('reads and shifts date and timeline cells', () => {
    expect(spanOfCell('date', { date: '2026-01-01', time: '10:00' })).toEqual(span('2026-01-01', '2026-01-01'));
    expect(spanOfCell('timeline', { from: '2026-01-01', to: '2026-01-05' })).toEqual(span('2026-01-01', '2026-01-05'));
    expect(spanOfCell('timeline', null)).toBeNull();
    expect(shiftCell('date', { date: '2026-01-31', time: '10:00' }, 1)).toEqual({ date: '2026-02-01', time: '10:00' });
    expect(shiftCell('timeline', { from: '2026-03-28', to: '2026-03-30' }, 2)).toEqual({ from: '2026-03-30', to: '2026-04-01' });
    expect(addDaysIso('2024-02-28', 1)).toBe('2024-02-29');
  });

  it('finds conflicting blockers (start before a blocker ends)', () => {
    const spans = new Map([
      ['a', span('2026-01-01', '2026-01-05')],
      ['b', span('2026-01-01', '2026-01-02')],
    ]);
    expect(conflictingBlockers(span('2026-01-03', '2026-01-04'), ['a', 'b'], spans)).toEqual(['a']);
    expect(conflictingBlockers(span('2026-01-05', '2026-01-06'), ['a'], spans)).toEqual([]);
  });

  it('shifts a chain by the same delta, keeping gaps', () => {
    const plan = planDependencyShift({
      changedId: 'a',
      before: span('2026-01-01', '2026-01-05'),
      after: span('2026-01-03', '2026-01-07'),
      spans: new Map([
        ['b', span('2026-01-08', '2026-01-10')],
        ['c', span('2026-01-12', '2026-01-12')],
      ]),
      blockersOf: new Map([
        ['b', ['a']],
        ['c', ['b']],
      ]),
    });
    expect(plan.map((p) => [p.itemId, p.to, p.days])).toEqual([
      ['b', span('2026-01-10', '2026-01-12'), 2],
      ['c', span('2026-01-14', '2026-01-14'), 2],
    ]);
  });

  it('moves dependents earlier too, but never before another blocker ends', () => {
    const plan = planDependencyShift({
      changedId: 'a',
      before: span('2026-01-01', '2026-01-10'),
      after: span('2026-01-01', '2026-01-05'),
      spans: new Map([
        ['x', span('2026-01-01', '2026-01-08')],
        ['b', span('2026-01-11', '2026-01-12')],
      ]),
      blockersOf: new Map([['b', ['a', 'x']]]),
    });
    expect(plan).toEqual([{ itemId: 'b', from: span('2026-01-11', '2026-01-12'), to: span('2026-01-08', '2026-01-09'), days: -3 }]);
  });

  it('pushes a violating dependent when a blocker gets its first date', () => {
    const plan = planDependencyShift({
      changedId: 'a',
      before: null,
      after: span('2026-01-01', '2026-01-10'),
      spans: new Map([['b', span('2026-01-05', '2026-01-06')]]),
      blockersOf: new Map([['b', ['a']]]),
    });
    expect(plan[0]).toMatchObject({ itemId: 'b', to: span('2026-01-10', '2026-01-11') });
  });

  it('skips dependents without dates and does nothing when the end did not move', () => {
    expect(
      planDependencyShift({
        changedId: 'a',
        before: span('2026-01-01', '2026-01-05'),
        after: span('2026-01-02', '2026-01-05'),
        spans: new Map([['b', span('2026-01-06', '2026-01-06')]]),
        blockersOf: new Map([['b', ['a']]]),
      }),
    ).toEqual([]);
    expect(
      planDependencyShift({
        changedId: 'a',
        before: span('2026-01-01', '2026-01-05'),
        after: span('2026-01-01', '2026-01-09'),
        spans: new Map([['b', null]]),
        blockersOf: new Map([['b', ['a']]]),
      }),
    ).toEqual([]);
  });

  it('handles diamonds: a dependent shifts once, by the largest delta', () => {
    const plan = planDependencyShift({
      changedId: 'a',
      before: span('2026-01-01', '2026-01-02'),
      after: span('2026-01-01', '2026-01-05'),
      spans: new Map([
        ['b', span('2026-01-03', '2026-01-03')],
        ['c', span('2026-01-03', '2026-01-04')],
        ['d', span('2026-01-06', '2026-01-06')],
      ]),
      blockersOf: new Map([
        ['b', ['a']],
        ['c', ['a']],
        ['d', ['b', 'c']],
      ]),
    });
    expect(plan.filter((p) => p.itemId === 'd')).toHaveLength(1);
    expect(plan.find((p) => p.itemId === 'd')!.days).toBe(3);
  });

  it('detects cycles', () => {
    const blockersOf = new Map([
      ['b', ['a']],
      ['c', ['b']],
    ]);
    expect(wouldCreateCycle('c', 'a', blockersOf)).toBe(true);
    expect(wouldCreateCycle('a', 'c', blockersOf)).toBe(false);
    expect(wouldCreateCycle('a', 'a', blockersOf)).toBe(true);
  });
});

describe('computed values', () => {
  const statusCol = { id: 's1', type: 'status', title: 'Status', settings: STATUS_SETTINGS };
  const statusCol2 = { id: 's2', type: 'status', title: 'QA', settings: STATUS_SETTINGS };

  it('progress weighs done status columns', () => {
    const progress = { id: 'p', type: 'progress', title: 'P', settings: { columns: [{ columnId: 's1', weight: 3 }, { columnId: 's2', weight: 1 }] } };
    const byId = new Map([statusCol, statusCol2, progress].map((c) => [c.id, c]));
    expect(progressPercent(progress, byId, { s1: { labelId: 'd' } })).toBe(75);
    expect(progressPercent(progress, byId, {})).toBe(0);
    expect(progressPercent({ ...progress, settings: { columns: [] } }, byId, {})).toBeNull();
  });

  it('connect values hide restricted items and formulas read computed columns', () => {
    const data = emptyRelationData();
    data.connect.set('i1', new Map([['c', ['x', 'y', 'gone']]]));
    data.linkedItems.set('x', { id: 'x', name: 'Visible', boardId: 'b2', visible: true });
    data.linkedItems.set('y', { id: 'y', name: 'Secret', boardId: 'b3', visible: false });
    const cols = [
      { id: 'c', type: 'connect_boards', title: 'Links', settings: { boardIds: ['b2', 'b3'] } },
      { id: 'f', type: 'formula', title: 'F', settings: { formula: 'LEN({c}) & "/" & {@name}', resultType: 'text' } },
    ];
    const out = computeValues(cols, { id: 'i1', name: 'Item', values: {} }, data, { now: new Date() });
    expect(out.c).toEqual({ itemIds: ['x'], items: [{ id: 'x', name: 'Visible', boardId: 'b2' }], restrictedCount: 1 });
    expect(out.f).toMatchObject({ type: 'text', value: '7/Item' });
  });

  it('mirror skips restricted items and columns the reader may not see', () => {
    const data = emptyRelationData();
    data.connect.set('i1', new Map([['c', ['x', 'y']]]));
    data.linkedItems.set('x', { id: 'x', name: 'X', boardId: 'b2', visible: true });
    data.linkedItems.set('y', { id: 'y', name: 'Y', boardId: 'b2', visible: false });
    data.linkedColumns.set('n', { id: 'n', type: 'number', settings: {}, boardId: 'b2' });
    data.linkedValues.set('x', { n: { number: 5 } });
    data.linkedValues.set('y', { n: { number: 100 } });
    const mirror = { id: 'm', type: 'mirror', title: 'M', settings: { connectColumnId: 'c', targets: { b2: 'n' }, resultKind: 'number', aggregation: 'sum' } };
    const cols = [{ id: 'c', type: 'connect_boards', title: 'L', settings: {} }, mirror];
    expect(computeValues(cols, { id: 'i1', name: 'I', values: {} }, data, { now: new Date() }).m).toMatchObject({ number: 5 });
    data.linkedColumns.clear(); // hidden target column
    expect(computeValues(cols, { id: 'i1', name: 'I', values: {} }, data, { now: new Date() }).m).toBeNull();
  });

  it('formula cycles become #CYCLE! instead of looping', () => {
    const cols = [
      { id: 'a', type: 'formula', title: 'A', settings: { formula: '{b} + 1' } },
      { id: 'b', type: 'formula', title: 'B', settings: { formula: '{a} + 1' } },
    ];
    const out = computeValues(cols, { id: 'i', name: 'I', values: {} }, emptyRelationData(), { now: new Date() });
    expect(out.a).toMatchObject({ type: 'error', error: { code: '#CYCLE!' } });
  });

  it('time tracking totals include running timers', () => {
    const data = emptyRelationData();
    const now = new Date('2026-11-01T10:00:00Z');
    data.time.set('i', new Map([['t', { completedSeconds: 60, entryCount: 2, running: [{ userId: 'u', startedAt: '2026-11-01T09:59:00Z' }] }]]));
    const out = computeValues([{ id: 't', type: 'time_tracking', title: 'T', settings: {} }], { id: 'i', name: 'I', values: {} }, data, { now });
    expect(out.t).toMatchObject({ totalSeconds: 120, completedSeconds: 60, entryCount: 2 });
  });
});

describe('view engine over relation columns', () => {
  const columns: QueryColumn[] = [
    { id: 'c', type: 'connect_boards', title: 'Links', settings: {}, position: 1 },
    { id: 'f', type: 'formula', title: 'F', settings: { resultType: 'number' }, position: 2 },
    { id: 'm', type: 'mirror', title: 'M', settings: { resultKind: 'date' }, position: 3 },
    { id: 't', type: 'time_tracking', title: 'T', settings: {}, position: 4 },
    { id: 'p', type: 'progress', title: 'P', settings: {}, position: 5 },
  ];
  const ctx = { userId: null, now: new Date('2026-11-01T12:00:00Z') };
  const item = (id: string, values: Record<string, unknown>) => ({ id, name: id, position: id.charCodeAt(0), values });
  const a = item('a', {
    c: { itemIds: ['x'], items: [{ id: 'x', name: 'Launch plan' }], restrictedCount: 0 },
    f: { type: 'number', value: 5, display: '5' },
    m: { kind: 'date', from: '2026-01-01', to: '2026-02-01', display: '' },
    t: { totalSeconds: 3700 },
    p: { percent: 50 },
  });
  const b = item('b', { c: { itemIds: [], items: [], restrictedCount: 1 }, f: { type: 'error', error: { code: '#DIV/0!' }, display: '#DIV/0!' } });

  it('connect: contains a name, empty counts restricted links as present', () => {
    expect(matchesRule(a, { field: 'c', operator: 'contains', value: 'launch' }, columns, ctx)).toBe(true);
    expect(matchesRule(b, { field: 'c', operator: 'contains', value: '' }, columns, ctx)).toBe(false);
    expect(matchesRule(b, { field: 'c', operator: 'is_not_empty' }, columns, ctx)).toBe(true);
    expect(matchesRule(b, { field: 'c', operator: 'not_contains', value: 'launch' }, columns, ctx)).toBe(true);
  });

  it('formula filters by result type; errors are empty', () => {
    expect(matchesRule(a, { field: 'f', operator: 'gt', value: 4 }, columns, ctx)).toBe(true);
    expect(matchesRule(b, { field: 'f', operator: 'is_empty' }, columns, ctx)).toBe(true);
  });

  it('mirror, time tracking and progress filter on their computed value', () => {
    expect(matchesRule(a, { field: 'm', operator: 'is_before', value: '2026-01-02' }, columns, ctx)).toBe(true);
    expect(matchesRule(a, { field: 't', operator: 'gte', value: 3600 }, columns, ctx)).toBe(true);
    expect(matchesRule(a, { field: 'p', operator: 'eq', value: 50 }, columns, ctx)).toBe(true);
  });

  it('sorts by computed values with empties last', () => {
    const [group] = applyView([{ id: 'g', title: 'G', position: 1, items: [b, a] }], { sort: [{ field: 'f', direction: 'desc' }] }, columns, ctx);
    expect(group.items.map((i) => i.id)).toEqual(['a', 'b']);
  });

  it('displays computed values in exports', () => {
    expect(displayValue(columns[0], a, ctx)).toBe('Launch plan');
    expect(displayValue(columns[0], b, ctx)).toBe('1 restricted');
    expect(displayValue(columns[3], a, ctx)).toBe('1:01:40');
    expect(displayValue(columns[4], a, ctx)).toBe('50%');
  });
});

describe('duplicate remapping', () => {
  const cols = new Map([
    ['old1', 'new1'],
    ['old2', 'new2'],
  ]);
  const boards = new Map([['B', 'B2']]);
  it('rewrites formula, progress, dependency and mirror ids; unpairs connect columns', () => {
    expect(remapRelationSettings('formula', { formula: '{old1} + {old2#start}' }, cols, boards)).toEqual({ formula: '{new1} + {new2#start}' });
    expect(remapRelationSettings('progress', { columns: [{ columnId: 'old1', weight: 2 }] }, cols, boards)).toEqual({ columns: [{ columnId: 'new1', weight: 2 }] });
    expect(remapRelationSettings('dependency', { mode: 'strict', dateColumnId: 'old2' }, cols, boards)).toEqual({ mode: 'strict', dateColumnId: 'new2' });
    expect(remapRelationSettings('mirror', { connectColumnId: 'old1', targets: { B: 'old2', X: 'x1' } }, cols, boards)).toEqual({
      connectColumnId: 'new1',
      targets: { B2: 'new2', X: 'x1' },
    });
    expect(remapRelationSettings('connect_boards', { boardIds: ['B', 'X'], pairedColumnId: 'p' }, cols, boards)).toEqual({ boardIds: ['B2', 'X'] });
  });
});
