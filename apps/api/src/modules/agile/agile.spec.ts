import { describe, expect, it } from 'vitest';
import { matchTypeByName, missingRequiredColumns, normalizeItemTypes } from './item-types';
import { needsRankRebalance, planRankMove, ranksBetween } from './rank';
import {
  daysBetween,
  distribution,
  flowTimes,
  groupDaysByPeriod,
  labelAt,
  percentile,
  sprintSeries,
  velocitySummary,
  type ItemTimeline,
  type ScopeEvent,
} from './reports';
import {
  allowedTransitions,
  doneLabelsOf,
  evaluateTransition,
  normalizeWorkflow,
  pruneWorkflow,
  type TransitionContext,
  type WorkflowConfig,
} from './workflow';

const LABELS = [
  { id: 'todo', label: 'To do' },
  { id: 'doing', label: 'In progress' },
  { id: 'review', label: 'In review' },
  { id: 'done', label: 'Done', isDone: true },
];
const COLUMNS = new Map([
  ['points', { type: 'number' }],
  ['owner', { type: 'people' }],
  ['notes', { type: 'text' }],
]);

const workflow: WorkflowConfig = normalizeWorkflow(
  {
    initialLabelIds: ['todo'],
    transitions: [
      { from: 'todo', to: ['doing'], conditions: { requiredColumnIds: ['points'] } },
      { from: 'doing', to: ['review'], conditions: { onlyAssignees: true, assigneeColumnId: 'owner' } },
      { from: 'review', to: ['done'], conditions: { onlyBoardOwners: true } },
      { from: 'review', to: ['doing'] },
      { from: '*', to: ['todo'] },
    ],
  },
  LABELS,
  COLUMNS,
);

function ctx(over: Partial<TransitionContext> = {}): TransitionContext {
  return {
    filledColumnIds: new Set(['points']),
    peopleByColumn: new Map([['owner', ['u1']]]),
    actorUserId: 'u1',
    actorIsBoardOwner: false,
    ...over,
  };
}

