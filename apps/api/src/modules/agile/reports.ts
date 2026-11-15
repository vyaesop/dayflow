/**
 * Report series, computed from status history and sprint scope changes.
 * Pure functions over plain data so every chart is unit-testable from fixed
 * fixtures; the services only load rows and call these.
 *
 * Days are UTC calendar days (`YYYY-MM-DD`); a day's value is measured at the
 * end of that day (or "now"/the sprint's completion if earlier).
 */

import { type CalendarSystem, type FiscalPeriod, ecMonthRange, efyQuarterRangeOf, fiscalPeriodOf, isoToJdn, jdnToIso } from '../../common/ethiopian-calendar';

const DAY_MS = 24 * 60 * 60 * 1000;

export interface StatusEvent {
  at: Date;
  from: string | null;
  to: string | null;
}

/** One item's status over time on one status column. Events ascending by `at`. */
export interface ItemTimeline {
  itemId: string;
  createdAt: Date;
  /** The current label — used when the item has no recorded history at all. */
  current: string | null;
  events: StatusEvent[];
}

/**
 * The item's label at `at`. Before the first recorded change it held that
 * change's `from`; with no history at all, its current label (seeded or
 * template items, whose status was never changed through a write).
 */
export function labelAt(timeline: ItemTimeline, at: Date): string | null {
  const { events } = timeline;
  if (events.length === 0) return timeline.current;
  let label: string | null = events[0].from;
  for (const e of events) {
    if (e.at.getTime() > at.getTime()) break;
    label = e.to;
  }
  return label;
}

export function dayKey(at: Date): string {
  return at.toISOString().slice(0, 10);
}

export function parseDay(day: string): Date {
  return new Date(`${day}T00:00:00.000Z`);
}

export function endOfDay(day: string): Date {
  return new Date(parseDay(day).getTime() + DAY_MS - 1);
}

/** Inclusive list of UTC days from `from` to `to`. */
export function daysBetween(from: string, to: string): string[] {
  const out: string[] = [];
  for (let t = parseDay(from).getTime(); t <= parseDay(to).getTime(); t += DAY_MS) out.push(dayKey(new Date(t)));
  return out;
}

// ------------------------------------------------------------------ sprints

export type ScopeKind = 'committed' | 'added' | 'removed' | 'estimate';

export interface ScopeEvent {
  itemId: string;
  kind: ScopeKind;
  /** Estimate after the change (null = unestimated, counts as 0 points). */
  points: number | null;
  previousPoints?: number | null;
  at: Date;
}

export type ReportUnit = 'points' | 'count';

export interface SprintWindow {
  /** When the sprint was started (the committed snapshot's time). */
  startedAt: Date;
  /** Planned end day `YYYY-MM-DD` (the ideal line reaches 0 there). */
  endDate: string;
  /** Set once the sprint is closed — measurements stop there. */
  completedAt?: Date | null;
}

export interface BurndownPoint {
  date: string;
  /** Total scope at the measurement time (points or items). Null for days not reached yet. */
  scope: number | null;
  completed: number | null;
  remaining: number | null;
  ideal: number;
}

export interface ScopeChangePoint {
  at: string;
  itemId: string;
  kind: Exclude<ScopeKind, 'committed'>;
  /** Signed effect on scope in the report's unit. */
  delta: number;
}

export interface SprintSeries {
  unit: ReportUnit;
  startDate: string;
  endDate: string;
  committed: number;
  /** Scope / completed / remaining at the end (completion, or now while active). */
  scopeAtEnd: number;
  completedAtEnd: number;
  remainingAtEnd: number;
  /** Items in scope at the end that were done (ids), and not done. */
  completedItemIds: string[];
  incompleteItemIds: string[];
  added: number;
  removed: number;
  days: BurndownPoint[];
  scopeChanges: ScopeChangePoint[];
}

interface ScopeState {
  inScope: boolean;
  points: number;
}

function weight(points: number | null | undefined, unit: ReportUnit): number {
  return unit === 'count' ? 1 : Math.max(0, points ?? 0);
}

