import { describe, expect, it } from 'vitest';
import type { CrossBoardItem } from '../query/item-query.service';
import { computeWidget, parseWidgets, type Widget, type WidgetInputs } from './widgets';

const A = '00000000-0000-4000-8000-00000000000a';
const B = '00000000-0000-4000-8000-00000000000b';
const HIDDEN = '00000000-0000-4000-8000-00000000000c';
const COL = '00000000-0000-4000-8000-0000000000c1';
const COL2 = '00000000-0000-4000-8000-0000000000c2';

const done = { id: 'x', label: 'Done', color: 'green', isDone: true };
const item = (id: string, boardId: string, over: Partial<CrossBoardItem> = {}): CrossBoardItem => ({
  id, name: id, boardId, boardName: boardId === A ? 'Alpha' : 'Beta', boardType: 'main', workspaceId: 'w', workspaceName: 'W',
  groupId: 'g', groupTitle: 'Backlog', groupColor: 'blue', parentItemId: null, isSubitem: false, date: null, status: null,
  assigneeIds: [], createdAt: '', updatedAt: '', computed: {}, ...over,
});

const input: WidgetInputs = {
  visibleBoardIds: new Set([A, B]),
  today: '2026-06-10',
  names: new Map([['u1', 'Abeba'], ['u2', 'Dawit']]),
  totals: new Map([
    [COL, { boardId: A, sum: 30, count: 2 }],
    [COL2, { boardId: B, sum: 10, count: 2 }],
  ]),
  items: [
    item('late', A, { date: '2026-06-09', status: { id: '1', label: 'Working', color: 'amber', isDone: false }, assigneeIds: ['u1', 'u2'] }),
    item('late-done', A, { date: '2026-06-01', status: done, assigneeIds: ['u1'] }),
    item('soon', B, { date: '2026-06-12', status: { id: '9', label: 'working ', color: 'red', isDone: false } }),
    item('today', B, { date: '2026-06-10' }),
  ],
};
const widget = (over: Partial<Widget>): Widget => ({ id: 'w', type: 'number', title: '', boardIds: [A, B], size: 'half', ...over });
const compute = (over: Partial<Widget>) => computeWidget(widget(over), input);

describe('computeWidget', () => {
  it('counts, done and overdue (a finished item is never overdue, today is not late)', () => {
    expect(compute({ metric: 'count' }).value).toBe(4);
    expect(compute({ metric: 'done' })).toMatchObject({ value: 1, total: 4 });
    expect(compute({ metric: 'overdue' }).value).toBe(1);
  });

  it('adds columns up across boards and averages over cells, not boards', () => {
    expect(compute({ metric: 'sum', columnIds: [COL, COL2, COL] }).value).toBe(40);
    expect(compute({ metric: 'average', columnIds: [COL, COL2] }).value).toBe(10);
    expect(compute({ metric: 'sum', columnIds: [COL, COL2], boardIds: [A] }).value).toBe(30);
    expect(compute({ metric: 'average', columnIds: [HIDDEN] }).value).toBe(0);
  });

  it('merges same-named statuses across boards and keeps the none bucket last', () => {
    expect(compute({ type: 'battery' }).slices).toEqual([
      { key: 'working', label: 'Working', color: 'amber', count: 2 },
      { key: 'done', label: 'Done', color: 'green', count: 1 },
      { key: null, label: null, color: null, count: 1 },
    ]);
  });

  it('counts an item once per assignee, plus unassigned', () => {
    const slices = compute({ type: 'chart', groupBy: 'person' }).slices!;
    expect(slices.map((s) => [s.label, s.count])).toEqual([['Abeba', 2], ['Dawit', 1], [null, 2]]);
  });

  it('lists what is coming up, soonest first, from today', () => {
    expect(compute({ type: 'upcoming' }).items!.map((i) => i.itemId)).toEqual(['today', 'soon']);
  });

  it('leaves out boards the viewer cannot see and says how many', () => {
    expect(compute({ metric: 'count', boardIds: [A, HIDDEN] })).toMatchObject({ value: 2, unavailableBoards: 1 });
  });
});

describe('parseWidgets', () => {
  const valid = { id: 'w1', type: 'number', metric: 'count', boardIds: [A] };
  it('fills defaults and strips unknown keys', () => {
    expect(parseWidgets([{ ...valid, extra: 1 }])).toEqual([{ ...valid, title: '', size: 'half' }]);
  });
  it.each([
    [{ ...valid, metric: undefined }],
    [{ ...valid, metric: 'sum' }],
    [{ ...valid, type: 'chart' }],
    [{ ...valid, boardIds: [] }],
    [{ ...valid, boardIds: ['nope'] }],
  ])('rejects %j', (bad) => expect(() => parseWidgets([bad])).toThrow(/Invalid widgets/));
  it('rejects duplicate ids', () => expect(() => parseWidgets([valid, valid])).toThrow(/unique/));
});