describe('workflow transitions', () => {
  it('normalizes defaults: done from labels, clearing off, enabled', () => {
    expect(workflow.doneLabelIds).toEqual(['done']);
    expect(workflow.allowClear).toBe(false);
    expect(workflow.enabled).toBe(true);
    expect(doneLabelsOf(workflow, LABELS)).toEqual(['done']);
    expect(doneLabelsOf(null, LABELS)).toEqual(['done']);
  });

  it('refuses unknown labels and columns', () => {
    expect(() => normalizeWorkflow({ transitions: [{ from: 'nope', to: ['done'] }] }, LABELS, COLUMNS)).toThrow(/unknown status label/);
    expect(() => normalizeWorkflow({ transitions: [{ from: 'todo', to: ['x'] }] }, LABELS, COLUMNS)).toThrow(/unknown status label/);
    expect(() =>
      normalizeWorkflow({ transitions: [{ from: 'todo', to: ['done'], conditions: { requiredColumnIds: ['zzz'] } }] }, LABELS, COLUMNS),
    ).toThrow(/unknown column/);
    expect(() =>
      normalizeWorkflow({ transitions: [{ from: 'todo', to: ['done'], conditions: { onlyAssignees: true, assigneeColumnId: 'notes' } }] }, LABELS, COLUMNS),
    ).toThrow(/People column/);
    expect(() => normalizeWorkflow({ initialLabelIds: ['x'], transitions: [] }, LABELS, COLUMNS)).toThrow();
  });

  it('allows listed transitions and refuses others', () => {
    expect(evaluateTransition(workflow, 'todo', 'doing', ctx()).allowed).toBe(true);
    const skip = evaluateTransition(workflow, 'todo', 'done', ctx());
    expect(skip).toEqual({ allowed: false, code: 'workflow_transition_not_allowed', failures: [] });
  });

  it('treats writing the same label as a no-op and "*" as any source', () => {
    expect(evaluateTransition(workflow, 'review', 'review', ctx()).allowed).toBe(true);
    expect(evaluateTransition(workflow, 'done', 'todo', ctx()).allowed).toBe(true);
    expect(evaluateTransition(workflow, 'doing', 'todo', ctx()).allowed).toBe(true);
  });

  it('enters only at initial labels from no status, and never clears unless allowed', () => {
    expect(evaluateTransition(workflow, null, 'todo', ctx()).allowed).toBe(true);
    expect(evaluateTransition(workflow, null, 'doing', ctx()).allowed).toBe(false);
    expect(evaluateTransition(workflow, 'todo', null, ctx()).code).toBe('workflow_transition_not_allowed');
    expect(evaluateTransition({ ...workflow, allowClear: true }, 'todo', null, ctx()).allowed).toBe(true);
    // No initial labels: any entry point is fine.
    expect(evaluateTransition({ ...workflow, initialLabelIds: [] }, null, 'review', ctx()).allowed).toBe(true);
  });

  it('reports failed conditions', () => {
    expect(evaluateTransition(workflow, 'todo', 'doing', ctx({ filledColumnIds: new Set() }))).toEqual({
      allowed: false,
      code: 'workflow_condition_failed',
      failures: [{ kind: 'required_columns', columnIds: ['points'] }],
    });
    expect(evaluateTransition(workflow, 'doing', 'review', ctx({ actorUserId: 'u2' })).failures).toEqual([{ kind: 'only_assignees' }]);
    expect(evaluateTransition(workflow, 'review', 'done', ctx()).failures).toEqual([{ kind: 'only_board_owners' }]);
    expect(evaluateTransition(workflow, 'review', 'done', ctx({ actorIsBoardOwner: true })).allowed).toBe(true);
  });

  it('automations skip actor conditions but not required columns', () => {
    const auto = ctx({ actorUserId: null, skipActorConditions: true, filledColumnIds: new Set() });
    expect(evaluateTransition(workflow, 'doing', 'review', auto).allowed).toBe(true);
    expect(evaluateTransition(workflow, 'review', 'done', auto).allowed).toBe(true);
    expect(evaluateTransition(workflow, 'todo', 'doing', auto).allowed).toBe(false);
  });

  it('passes when any matching rule passes', () => {
    const wf = normalizeWorkflow(
      {
        transitions: [
          { from: 'todo', to: ['doing'], conditions: { onlyBoardOwners: true } },
          { from: 'todo', to: ['*'], conditions: { requiredColumnIds: ['points'] } },
        ],
      },
      LABELS,
      COLUMNS,
    );
    expect(evaluateTransition(wf, 'todo', 'doing', ctx()).allowed).toBe(true);
    expect(evaluateTransition(wf, 'todo', 'doing', ctx({ filledColumnIds: new Set() })).failures).toHaveLength(1);
  });

  it('lists allowed and condition-blocked next labels', () => {
    expect(allowedTransitions(workflow, LABELS, 'review', ctx())).toEqual({
      allowed: ['todo', 'doing'],
      blocked: [{ labelId: 'done', failures: [{ kind: 'only_board_owners' }] }],
      canClear: false,
    });
    expect(allowedTransitions(null, LABELS, 'todo', ctx()).allowed).toEqual(['doing', 'review', 'done']);
    expect(allowedTransitions({ ...workflow, enabled: false }, LABELS, 'todo', ctx()).canClear).toBe(true);
  });

  it('prunes deleted labels', () => {
    const pruned = pruneWorkflow(workflow, LABELS.filter((l) => l.id !== 'review'));
    expect(pruned.transitions.some((r) => r.from === 'review' || r.to.includes('review'))).toBe(false);
    expect(pruned.transitions.find((r) => r.from === '*')).toBeDefined();
  });
});

describe('item types', () => {
  const ids = new Set(['points', 'priority']);
  it('normalizes and validates', () => {
    const types = normalizeItemTypes(
      [
        { id: 'bug', name: ' Bug ', icon: 'bug', color: 'red', requiredColumnIds: ['priority'] },
        { id: 'story', name: 'Story', icon: 'NOT VALID', color: 'chartreuse' },
      ],
      ids,
    );
    expect(types).toEqual([
      { id: 'bug', name: 'Bug', icon: 'bug', color: 'red', requiredColumnIds: ['priority'] },
      { id: 'story', name: 'Story', icon: 'task', color: 'grey', requiredColumnIds: [] },
    ]);
    expect(() => normalizeItemTypes([{ id: 'a', name: 'A' }, { id: 'a', name: 'B' }], ids)).toThrow(/unique/);
    expect(() => normalizeItemTypes([{ id: 'a', name: 'A', requiredColumnIds: ['nope'] }], ids)).toThrow(/unknown column/);
    expect(missingRequiredColumns(types[0], new Set(['points']))).toEqual(['priority']);
    expect(missingRequiredColumns(undefined, new Set())).toEqual([]);
    expect(matchTypeByName(types, [{ id: 'b2', name: 'bug', icon: 'bug', color: 'red', requiredColumnIds: [] }], 'bug')).toBe('b2');
  });
});

