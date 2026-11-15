/**
 * Read-time values of link-backed and computed columns — pure.
 *
 * The board loader (`RelationsService.computeBoardValues`) gathers links,
 * linked items' cells and time entries in a few batched queries, then calls
 * `computeValues` once per item. Values land in `item.values[columnId]` like
 * stored cells, so every consumer (board payload, CSV export, the view
 * engine, a paged items endpoint) treats them uniformly.
 */
import { conflictingBlockers, spanOfCell, type Span } from './dependency-shift';
import {
  evaluateFormula,
  findFormulaCycle,
  floatingFromInstant,
  type FormulaValue,
  makeDate,
  NAME_REF,
  type PreparedFormula,
  prepareFormula,
  presentFormulaValue,
  type ResolvedRef,
} from './formula';
import { columnTypes } from '../columns/registry';
import { aggregateMirror, type MirrorKind, type MirrorSource, type MirrorValue } from './mirror';

/** Link-backed types (`storage: 'links'`): writes land in item_links. */
export const LINK_COLUMN_TYPES: ReadonlySet<string> = new Set(columnTypes.ids((d) => d.storage === 'links'));
/** Types whose values are produced here at read time (`storage: 'computed' | 'links'`). */
export const COMPUTED_COLUMN_TYPES: ReadonlySet<string> = new Set(
  columnTypes.ids((d) => d.storage === 'computed' || d.storage === 'links'),
);

export interface ComputeColumn {
  id: string;
  type: string;
  title: string;
  settings: unknown;
  scope?: string;
}

export interface ComputeItem {
  id: string;
  name: string;
  values: Record<string, unknown>;
  serial?: number;
  createdAt?: string;
  updatedAt?: string;
  autoNumber?: number;
}

export interface LinkedItemInfo {
  id: string;
  name: string;
  boardId: string;
  /** Whether the reader may see the item's board. */
  visible: boolean;
}

export interface TimeTotals {
  completedSeconds: number;
  entryCount: number;
  running: Array<{ userId: string; startedAt: string }>;
}

/** Everything the loader fetched for one board, keyed for O(1) lookups. */
export interface BoardRelationData {
  /** itemId → connect columnId → linked item ids (oldest link first). */
  connect: Map<string, Map<string, string[]>>;
  /** itemId → ids of same-board items that block it. */
  blockers: Map<string, string[]>;
  /** Live linked items (other boards included). */
  linkedItems: Map<string, LinkedItemInfo>;
  /** Linked item id → its stored cells (only mirror target columns). */
  linkedValues: Map<string, Record<string, unknown>>;
  /** Mirror target columns on other boards. */
  linkedColumns: Map<string, { id: string; type: string; settings: unknown; boardId: string }>;
  /** itemId → time tracking columnId → totals. */
  time: Map<string, Map<string, TimeTotals>>;
  /** Stored cells of the board's own items (dependency conflicts read blockers' dates). */
  localValues: Map<string, Record<string, unknown>>;
}

export interface ComputeContext {
  now: Date;
  /** userId → display name, for formulas over people columns. */
  memberNames?: Record<string, string>;
}

export function emptyRelationData(): BoardRelationData {
  return {
    connect: new Map(),
    blockers: new Map(),
    linkedItems: new Map(),
    linkedValues: new Map(),
    linkedColumns: new Map(),
    time: new Map(),
    localValues: new Map(),
  };
}

// ----------------------------------------------------------------- values

export interface LinkedRef {
  id: string;
  name: string;
  boardId: string;
}

export interface ConnectValue {
  itemIds: string[];
  items: LinkedRef[];
  /** Links to items on boards the reader cannot see; never named. */
  restrictedCount: number;
}

export interface DependencyValue {
  itemIds: string[];
  items: Array<{ id: string; name: string }>;
  /** Blockers that end after this item starts (flexible/strict modes only). */
  conflicts: string[];
}

export interface TimeTrackingValue {
  /** Completed entries plus running timers up to `asOf`. */
  totalSeconds: number;
  completedSeconds: number;
  running: Array<{ userId: string; startedAt: string }>;
  entryCount: number;
  asOf: string;
}

export interface ProgressValue {
  percent: number;
}

function rec(v: unknown): Record<string, unknown> | null {
  return typeof v === 'object' && v !== null && !Array.isArray(v) ? (v as Record<string, unknown>) : null;
}

function settingsOf(column: ComputeColumn): Record<string, unknown> {
  return rec(column.settings) ?? {};
}