function scopeAt(events: readonly ScopeEvent[], at: Date): Map<string, ScopeState> {
  const state = new Map<string, ScopeState>();
  for (const e of events) {
    if (e.at.getTime() > at.getTime()) break;
    const current = state.get(e.itemId);
    switch (e.kind) {
      case 'committed':
      case 'added':
        state.set(e.itemId, { inScope: true, points: e.points ?? 0 });
        break;
      case 'removed':
        state.set(e.itemId, { inScope: false, points: current?.points ?? e.points ?? 0 });
        break;
      case 'estimate':
        if (current) current.points = e.points ?? 0;
        else state.set(e.itemId, { inScope: false, points: e.points ?? 0 });
        break;
    }
  }
  return state;
}

function measure(
  scope: Map<string, ScopeState>,
  at: Date,
  timelines: ReadonlyMap<string, ItemTimeline>,
  done: ReadonlySet<string>,
  unit: ReportUnit,
) {
  let total = 0;
  let completed = 0;
  const completedIds: string[] = [];
  const incompleteIds: string[] = [];
  for (const [itemId, s] of scope) {
    if (!s.inScope) continue;
    const w = unit === 'count' ? 1 : Math.max(0, s.points);
    total += w;
    const timeline = timelines.get(itemId);
    const label = timeline ? labelAt(timeline, at) : null;
    if (label !== null && done.has(label)) {
      completed += w;
      completedIds.push(itemId);
    } else {
      incompleteIds.push(itemId);
    }
  }
  return { total, completed, completedIds, incompleteIds };
}

const round = (n: number) => Math.round(n * 100) / 100;

/**
 * Burndown + burnup for one sprint. Items reopened after done count as
 * remaining again from the moment they were reopened; scope added or removed
 * mid-sprint (and estimate changes) move the scope line and are listed.
 */
export function sprintSeries(input: {
  sprint: SprintWindow;
  scope: readonly ScopeEvent[];
  timelines: ReadonlyMap<string, ItemTimeline>;
  doneLabelIds: ReadonlySet<string>;
  unit: ReportUnit;
  now: Date;
}): SprintSeries {
  const { sprint, unit, doneLabelIds, timelines } = input;
  const events = [...input.scope].sort((a, b) => a.at.getTime() - b.at.getTime() || kindOrder(a.kind) - kindOrder(b.kind));
  const startDate = dayKey(sprint.startedAt);
  const cutoff = sprint.completedAt ?? input.now;
  const lastDay = [sprint.endDate, dayKey(cutoff)].sort().at(-1)!;
  const endDate = sprint.endDate < startDate ? startDate : sprint.endDate;

  const committedState = scopeAt(
    events.filter((e) => e.kind === 'committed'),
    new Date(8.64e15),
  );
  const committed = [...committedState.values()].reduce((sum, s) => sum + (s.inScope ? (unit === 'count' ? 1 : s.points) : 0), 0);

  const plannedDays = daysBetween(startDate, endDate);
  const idealFor = (day: string): number => {
    const index = plannedDays.indexOf(day);
    if (index === -1) return 0; // past the planned end
    if (plannedDays.length === 1) return 0;
    return round(committed * (1 - index / (plannedDays.length - 1)));
  };

  const days: BurndownPoint[] = daysBetween(startDate, lastDay).map((day) => {
    const dayEnd = endOfDay(day);
    if (parseDay(day).getTime() > cutoff.getTime()) {
      return { date: day, scope: null, completed: null, remaining: null, ideal: idealFor(day) };
    }
    const at = dayEnd.getTime() < cutoff.getTime() ? dayEnd : cutoff;
    const m = measure(scopeAt(events, at), at, timelines, doneLabelIds, unit);
    return { date: day, scope: round(m.total), completed: round(m.completed), remaining: round(m.total - m.completed), ideal: idealFor(day) };
  });

  const scopeChanges: ScopeChangePoint[] = [];
  let added = 0;
  let removed = 0;
  const running = new Map<string, ScopeState>();
  for (const e of events) {
    const current = running.get(e.itemId);
    if (e.kind === 'committed') {
      running.set(e.itemId, { inScope: true, points: e.points ?? 0 });
      continue;
    }
    if (e.at.getTime() > cutoff.getTime()) continue;
    if (e.kind === 'added') {
      const delta = weight(e.points, unit);
      running.set(e.itemId, { inScope: true, points: e.points ?? 0 });
      added += delta;
      scopeChanges.push({ at: e.at.toISOString(), itemId: e.itemId, kind: 'added', delta: round(delta) });
    } else if (e.kind === 'removed') {
      const delta = current ? weight(current.points, unit) : weight(e.points, unit);
      running.set(e.itemId, { inScope: false, points: current?.points ?? e.points ?? 0 });
      removed += delta;
      scopeChanges.push({ at: e.at.toISOString(), itemId: e.itemId, kind: 'removed', delta: -round(delta) });
    } else if (e.kind === 'estimate') {
      const before = current?.points ?? e.previousPoints ?? 0;
      if (current) current.points = e.points ?? 0;
      else running.set(e.itemId, { inScope: false, points: e.points ?? 0 });
      if (unit === 'points' && current?.inScope) {
        const delta = Math.max(0, e.points ?? 0) - Math.max(0, before);
        if (delta !== 0) scopeChanges.push({ at: e.at.toISOString(), itemId: e.itemId, kind: 'estimate', delta: round(delta) });
      }
    }
  }

  const final = measure(scopeAt(events, cutoff), cutoff, timelines, doneLabelIds, unit);
  return {
    unit,
    startDate,
    endDate,
    committed: round(committed),
    scopeAtEnd: round(final.total),
    completedAtEnd: round(final.completed),
    remainingAtEnd: round(final.total - final.completed),
    completedItemIds: final.completedIds,
    incompleteItemIds: final.incompleteIds,
    added: round(added),
    removed: round(removed),
    days,
    scopeChanges,
  };
}