describe('backlog rank math', () => {
  const ordered = [
    { id: 'a', rank: 1 },
    { id: 'b', rank: 2 },
    { id: 'c', rank: 3 },
    { id: 'd', rank: 4 },
  ];

  it('spreads ranks evenly between neighbours', () => {
    expect(ranksBetween(1, 2, 1)).toEqual([1.5]);
    expect(ranksBetween(1, 2, 3)).toEqual([1.25, 1.5, 1.75]);
    expect(ranksBetween(null, 2, 1)).toEqual([1]);
    expect(ranksBetween(4, null, 2)).toEqual([5, 6]);
    expect(ranksBetween(null, null, 2)).toEqual([1, 2]);
  });

  it('places a block after, before, at the top and at the bottom', () => {
    expect(Object.fromEntries(planRankMove(ordered, ['d'], { afterId: 'a' }).updates)).toEqual({ d: 1.5 });
    expect(Object.fromEntries(planRankMove(ordered, ['a'], { beforeId: 'd' }).updates)).toEqual({ a: 3.5 });
    expect(Object.fromEntries(planRankMove(ordered, ['c', 'd'], { afterId: null }).updates)).toEqual({ c: 1 / 3, d: 2 / 3 });
    expect(Object.fromEntries(planRankMove(ordered, ['a'], {}).updates)).toEqual({ a: 5 });
  });

  it('keeps the moved block order and the rest of the ranking', () => {
    const { updates } = planRankMove(ordered, ['d', 'a'], { afterId: 'b' });
    const ranks = new Map(ordered.map((r) => [r.id, updates.get(r.id) ?? r.rank]));
    expect([...ranks.entries()].sort((x, y) => x[1] - y[1]).map(([id]) => id)).toEqual(['b', 'd', 'a', 'c']);
  });

  it('renumbers the board once the gap is exhausted', () => {
    const tight = [
      { id: 'a', rank: 1 },
      { id: 'b', rank: 1 + 1e-7 },
      { id: 'c', rank: 2 },
    ];
    expect(needsRankRebalance(1, 1 + 1e-7, 1)).toBe(true);
    const plan = planRankMove(tight, ['c'], { afterId: 'a' });
    expect(plan.rebalanced).toBe(true);
    expect(Object.fromEntries(plan.updates)).toEqual({ a: 1, c: 2, b: 3 });
  });

  it('rejects unknown anchors', () => {
    expect(() => planRankMove(ordered, ['a'], { afterId: 'zzz' })).toThrow();
  });
});

// ------------------------------------------------------------------ reports

const T = (iso: string) => new Date(iso);
const DONE = new Set(['done']);

function timeline(itemId: string, createdAt: string, events: Array<[string, string | null, string | null]>, current: string | null = null): ItemTimeline {
  return { itemId, createdAt: T(createdAt), current, events: events.map(([at, from, to]) => ({ at: T(at), from, to })) };
}

describe('status timelines', () => {
  const t = timeline('i', '2026-01-01T00:00:00Z', [
    ['2026-01-02T10:00:00Z', 'todo', 'doing'],
    ['2026-01-03T10:00:00Z', 'doing', 'done'],
  ]);
  it('replays labels over time', () => {
    expect(labelAt(t, T('2026-01-01T12:00:00Z'))).toBe('todo');
    expect(labelAt(t, T('2026-01-02T10:00:00Z'))).toBe('doing');
    expect(labelAt(t, T('2026-01-05T00:00:00Z'))).toBe('done');
    expect(labelAt({ ...t, events: [], current: 'review' }, T('2026-01-01T00:00:00Z'))).toBe('review');
  });
  it('lists days inclusively', () => {
    expect(daysBetween('2026-01-30', '2026-02-02')).toEqual(['2026-01-30', '2026-01-31', '2026-02-01', '2026-02-02']);
  });
});