export function connectValue(ids: string[], data: BoardRelationData): ConnectValue | null {
  const items: LinkedRef[] = [];
  let restricted = 0;
  for (const id of ids) {
    const info = data.linkedItems.get(id);
    if (!info) continue; // archived/trashed/deleted
    if (!info.visible) {
      restricted++;
      continue;
    }
    items.push({ id: info.id, name: info.name, boardId: info.boardId });
  }
  if (items.length === 0 && restricted === 0) return null;
  return { itemIds: items.map((i) => i.id), items, restrictedCount: restricted };
}

/** Weighted share of the chosen status columns whose label counts as done. */
export function progressPercent(column: ComputeColumn, columnsById: Map<string, ComputeColumn>, values: Record<string, unknown>): number | null {
  const chosen = settingsOf(column).columns;
  if (!Array.isArray(chosen) || chosen.length === 0) return null;
  let total = 0;
  let done = 0;
  for (const entry of chosen as Array<{ columnId: string; weight?: number }>) {
    const status = columnsById.get(entry.columnId);
    if (!status || status.type !== 'status') continue;
    const weight = typeof entry.weight === 'number' && entry.weight > 0 ? entry.weight : 1;
    total += weight;
    const labelId = rec(values[status.id])?.labelId;
    const labels = (settingsOf(status).labels ?? []) as Array<{ id: string; isDone?: boolean }>;
    if (Array.isArray(labels) && labels.some((l) => l.id === labelId && l.isDone === true)) done += weight;
  }
  if (total === 0) return null;
  return Math.round((done / total) * 1000) / 10;
}

function timeValue(totals: TimeTotals | undefined, now: Date): TimeTrackingValue | null {
  if (!totals || (totals.entryCount === 0 && totals.running.length === 0)) return null;
  const runningSeconds = totals.running.reduce(
    (s, r) => s + Math.max(0, Math.floor((now.getTime() - new Date(r.startedAt).getTime()) / 1000)),
    0,
  );
  return {
    totalSeconds: totals.completedSeconds + runningSeconds,
    completedSeconds: totals.completedSeconds,
    running: totals.running,
    entryCount: totals.entryCount,
    asOf: now.toISOString(),
  };
}

function mirrorValue(column: ComputeColumn, item: ComputeItem, data: BoardRelationData): MirrorValue | null {
  const s = settingsOf(column);
  const connectId = typeof s.connectColumnId === 'string' ? s.connectColumnId : null;
  const kind = s.resultKind as MirrorKind | undefined;
  if (!connectId || !kind) return null;
  const targets = rec(s.targets) ?? {};
  const linked = data.connect.get(item.id)?.get(connectId) ?? [];
  const sources: MirrorSource[] = [];
  for (const id of linked) {
    const info = data.linkedItems.get(id);
    // Items the reader cannot see contribute nothing — not even to a count.
    if (!info || !info.visible) continue;
    const targetColumnId = targets[info.boardId];
    if (typeof targetColumnId !== 'string') continue;
    const target = data.linkedColumns.get(targetColumnId);
    if (!target) continue;
    sources.push({ column: target, value: data.linkedValues.get(id)?.[targetColumnId] ?? null });
  }
  return aggregateMirror(kind, typeof s.aggregation === 'string' ? s.aggregation : undefined, sources);
}

// ----------------------------------------------------------------- formulas

/** The formula value of a reference for one item (stored or already computed). */
export function referenceValue(
  column: ComputeColumn | undefined,
  ref: ResolvedRef,
  item: ComputeItem,
  computed: Record<string, unknown>,
  ctx: ComputeContext,
): FormulaValue {
  if (ref.columnId === NAME_REF) return item.name;
  if (!column) return null;
  const raw = COMPUTED_COLUMN_TYPES.has(column.type) ? computed[column.id] : item.values[column.id];
  const formula = columnTypes.find(column.type)?.formula;
  if (!formula) return null;
  return formula.value({
    cell: rec(raw),
    raw,
    item,
    settings: column.settings,
    part: ref.part,
    memberNames: ctx.memberNames,
  });
}

/** Per board: the formula columns parsed once, in dependency order. */
export interface FormulaPlan {
  order: Array<{ column: ComputeColumn; prepared: PreparedFormula; cyclic: boolean }>;
}