/** Same-instant ordering: the snapshot first, then removals before additions. */
function kindOrder(kind: ScopeKind): number {
  return { committed: 0, removed: 1, added: 2, estimate: 3 }[kind];
}

export interface VelocityEntry {
  /** Fiscal period (EFY quarter, EC month) of the completion day — Ethiopian-calendar organisations only. */
  period?: FiscalPeriod;
  sprintId: string;
  name: string;
  startedAt: string | null;
  completedAt: string | null;
  committed: number;
  completed: number;
}

/** Velocity summary: per-sprint committed vs completed plus the average of completed. */
export function velocitySummary(entries: VelocityEntry[]): { sprints: VelocityEntry[]; averageCompleted: number; averageCommitted: number } {
  const avg = (xs: number[]) => (xs.length ? round(xs.reduce((a, b) => a + b, 0) / xs.length) : 0);
  return {
    sprints: entries,
    averageCompleted: avg(entries.map((e) => e.completed)),
    averageCommitted: avg(entries.map((e) => e.committed)),
  };
}

// ------------------------------------------------------- calendar periods

export interface PeriodBucket {
  /** `EC2017-01` / `2024-09` for months, `EFY2017-Q1` / `2024-Q3` for quarters. */
  key: string;
  label: string;
  /** Gregorian bounds of the whole period (it may extend past the report range). */
  from: string;
  to: string;
  created: number;
  resolved: number;
}

/**
 * Rolls a daily created/resolved series up into calendar months or fiscal
 * quarters. `ethiopian` → EC months (Pagume is its own month) and EFY
 * quarters; `gregorian` → Gregorian months and calendar quarters.
 */
export function groupDaysByPeriod(
  days: ReadonlyArray<{ date: string; created: number; resolved: number }>,
  calendar: CalendarSystem,
  grain: 'month' | 'quarter',
): PeriodBucket[] {
  const out = new Map<string, PeriodBucket>();
  for (const day of days) {
    const period = fiscalPeriodOf(day.date, calendar);
    const key = grain === 'month' ? period.monthKey : period.key;
    let bucket = out.get(key);
    if (!bucket) {
      const jdn = isoToJdn(day.date)!;
      let from: string;
      let to: string;
      if (calendar === 'ethiopian') {
        const r = grain === 'month' ? ecMonthRange(jdn) : efyQuarterRangeOf(jdn);
        from = jdnToIso(r.from);
        to = jdnToIso(r.to);
      } else {
        const [y, m] = day.date.split('-').map(Number);
        const firstMonth = grain === 'month' ? m : (period.quarter - 1) * 3 + 1;
        const span = grain === 'month' ? 1 : 3;
        from = `${String(y).padStart(4, '0')}-${String(firstMonth).padStart(2, '0')}-01`;
        const days = (Date.UTC(y, firstMonth - 1 + span, 1) - Date.UTC(y, firstMonth - 1, 1)) / DAY_MS;
        to = jdnToIso(isoToJdn(from)! + days - 1);
      }
      bucket = { key, label: grain === 'month' ? period.monthLabel : period.label, from, to, created: 0, resolved: 0 };
      out.set(key, bucket);
    }
    bucket.created += day.created;
    bucket.resolved += day.resolved;
  }
  return [...out.values()];
}