describe('sprint burndown / burnup', () => {
  // Sprint 1–5 Jan. A(3) and B(5) committed, C(2) added on the 2nd, B
  // removed on the 4th. A done on the 2nd, reopened on the 3rd, done again
  // on the 5th. C done on the 3rd. A's estimate goes 3 → 4 on the 3rd.
  const scope: ScopeEvent[] = [
    { itemId: 'A', kind: 'committed', points: 3, at: T('2026-01-01T09:00:00Z') },
    { itemId: 'B', kind: 'committed', points: 5, at: T('2026-01-01T09:00:00Z') },
    { itemId: 'C', kind: 'added', points: 2, at: T('2026-01-02T12:00:00Z') },
    { itemId: 'A', kind: 'estimate', points: 4, previousPoints: 3, at: T('2026-01-03T08:00:00Z') },
    { itemId: 'B', kind: 'removed', points: 5, at: T('2026-01-04T12:00:00Z') },
  ];
  const timelines = new Map([
    [
      'A',
      timeline('A', '2025-12-20T00:00:00Z', [
        ['2026-01-02T15:00:00Z', 'todo', 'done'],
        ['2026-01-03T09:00:00Z', 'done', 'doing'],
        ['2026-01-05T10:00:00Z', 'doing', 'done'],
      ]),
    ],
    ['B', timeline('B', '2025-12-20T00:00:00Z', [])],
    ['C', timeline('C', '2026-01-02T00:00:00Z', [['2026-01-03T16:00:00Z', 'todo', 'done']])],
  ]);
  const sprint = { startedAt: T('2026-01-01T09:00:00Z'), endDate: '2026-01-05', completedAt: T('2026-01-05T18:00:00Z') };

  it('computes daily points with scope changes and reopened items', () => {
    const s = sprintSeries({ sprint, scope, timelines, doneLabelIds: DONE, unit: 'points', now: T('2026-02-01T00:00:00Z') });
    expect(s.committed).toBe(8);
    expect(s.days.map((d) => [d.date, d.scope, d.completed, d.remaining, d.ideal])).toEqual([
      ['2026-01-01', 8, 0, 8, 8],
      ['2026-01-02', 10, 3, 7, 6],
      ['2026-01-03', 11, 2, 9, 4], // A reopened (and re-estimated to 4), C done
      ['2026-01-04', 6, 2, 4, 2], // B removed
      ['2026-01-05', 6, 6, 0, 0],
    ]);
    expect(s.scopeChanges).toEqual([
      { at: '2026-01-02T12:00:00.000Z', itemId: 'C', kind: 'added', delta: 2 },
      { at: '2026-01-03T08:00:00.000Z', itemId: 'A', kind: 'estimate', delta: 1 },
      { at: '2026-01-04T12:00:00.000Z', itemId: 'B', kind: 'removed', delta: -5 },
    ]);
    expect(s.added).toBe(2);
    expect(s.removed).toBe(5);
    expect(s.completedAtEnd).toBe(6);
    expect(s.completedItemIds.sort()).toEqual(['A', 'C']);
    expect(s.incompleteItemIds).toEqual([]);
  });

  it('counts items in count mode', () => {
    const s = sprintSeries({ sprint, scope, timelines, doneLabelIds: DONE, unit: 'count', now: T('2026-02-01T00:00:00Z') });
    expect(s.committed).toBe(2);
    expect(s.days.map((d) => d.remaining)).toEqual([2, 2, 2, 1, 0]);
    expect(s.scopeChanges.map((c) => c.delta)).toEqual([1, -1]);
  });

  it('stops measuring at now for an active sprint', () => {
    const s = sprintSeries({
      sprint: { ...sprint, completedAt: null },
      scope,
      timelines,
      doneLabelIds: DONE,
      unit: 'points',
      now: T('2026-01-03T12:00:00Z'),
    });
    expect(s.days.map((d) => d.remaining)).toEqual([8, 7, 11, null, null]);
    expect(s.days.at(-1)!.ideal).toBe(0);
    expect(s.incompleteItemIds.sort()).toEqual(['A', 'B', 'C']);
  });

  it('summarises velocity', () => {
    const v = velocitySummary([
      { sprintId: '1', name: 'S1', startedAt: null, completedAt: null, committed: 10, completed: 8 },
      { sprintId: '2', name: 'S2', startedAt: null, completedAt: null, committed: 12, completed: 13 },
    ]);
    expect(v.averageCompleted).toBe(10.5);
    expect(v.averageCommitted).toBe(11);
  });
});