export function planFormulas(columns: ComputeColumn[]): FormulaPlan {
  const formulas = columns.filter((c) => c.type === 'formula');
  const prepared = new Map(
    formulas.map((c) => [c.id, prepareFormula(String(settingsOf(c).formula ?? ''), columns)] as const),
  );
  const graph = new Map<string, string[]>();
  for (const c of formulas) {
    const deps = [...prepared.get(c.id)!.refs.values()]
      .filter((r): r is ResolvedRef => !('kind' in r))
      .map((r) => r.columnId)
      .filter((id) => prepared.has(id));
    graph.set(c.id, deps);
  }
  const cyclic = new Set<string>();
  for (const c of formulas) {
    const cycle = findFormulaCycle(graph, c.id);
    if (cycle) for (const id of cycle) cyclic.add(id);
  }
  // Depth-first post-order gives dependencies before dependents.
  const order: FormulaPlan['order'] = [];
  const seen = new Set<string>();
  const visit = (id: string) => {
    if (seen.has(id)) return;
    seen.add(id);
    for (const dep of graph.get(id) ?? []) visit(dep);
    const column = formulas.find((c) => c.id === id)!;
    order.push({ column, prepared: prepared.get(id)!, cyclic: cyclic.has(id) });
  };
  for (const c of formulas) visit(c.id);
  return { order };
}

/** Floating "today" and "now" for formulas, in the server's local calendar. */
export function formulaClock(now: Date) {
  const floatingNow = floatingFromInstant(now);
  const day = Math.floor(floatingNow.ms / 86_400_000) * 86_400_000;
  return { now: floatingNow, today: makeDate(day, false) };
}

/**
 * Computes every link-backed/computed column of one item. `columns` are the
 * columns of the item's level (items or subitems). Returns only the computed
 * column ids; null entries are empty cells.
 */
export function computeValues(
  columns: ComputeColumn[],
  item: ComputeItem,
  data: BoardRelationData,
  ctx: ComputeContext,
  plan: FormulaPlan = planFormulas(columns),
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  const byId = new Map(columns.map((c) => [c.id, c] as const));

  for (const column of columns) {
    switch (column.type) {
      case 'connect_boards':
        out[column.id] = connectValue(data.connect.get(item.id)?.get(column.id) ?? [], data);
        break;
      case 'dependency': {
        const s = settingsOf(column);
        const ids = (data.blockers.get(item.id) ?? []).filter((id) => data.linkedItems.has(id));
        if (ids.length === 0) {
          out[column.id] = null;
          break;
        }
        let conflicts: string[] = [];
        const dateColumn = typeof s.dateColumnId === 'string' ? byId.get(s.dateColumnId) : undefined;
        if (s.mode !== 'none' && dateColumn) {
          const spans = new Map<string, Span | null>();
          for (const id of ids) spans.set(id, spanOfCell(dateColumn.type, data.localValues.get(id)?.[dateColumn.id]));
          conflicts = conflictingBlockers(spanOfCell(dateColumn.type, item.values[dateColumn.id]), ids, spans);
        }
        out[column.id] = {
          itemIds: ids,
          items: ids.map((id) => ({ id, name: data.linkedItems.get(id)!.name })),
          conflicts,
        } satisfies DependencyValue;
        break;
      }
      case 'time_tracking':
        out[column.id] = timeValue(data.time.get(item.id)?.get(column.id), ctx.now);
        break;
    }
  }
  for (const column of columns) {
    if (column.type === 'mirror') out[column.id] = mirrorValue(column, item, data);
  }
  for (const column of columns) {
    if (column.type !== 'progress') continue;
    const percent = progressPercent(column, byId, item.values);
    out[column.id] = percent === null ? null : ({ percent } satisfies ProgressValue);
  }

  if (plan.order.length) {
    const clock = formulaClock(ctx.now);
    for (const { column, prepared, cyclic } of plan.order) {
      if (cyclic) {
        out[column.id] = presentFormulaValue({ kind: 'error', code: '#CYCLE!', message: 'Formulas reference each other in a loop' });
        continue;
      }
      const value = evaluateFormula(prepared, {
        now: clock.now,
        today: clock.today,
        ref: (ref) => referenceValue(byId.get(ref.columnId), ref, item, out, ctx),
      });
      out[column.id] = presentFormulaValue(value);
    }
  }
  return out;
}

export function hasComputedColumns(columns: Array<{ type: string }>): boolean {
  return columns.some((c) => COMPUTED_COLUMN_TYPES.has(c.type));
}