// --------------------------------------------------------- cycle/lead time

export interface FlowTimes {
  itemId: string;
  createdAt: Date;
  /** First move out of the initial labels (into a started or done label). */
  startedAt: Date | null;
  /** The last time the item entered a done label (it is done now). */
  doneAt: Date | null;
  leadMs: number | null;
  cycleMs: number | null;
}

/**
 * Lead time runs from creation to done, cycle time from the first move out
 * of an initial label (with no initial labels configured: the first status
 * set) to done. An item reopened and finished again is measured to its last
 * completion. Items not done now — or done without any recorded history —
 * have no times.
 */
export function flowTimes(
  timeline: ItemTimeline,
  initialLabelIds: ReadonlySet<string>,
  doneLabelIds: ReadonlySet<string>,
): FlowTimes {
  const events = timeline.events;
  const out: FlowTimes = { itemId: timeline.itemId, createdAt: timeline.createdAt, startedAt: null, doneAt: null, leadMs: null, cycleMs: null };
  if (events.length === 0) return out;
  const last = events[events.length - 1];
  if (last.to === null || !doneLabelIds.has(last.to)) return out;

  for (let i = events.length - 1; i >= 0; i--) {
    const e = events[i];
    if (e.to !== null && doneLabelIds.has(e.to) && (e.from === null || !doneLabelIds.has(e.from))) {
      out.doneAt = e.at;
      break;
    }
  }
  out.doneAt ??= last.at;
  const started = events.find((e) => e.to !== null && !initialLabelIds.has(e.to));
  out.startedAt = started?.at ?? null;
  out.leadMs = Math.max(0, out.doneAt.getTime() - timeline.createdAt.getTime());
  if (out.startedAt && out.startedAt.getTime() <= out.doneAt.getTime()) out.cycleMs = out.doneAt.getTime() - out.startedAt.getTime();
  return out;
}

/** Linear-interpolated percentile (like Postgres `percentile_cont`) of ascending values. */
export function percentile(sorted: readonly number[], p: number): number | null {
  if (sorted.length === 0) return null;
  if (sorted.length === 1) return sorted[0];
  const rank = (p / 100) * (sorted.length - 1);
  const lo = Math.floor(rank);
  const hi = Math.ceil(rank);
  return sorted[lo] + (sorted[hi] - sorted[lo]) * (rank - lo);
}

export interface Distribution {
  count: number;
  /** All in days (fractional, 2 decimals). */
  min: number | null;
  max: number | null;
  mean: number | null;
  p50: number | null;
  p75: number | null;
  p85: number | null;
  p95: number | null;
  /** Items per whole-day bucket: `{days: 0, count}` = done within the first day, … */
  histogram: Array<{ days: number; count: number }>;
}

export function distribution(valuesMs: readonly number[]): Distribution {
  const days = valuesMs.map((ms) => ms / DAY_MS).sort((a, b) => a - b);
  const r = (n: number | null) => (n === null ? null : round(n));
  const buckets = new Map<number, number>();
  for (const d of days) buckets.set(Math.floor(d), (buckets.get(Math.floor(d)) ?? 0) + 1);
  return {
    count: days.length,
    min: r(days[0] ?? null),
    max: r(days.at(-1) ?? null),
    mean: r(days.length ? days.reduce((a, b) => a + b, 0) / days.length : null),
    p50: r(percentile(days, 50)),
    p75: r(percentile(days, 75)),
    p85: r(percentile(days, 85)),
    p95: r(percentile(days, 95)),
    histogram: [...buckets.entries()].sort((a, b) => a[0] - b[0]).map(([d, count]) => ({ days: d, count })),
  };
}
