import { Injectable } from '@nestjs/common';
import { and, asc, eq, inArray, isNotNull, isNull, or, sql, type AnyColumn, type SQL } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import { accountMembers, boardMembers, boards, columns, columnValues, itemLinks, items, timeEntries, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { hiddenColumnIdsFor, stripHiddenValues } from '../access/column-permissions';
import type { EventInput } from '../events/event-types';
import {
  COMPUTED_COLUMN_TYPES,
  computeValues,
  emptyRelationData,
  planFormulas,
  type BoardRelationData,
  type ComputeColumn,
  type ComputeContext,
  type FormulaPlan,
  type TimeTotals,
} from './computed';

type ColumnRow = typeof columns.$inferSelect;

export interface ComputeItemRow {
  id: string;
  name: string;
  boardId: string;
  parentItemId: string | null;
  serial: number;
  createdAt: Date;
  updatedAt: Date;
}

export interface StatusSummary {
  label: string;
  color: string;
  isDone: boolean;
}

export interface ChildProgress {
  done: number;
  total: number;
}

export interface ComputedBoard {
  /** itemId → computed column id → value (null = empty). */
  values: Map<string, Record<string, unknown>>;
  /** Parent items (cross-board hierarchy) → done/total of their children. */
  childProgress: Map<string, ChildProgress>;
}

function rec(v: unknown): Record<string, unknown> | null {
  return typeof v === 'object' && v !== null && !Array.isArray(v) ? (v as Record<string, unknown>) : null;
}

function settingsOf(column: { settings: unknown }): Record<string, unknown> {
  return rec(column.settings) ?? {};
}

/**
 * The read side of relations: loads everything link-backed and computed
 * columns need in a constant number of batched queries per board load (links,
 * linked items with visibility, mirror target cells, time totals, child
 * roll-ups), then evaluates values in memory.
 *
 * Any endpoint that returns items — the board payload, the item card, CSV,
 * a paged items endpoint — calls `computeForItems` with the rows and stored
 * values it already loaded and merges the result into `item.values`.
 */
@Injectable()
export class RelationsService {
  constructor(private readonly boardAccess: BoardAccessService) {}

  /** SQL boolean: whether the caller may see the board joined as `boards`. */
  visibleExpr(auth: AuthContext | null): SQL<boolean> {
    if (!auth) return sql<boolean>`true`;
    const condition = this.boardAccess.visibleTo(auth);
    return condition ? sql<boolean>`(${condition})` : sql<boolean>`true`;
  }

  /**
   * Computed values for `rows` (items of one or more boards). `columnsByBoard`
   * holds the columns of those boards the reader may see (column view
   * permissions already applied — a hidden column must not be passed, so it
   * cannot leak through a formula or progress column); `storedValues` their
   * stored cells, equally stripped. Mirror targets on other boards are
   * checked against the reader's column permissions here.
   * With `auth` null nothing is treated as restricted (server-side use only).
   */
  async computeForItems(
    exec: Executor,
    auth: AuthContext | null,
    rows: ComputeItemRow[],
    columnsByBoard: Map<string, ColumnRow[]>,
    storedValues: Map<string, Record<string, unknown>>,
    options: { now?: Date } = {},
  ): Promise<ComputedBoard> {
    const now = options.now ?? new Date();
    const itemIds = rows.map((r) => r.id);
    const childProgress = await this.childProgress(exec, itemIds);
    const values = new Map<string, Record<string, unknown>>();
    const allColumns = [...columnsByBoard.values()].flat();
    if (rows.length === 0 || !allColumns.some((c) => COMPUTED_COLUMN_TYPES.has(c.type))) return { values, childProgress };

    const data = await this.loadRelationData(exec, auth, allColumns, rows, storedValues, now);
    const ctx: ComputeContext = { now };
    if (allColumns.some((c) => c.type === 'formula') && allColumns.some((c) => c.type === 'people')) {
      ctx.memberNames = await this.memberNames(exec, rows[0].boardId);
    }

    const plans = new Map<string, FormulaPlan>();
    const scoped = new Map<string, ComputeColumn[]>();
    for (const [boardId, cols] of columnsByBoard) {
      for (const scope of ['items', 'subitems'] as const) {
        const list = cols.filter((c) => c.scope === scope);
        scoped.set(`${boardId}:${scope}`, list);
        plans.set(`${boardId}:${scope}`, planFormulas(list));
      }
    }

    for (const row of rows) {
      const key = `${row.boardId}:${row.parentItemId ? 'subitems' : 'items'}`;
      const cols = scoped.get(key) ?? [];
      if (!cols.some((c) => COMPUTED_COLUMN_TYPES.has(c.type))) continue;
      values.set(
        row.id,
        computeValues(
          cols,
          {
            id: row.id,
            name: row.name,
            values: storedValues.get(row.id) ?? {},
            serial: row.serial,
            createdAt: row.createdAt.toISOString(),
            updatedAt: row.updatedAt.toISOString(),
          },
          data,
          ctx,
          plans.get(key),
        ),
      );
    }
    return { values, childProgress };
  }

  /** Convenience for one board: loads its columns, rows and stored values. */
  async computeForBoardItems(exec: Executor, auth: AuthContext | null, boardId: string, itemIds: string[]): Promise<ComputedBoard> {
    if (itemIds.length === 0) return { values: new Map(), childProgress: new Map() };
    const [cols, rows, valueRows] = await Promise.all([
      exec.select().from(columns).where(eq(columns.boardId, boardId)).orderBy(asc(columns.position)),
      exec
        .select({
          id: items.id,
          name: items.name,
          boardId: items.boardId,
          parentItemId: items.parentItemId,
          serial: items.serial,
          createdAt: items.createdAt,
          updatedAt: items.updatedAt,
        })
        .from(items)
        .where(and(eq(items.boardId, boardId), anyOf(items.id, itemIds))),
      exec.select().from(columnValues).where(anyOf(columnValues.itemId, itemIds)),
    ]);
    // Column view permissions: hidden columns neither show nor feed formulas/progress.
    let hidden = new Set<string>();
    if (auth) {
      const profile = await this.boardAccess.profile(auth, boardId, exec);
      hidden = hiddenColumnIdsFor(cols, { userId: auth.userId, teamIds: profile.teamIds, isManager: profile.isManager });
    }
    const stored = new Map<string, Record<string, unknown>>();
    for (const v of valueRows) {
      const bag = stored.get(v.itemId) ?? {};
      bag[v.columnId] = v.value;
      stored.set(v.itemId, bag);
    }
    for (const [id, bag] of stored) stored.set(id, stripHiddenValues(bag, hidden));
    const visible = cols.filter((c) => !hidden.has(c.id));
    return this.computeForItems(exec, auth, rows, new Map([[boardId, visible]]), stored);
  }

  private async loadRelationData(
    exec: Executor,
    auth: AuthContext | null,
    cols: ColumnRow[],
    rows: ComputeItemRow[],
    storedValues: Map<string, Record<string, unknown>>,
    now: Date,
  ): Promise<BoardRelationData> {
    const data = emptyRelationData();
    data.localValues = storedValues;
    const itemIds = rows.map((r) => r.id);
    const rowIds = new Set(itemIds);

    const connectCols = cols.filter((c) => c.type === 'connect_boards');
    const hasDependency = cols.some((c) => c.type === 'dependency');
    const mirrorCols = cols.filter((c) => c.type === 'mirror');
    const timeCols = cols.filter((c) => c.type === 'time_tracking');

    // --- links (one query)
    const connectIds = connectCols.map((c) => c.id);
    const pairedOf = new Map<string, string>(); // paired column id → local connect column id
    for (const c of connectCols) {
      const paired = settingsOf(c).pairedColumnId;
      if (typeof paired === 'string') pairedOf.set(paired, c.id);
    }
    const linkConditions: SQL[] = [];
    if (connectIds.length) {
      linkConditions.push(and(anyOf(itemLinks.columnId, connectIds), anyOf(itemLinks.sourceItemId, itemIds))!);
    }
    if (pairedOf.size) {
      linkConditions.push(and(anyOf(itemLinks.columnId, [...pairedOf.keys()]), anyOf(itemLinks.targetItemId, itemIds))!);
    }
    if (hasDependency) {
      linkConditions.push(and(eq(itemLinks.kind, 'blocks'), anyOf(itemLinks.targetItemId, itemIds))!);
    }
    const linkRows = linkConditions.length
      ? await exec
          .select({
            kind: itemLinks.kind,
            sourceItemId: itemLinks.sourceItemId,
            targetItemId: itemLinks.targetItemId,
            columnId: itemLinks.columnId,
          })
          .from(itemLinks)
          .where(or(...linkConditions))
          .orderBy(asc(itemLinks.createdAt), asc(itemLinks.id))
      : [];

    const otherIds = new Set<string>();
    const addConnect = (itemId: string, columnId: string, other: string) => {
      const byColumn = data.connect.get(itemId) ?? new Map<string, string[]>();
      const list = byColumn.get(columnId) ?? [];
      if (!list.includes(other)) list.push(other);
      byColumn.set(columnId, list);
      data.connect.set(itemId, byColumn);
      otherIds.add(other);
    };
    for (const link of linkRows) {
      if (link.kind === 'connect' && link.columnId) {
        if (connectIds.includes(link.columnId) && rowIds.has(link.sourceItemId)) {
          addConnect(link.sourceItemId, link.columnId, link.targetItemId);
        }
        const local = pairedOf.get(link.columnId);
        if (local && rowIds.has(link.targetItemId)) addConnect(link.targetItemId, local, link.sourceItemId);
      } else if (link.kind === 'blocks' && rowIds.has(link.targetItemId) && rowIds.has(link.sourceItemId)) {
        const list = data.blockers.get(link.targetItemId) ?? [];
        list.push(link.sourceItemId);
        data.blockers.set(link.targetItemId, list);
        otherIds.add(link.sourceItemId);
      }
    }

    // --- linked items with visibility (one query)
    if (otherIds.size) {
      const infoRows = await exec
        .select({ id: items.id, name: items.name, boardId: items.boardId, visible: this.visibleExpr(auth) })
        .from(items)
        .innerJoin(boards, eq(items.boardId, boards.id))
        .where(
          and(
            anyOf(items.id, [...otherIds]),
            auth ? eq(boards.accountId, auth.accountId) : undefined,
            itemIsLive(),
            boardIsLive(),
          ),
        );
      for (const r of infoRows) data.linkedItems.set(r.id, { ...r, visible: r.visible === true || String(r.visible) === 'true' });
    }

    // --- mirror targets (two queries)
    const targetColumnIds = new Set<string>();
    for (const m of mirrorCols) {
      for (const id of Object.values(rec(settingsOf(m).targets) ?? {})) if (typeof id === 'string') targetColumnIds.add(id);
    }
    const mirrorItemIds = [...data.linkedItems.values()].filter((i) => i.visible).map((i) => i.id);
    if (targetColumnIds.size && mirrorItemIds.length) {
      const [targetCols, targetValues] = await Promise.all([
        exec
          .select({ id: columns.id, type: columns.type, settings: columns.settings, boardId: columns.boardId, permissions: columns.permissions })
          .from(columns)
          .where(anyOf(columns.id, [...targetColumnIds])),
        exec
          .select({ itemId: columnValues.itemId, columnId: columnValues.columnId, value: columnValues.value })
          .from(columnValues)
          .where(and(anyOf(columnValues.itemId, mirrorItemIds), anyOf(columnValues.columnId, [...targetColumnIds]))),
      ]);
      const hiddenTargets = await this.hiddenForeignColumns(exec, auth, targetCols);
      for (const c of targetCols) if (!hiddenTargets.has(c.id)) data.linkedColumns.set(c.id, c);
      for (const v of targetValues) {
        const bag = data.linkedValues.get(v.itemId) ?? {};
        bag[v.columnId] = v.value;
        data.linkedValues.set(v.itemId, bag);
      }
    }

    // --- time tracking (two queries)
    if (timeCols.length) {
      const ids = timeCols.map((c) => c.id);
      const [totals, running] = await Promise.all([
        exec
          .select({
            itemId: timeEntries.itemId,
            columnId: timeEntries.columnId,
            n: sql<number>`count(*)::int`,
            seconds: sql<number>`coalesce(sum(floor(extract(epoch from (${timeEntries.endedAt} - ${timeEntries.startedAt})))), 0)::bigint`,
          })
          .from(timeEntries)
          .where(and(anyOf(timeEntries.columnId, ids), anyOf(timeEntries.itemId, itemIds), isNotNull(timeEntries.endedAt)))
          .groupBy(timeEntries.itemId, timeEntries.columnId),
        exec
          .select({
            itemId: timeEntries.itemId,
            columnId: timeEntries.columnId,
            userId: timeEntries.userId,
            startedAt: timeEntries.startedAt,
          })
          .from(timeEntries)
          .where(and(anyOf(timeEntries.columnId, ids), anyOf(timeEntries.itemId, itemIds), isNull(timeEntries.endedAt)))
          .orderBy(asc(timeEntries.startedAt)),
      ]);
      const slot = (itemId: string, columnId: string): TimeTotals => {
        const byColumn = data.time.get(itemId) ?? new Map<string, TimeTotals>();
        const t = byColumn.get(columnId) ?? { completedSeconds: 0, entryCount: 0, running: [] };
        byColumn.set(columnId, t);
        data.time.set(itemId, byColumn);
        return t;
      };
      for (const t of totals) {
        const s = slot(t.itemId, t.columnId);
        s.completedSeconds += Number(t.seconds);
        s.entryCount += Number(t.n);
      }
      for (const r of running) {
        const s = slot(r.itemId, r.columnId);
        s.entryCount += 1;
        s.running.push({ userId: r.userId, startedAt: r.startedAt.toISOString() });
      }
    }
    void now;
    return data;
  }

  /**
   * Columns of other boards the reader may not view (mirror targets). Board
   * ownership counts direct owner membership only, so a team-only owner may
   * see less through a mirror than on the board itself — never more.
   */
  private async hiddenForeignColumns(
    exec: Executor,
    auth: AuthContext | null,
    cols: Array<{ id: string; boardId: string; permissions: unknown }>,
  ): Promise<Set<string>> {
    const restricted = cols.filter((c) => c.permissions != null);
    if (!auth || auth.role === 'admin' || restricted.length === 0) return new Set();
    const boardIds = [...new Set(restricted.map((c) => c.boardId))];
    const [teamIds, owned] = await Promise.all([
      this.boardAccess.teamIdsOf(auth, exec),
      exec
        .select({ boardId: boardMembers.boardId })
        .from(boardMembers)
        .where(and(eq(boardMembers.userId, auth.userId), eq(boardMembers.role, 'owner'), anyOf(boardMembers.boardId, boardIds))),
    ]);
    const owner = new Set(owned.map((o) => o.boardId));
    const hidden = new Set<string>();
    for (const boardId of boardIds) {
      const onBoard = restricted.filter((c) => c.boardId === boardId);
      for (const id of hiddenColumnIdsFor(onBoard, { userId: auth.userId, teamIds, isManager: owner.has(boardId) })) hidden.add(id);
    }
    return hidden;
  }

  /** Done/total of each parent's live children (cross-board hierarchy). */
  async childProgress(exec: Executor, parentIds: string[]): Promise<Map<string, ChildProgress>> {
    const out = new Map<string, ChildProgress>();
    if (parentIds.length === 0) return out;
    const children = await exec
      .select({ parentId: itemLinks.sourceItemId, childId: itemLinks.targetItemId })
      .from(itemLinks)
      .innerJoin(items, eq(items.id, itemLinks.targetItemId))
      .where(and(eq(itemLinks.kind, 'parent'), anyOf(itemLinks.sourceItemId, parentIds), itemIsLive()));
    if (children.length === 0) return out;
    const statuses = await this.statusSummaries(exec, [...new Set(children.map((c) => c.childId))]);
    for (const c of children) {
      const p = out.get(c.parentId) ?? { done: 0, total: 0 };
      p.total++;
      if (statuses.get(c.childId)?.isDone) p.done++;
      out.set(c.parentId, p);
    }
    return out;
  }

  /**
   * Each item's status summary: the label of the first status column (by
   * position) of its level on its board, or null.
   */
  async statusSummaries(exec: Executor, itemIds: string[]): Promise<Map<string, StatusSummary | null>> {
    const out = new Map<string, StatusSummary | null>();
    if (itemIds.length === 0) return out;
    const rows = await exec.execute<{ item_id: string; settings: unknown; value: unknown }>(sql`
      select distinct on (i.id) i.id as item_id, c.settings, cv.value
      from ${items} i
      join ${columns} c
        on c.board_id = i.board_id and c.type = 'status'
       and c.scope = (case when i.parent_item_id is null then 'items' else 'subitems' end)::column_scope
      left join ${columnValues} cv on cv.item_id = i.id and cv.column_id = c.id
      where i.id = any(${sql.param(itemIds)}::uuid[])
      order by i.id, c.position`);
    for (const r of rowsOf<{ item_id: string; settings: unknown; value: unknown }>(rows)) {
      const labelId = rec(r.value)?.labelId;
      const labels = (rec(r.settings)?.labels ?? []) as Array<{ id: string; label: string; color: string; isDone?: boolean }>;
      const label = Array.isArray(labels) ? labels.find((l) => l.id === labelId) : undefined;
      out.set(r.item_id, label ? { label: label.label, color: label.color, isDone: label.isDone === true } : null);
    }
    return out;
  }

  private async memberNames(exec: Executor, boardId: string): Promise<Record<string, string>> {
    const [board] = await exec.select({ accountId: boards.accountId }).from(boards).where(eq(boards.id, boardId)).limit(1);
    if (!board) return {};
    const rows = await exec
      .select({ userId: userProfiles.userId, fullName: userProfiles.fullName })
      .from(accountMembers)
      .innerJoin(userProfiles, eq(userProfiles.userId, accountMembers.userId))
      .where(eq(accountMembers.accountId, board.accountId));
    return Object.fromEntries(rows.map((r) => [r.userId, r.fullName]));
  }

  /**
   * `item.computed_changed` events for items whose computed values may have
   * moved because `itemIds` changed: the items themselves (when their board
   * has formula/progress/mirror columns) and, through connect links, the
   * items on other boards that mirror them. Clients refetch those items'
   * values with `GET /boards/:id/computed?itemIds=…`.
   */
  async staleComputedEvents(exec: Executor, itemIds: string[]): Promise<EventInput[]> {
    if (itemIds.length === 0) return [];
    const own = await exec
      .select({ id: items.id, boardId: items.boardId })
      .from(items)
      .where(anyOf(items.id, itemIds));
    const boardIds = [...new Set(own.map((r) => r.boardId))];

    const links = await exec
      .select({ sourceItemId: itemLinks.sourceItemId, targetItemId: itemLinks.targetItemId, columnId: itemLinks.columnId })
      .from(itemLinks)
      .where(and(eq(itemLinks.kind, 'connect'), or(anyOf(itemLinks.sourceItemId, itemIds), anyOf(itemLinks.targetItemId, itemIds))));
    const linkColumnIds = [...new Set(links.map((l) => l.columnId).filter((c): c is string => !!c))];
    const linkColumns = linkColumnIds.length
      ? await exec.select({ id: columns.id, settings: columns.settings }).from(columns).where(anyOf(columns.id, linkColumnIds))
      : [];
    const pairedOf = new Map(linkColumns.map((c) => [c.id, settingsOf(c).pairedColumnId as string | undefined] as const));

    // (item on the other side, the connect column it sees us through)
    const watchers: Array<{ itemId: string; columnId: string }> = [];
    const changed = new Set(itemIds);
    for (const l of links) {
      if (changed.has(l.targetItemId) && l.columnId) watchers.push({ itemId: l.sourceItemId, columnId: l.columnId });
      const paired = l.columnId ? pairedOf.get(l.columnId) : undefined;
      if (changed.has(l.sourceItemId) && paired) watchers.push({ itemId: l.targetItemId, columnId: paired });
    }
    const watcherItems = watchers.length
      ? await exec
          .select({ id: items.id, boardId: items.boardId })
          .from(items)
          .where(anyOf(items.id, [...new Set(watchers.map((w) => w.itemId))]))
      : [];
    const allBoards = [...new Set([...boardIds, ...watcherItems.map((w) => w.boardId)])];
    const computedCols = allBoards.length
      ? await exec
          .select({ boardId: columns.boardId, type: columns.type, settings: columns.settings })
          .from(columns)
          .where(and(anyOf(columns.boardId, allBoards), inArray(columns.type, ['formula', 'progress', 'mirror'])))
      : [];

    const stale = new Map<string, Set<string>>();
    const mark = (boardId: string, itemId: string) => {
      const set = stale.get(boardId) ?? new Set<string>();
      set.add(itemId);
      stale.set(boardId, set);
    };
    for (const r of own) {
      if (computedCols.some((c) => c.boardId === r.boardId)) mark(r.boardId, r.id);
    }
    const boardOfWatcher = new Map(watcherItems.map((w) => [w.id, w.boardId] as const));
    for (const w of watchers) {
      const boardId = boardOfWatcher.get(w.itemId);
      if (!boardId) continue;
      const mirrors = computedCols.some((c) => c.boardId === boardId && c.type === 'mirror' && settingsOf(c).connectColumnId === w.columnId);
      if (mirrors) mark(boardId, w.itemId);
    }
    return [...stale.entries()].map(([boardId, ids]) => ({
      type: 'item.computed_changed' as const,
      boardId,
      payload: { itemIds: [...ids] },
    }));
  }
}

/**
 * `col = any($1::uuid[])`: one bind parameter however many ids, so boards
 * past 65,535 items stay under the protocol's parameter limit.
 */
function anyOf(column: SQL | AnyColumn, ids: string[]): SQL {
  return sql`${column} = any(${sql.param(ids)}::uuid[])`;
}

/** `execute()` returns `{ rows }` on node-postgres and the neon driver. */
function rowsOf<T>(result: unknown): T[] {
  const r = result as { rows?: T[] } | T[];
  return Array.isArray(r) ? r : (r.rows ?? []);
}
