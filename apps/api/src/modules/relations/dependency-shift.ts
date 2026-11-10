/**
 * Dependency scheduling — pure. Items are linked by `blocks` links (blocker →
 * dependent); each item may have a span on the dependency column's date
 * column (a date is a one-day span, a timeline its from/to).
 *
 * Rule (finish-to-start): a dependent may not start before its blocker ends —
 * `dependent.start >= blocker.end` (starting on the day the blocker ends is
 * allowed).
 *
 * Strict mode: when an item's span moves, every dependent downstream shifts
 * by the same number of days so the gap is kept, but never so far back that
 * it would start before any of its blockers end. Durations are preserved.
 */

export interface Span {
  /** `YYYY-MM-DD` */
  start: string;
  /** `YYYY-MM-DD`, >= start */
  end: string;
}

export interface ShiftedItem {
  itemId: string;
  from: Span;
  to: Span;
  /** Days moved (negative = earlier). */
  days: number;
}

const DAY_MS = 86_400_000;

function toDay(iso: string): number {
  const [y, m, d] = iso.split('-').map(Number);
  return Math.round(Date.UTC(y, m - 1, d) / DAY_MS);
}

function fromDay(day: number): string {
  return new Date(day * DAY_MS).toISOString().slice(0, 10);
}

/** `iso` moved by `days` calendar days (no DST involved: UTC day arithmetic). */
export function addDaysIso(iso: string, days: number): string {
  return fromDay(toDay(iso) + days);
}

export function daysBetween(fromIso: string, toIso: string): number {
  return toDay(toIso) - toDay(fromIso);
}

export function shiftSpan(span: Span, days: number): Span {
  return { start: addDaysIso(span.start, days), end: addDaysIso(span.end, days) };
}

/** The span a date or timeline cell describes; null when empty or of another shape. */
export function spanOfCell(columnType: string, value: unknown): Span | null {
  const cell = typeof value === 'object' && value !== null ? (value as Record<string, unknown>) : null;
  if (!cell) return null;
  if (columnType === 'date' && typeof cell.date === 'string') return { start: cell.date, end: cell.date };
  if (columnType === 'timeline' && typeof cell.from === 'string' && typeof cell.to === 'string') {
    return { start: cell.from, end: cell.to };
  }
  return null;
}

/** The cell value after moving its span by `days`; keeps a date's time. */
export function shiftCell(columnType: string, value: Record<string, unknown>, days: number): Record<string, unknown> {
  if (columnType === 'date') return { ...value, date: addDaysIso(value.date as string, days) };
  return { ...value, from: addDaysIso(value.from as string, days), to: addDaysIso(value.to as string, days) };
}

/** Blockers of `span` (by id) whose end is after its start. */
export function conflictingBlockers(span: Span | null, blockerIds: string[], spans: Map<string, Span | null>): string[] {
  if (!span) return [];
  return blockerIds.filter((id) => {
    const blocker = spans.get(id);
    return !!blocker && blocker.end > span.start;
  });
}

export interface ShiftInput {
  /** The item whose span changed. */
  changedId: string;
  before: Span | null;
  after: Span | null;
  /** Current spans of every item that might be affected (the changed item's old span is ignored). */
  spans: Map<string, Span | null>;
  /** dependent → its blockers. */
  blockersOf: Map<string, string[]>;
}

/**
 * Plans the strict-mode cascade after `changedId` moved from `before` to
 * `after`. Returns the dependents to move, in an order where every blocker is
 * moved before its dependents. Assumes the blocks graph is acyclic (enforced
 * when links are created); a cycle is cut rather than looped.
 */
export function planDependencyShift(input: ShiftInput): ShiftedItem[] {
  const dependentsOf = new Map<string, string[]>();
  for (const [dependent, blockers] of input.blockersOf) {
    for (const blocker of blockers) {
      const list = dependentsOf.get(blocker) ?? [];
      list.push(dependent);
      dependentsOf.set(blocker, list);
    }
  }

  // Everything downstream of the changed item.
  const reachable = new Set<string>();
  const stack = [...(dependentsOf.get(input.changedId) ?? [])];
  while (stack.length) {
    const id = stack.pop()!;
    if (reachable.has(id) || id === input.changedId) continue;
    reachable.add(id);
    stack.push(...(dependentsOf.get(id) ?? []));
  }
  if (reachable.size === 0) return [];

  // Kahn's algorithm over the reachable subgraph.
  const indegree = new Map<string, number>();
  for (const id of reachable) {
    indegree.set(id, (input.blockersOf.get(id) ?? []).filter((b) => reachable.has(b)).length);
  }
  const queue = [...reachable].filter((id) => indegree.get(id) === 0).sort();
  const order: string[] = [];
  while (queue.length) {
    const id = queue.shift()!;
    order.push(id);
    for (const dep of dependentsOf.get(id) ?? []) {
      if (!reachable.has(dep)) continue;
      const left = indegree.get(dep)! - 1;
      indegree.set(dep, left);
      if (left === 0) queue.push(dep);
    }
  }

  const current = new Map(input.spans);
  current.set(input.changedId, input.after);
  const moved = new Map<string, number>();
  if (input.before && input.after) {
    const delta = daysBetween(input.before.end, input.after.end);
    if (delta !== 0) moved.set(input.changedId, delta);
  } else if (input.after) {
    moved.set(input.changedId, 0);
  }

  const out: ShiftedItem[] = [];
  for (const id of order) {
    const span = current.get(id);
    if (!span) continue;
    const blockers = input.blockersOf.get(id) ?? [];
    const movedDeltas = blockers.filter((b) => moved.has(b)).map((b) => moved.get(b)!);
    if (movedDeltas.length === 0) continue;

    const blockerEnds = blockers.map((b) => current.get(b)?.end).filter((e): e is string => !!e);
    const minStart = blockerEnds.length ? blockerEnds.reduce((m, e) => (e > m ? e : m)) : null;

    let days = Math.max(...movedDeltas);
    let start = addDaysIso(span.start, days);
    if (minStart && start < minStart) {
      start = minStart;
      days = daysBetween(span.start, start);
    }
    if (days === 0) continue;
    const to = shiftSpan(span, days);
    current.set(id, to);
    moved.set(id, days);
    out.push({ itemId: id, from: span, to, days });
  }
  return out;
}

/** Whether adding `blocker → dependent` closes a cycle, given dependent → blockers edges. */
export function wouldCreateCycle(blockerId: string, dependentId: string, blockersOf: Map<string, string[]>): boolean {
  if (blockerId === dependentId) return true;
  // A cycle exists if the dependent already (transitively) blocks the blocker.
  const seen = new Set<string>();
  const stack = [blockerId];
  while (stack.length) {
    const id = stack.pop()!;
    if (id === dependentId) return true;
    if (seen.has(id)) continue;
    seen.add(id);
    stack.push(...(blockersOf.get(id) ?? []));
  }
  return false;
}