describe('cycle and lead time', () => {
  const initial = new Set(['todo']);
  it('measures from first start and creation to the last completion', () => {
    const f = flowTimes(
      timeline('x', '2026-01-01T00:00:00Z', [
        [`2026-01-01T00:00:00Z`, null, 'todo'],
        ['2026-01-03T00:00:00Z', 'todo', 'doing'],
        ['2026-01-04T00:00:00Z', 'doing', 'done'],
        ['2026-01-05T00:00:00Z', 'done', 'doing'],
        ['2026-01-06T00:00:00Z', 'doing', 'done'],
      ]),
      initial,
      DONE,
    );
    expect(f.startedAt).toEqual(T('2026-01-03T00:00:00Z'));
    expect(f.doneAt).toEqual(T('2026-01-06T00:00:00Z'));
    expect(f.leadMs! / 86_400_000).toBe(5);
    expect(f.cycleMs! / 86_400_000).toBe(3);
  });

  it('has no times for unfinished or history-less items', () => {
    expect(flowTimes(timeline('x', '2026-01-01T00:00:00Z', [['2026-01-02T00:00:00Z', 'todo', 'doing']]), initial, DONE).doneAt).toBeNull();
    expect(flowTimes(timeline('x', '2026-01-01T00:00:00Z', [], 'done'), initial, DONE).leadMs).toBeNull();
  });

  it('computes interpolated percentiles', () => {
    const sorted = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
    expect(percentile(sorted, 50)).toBe(5.5);
    expect(percentile(sorted, 85)).toBeCloseTo(8.65);
    expect(percentile(sorted, 95)).toBeCloseTo(9.55);
    expect(percentile([], 50)).toBeNull();
    expect(percentile([7], 95)).toBe(7);
  });

  it('builds a distribution in days with a histogram', () => {
    const day = 86_400_000;
    const d = distribution([0.5 * day, 1.5 * day, 1.75 * day, 4 * day]);
    expect(d).toMatchObject({ count: 4, min: 0.5, max: 4, mean: 1.94, p50: 1.63 });
    expect(d.histogram).toEqual([
      { days: 0, count: 1 },
      { days: 1, count: 2 },
      { days: 4, count: 1 },
    ]);
  });
});

describe('groupDaysByPeriod (calendar-aware report roll-ups)', () => {
  const days = ['2024-07-07', '2024-07-08', '2024-09-10', '2024-09-11', '2024-10-10', '2024-10-11'].map((date, i) => ({ date, created: i + 1, resolved: 1 }));

  it('rolls up by EFY quarter and EC month for the Ethiopian calendar', () => {
    expect(groupDaysByPeriod(days, 'ethiopian', 'quarter')).toEqual([
      { key: 'EFY2016-Q4', label: '2016 EFY Q4', from: '2024-04-09', to: '2024-07-07', created: 1, resolved: 1 },
      { key: 'EFY2017-Q1', label: '2017 EFY Q1', from: '2024-07-08', to: '2024-10-10', created: 2 + 3 + 4 + 5, resolved: 4 },
      { key: 'EFY2017-Q2', label: '2017 EFY Q2', from: '2024-10-11', to: '2025-01-08', created: 6, resolved: 1 },
    ]);
    const months = groupDaysByPeriod(days, 'ethiopian', 'month');
    expect(months.map((m) => m.key)).toEqual(['EC2016-10', 'EC2016-11', 'EC2016-13', 'EC2017-01', 'EC2017-02']);
    expect(months[2]).toMatchObject({ label: 'Pagume 2016', from: '2024-09-06', to: '2024-09-10' });
  });

  it('rolls up by Gregorian month and quarter otherwise', () => {
    expect(groupDaysByPeriod(days, 'gregorian', 'quarter').map((q) => [q.key, q.from, q.to, q.created])).toEqual([
      ['2024-Q3', '2024-07-01', '2024-09-30', 1 + 2 + 3 + 4],
      ['2024-Q4', '2024-10-01', '2024-12-31', 5 + 6],
    ]);
    expect(groupDaysByPeriod(days, 'gregorian', 'month').map((m) => [m.key, m.to])).toEqual([
      ['2024-07', '2024-07-31'],
      ['2024-09', '2024-09-30'],
      ['2024-10', '2024-10-31'],
    ]);
  });
});
