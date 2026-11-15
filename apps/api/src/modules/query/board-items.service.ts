import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, count, eq, isNull, sql, type SQL } from 'drizzle-orm';
import { alias, type PgSelect, type SelectedFields } from 'drizzle-orm/pg-core';
import { Database, DRIZZLE } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { boardMembers, columns, columnValues, groups, items, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { redactItem } from '../access/column-permissions';
import { BoardContextService } from '../access/board-context.service';
import { BoardsService } from '../boards/boards.service';
import { itemFields, loadItemPayloads } from '../boards/item-loader';
import { hasComputedColumns } from '../relations/computed';
import { RelationsService } from '../relations/relations.service';
import type { ItemPayload, ItemRecord } from '../boards/presenters';
import {
  applyView,
  validateViewConfig,
  type QueryColumn,
  type QueryContext,
  type ViewConfig,
} from '../boards/view-query';
import { ViewsService } from '../views/views.service';
import { decodeCursor, encodeCursor, isKeyValue } from './cursor';
import { QueryCapabilitiesService } from './query-capabilities.service';
import {
  compileView,
  keysetAfter,
  keyTuple,
  orderBy,
  referencedColumnIds,
  usesAutoNumber,
  type CompiledView,
  type KeyValue,
  type ViewSqlRefs,
} from './view-sql';
import { SettingsService } from '../settings/settings.service';

export const DEFAULT_PAGE_SIZE = 100;
export const MAX_PAGE_SIZE = 500;

export interface BoardItemsQuery {
  /** A saved view whose filters and sort apply (inline `filters`/`sort` override them). */
  viewId?: string;
  filters?: unknown;
  sort?: unknown;
  /** Only this group's items. */
  groupId?: string;
  limit?: number;
  cursor?: string;
}

export interface BoardItemsPage {
  /** Top-level items in view order (group by group), each with values and subitems. */
  items: ItemPayload[];
  /** Pass back as `cursor` for the next page; null on the last page. */
  nextCursor: string | null;
  /**
   * Filtered totals, on the first page only (null when a cursor is passed —
   * they do not change between pages of one query and cost a full count).
   */
  totals: { total: number; groups: Record<string, number> } | null;
  /**
   * `sql` normally. `memory` when the view uses something the database
   * cannot evaluate exactly (see view-sql.ts); the result is then computed by
   * `applyView` over the full board — identical, only slower.
   */
  evaluation: 'sql' | 'memory';
  fallbackReason?: string;
}

interface PlannedRow {
  item: ItemRecord;
  keys: KeyValue[];
}

/** Where a SQL-evaluated page resumes: a group and the key tuple of its last row (null = group start). */
interface SqlAt {
  g: string;
  k: KeyValue[] | null;
}

/** Where a memory-evaluated page resumes: an offset into the ordered result. */
interface MemoryAt {
  o: number;
}

function isSqlAt(at: unknown): at is SqlAt {
  const v = at as SqlAt | null;
  return (
    !!v &&
    typeof v === 'object' &&
    typeof v.g === 'string' &&
    (v.k === null || (Array.isArray(v.k) && v.k.every(isKeyValue)))
  );
}

function isMemoryAt(at: unknown): at is MemoryAt {
  const v = at as MemoryAt | null;
  return !!v && typeof v === 'object' && Number.isInteger(v.o) && v.o >= 0;
}

/**
 * The paged board read: `GET /boards/:id/items`.
 *
 * Filters and sort come from a saved view or inline, are validated exactly as
 * a saved view would be, compiled to SQL (view-sql.ts) and evaluated in the
 * database. Paging walks groups in board order and keyset-pages inside each,
 * which keeps every query on `items_live_group_position_idx` and gives the
 * client results group by group — the order the board renders in.
 */
@Injectable()
export class BoardItemsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly boards: BoardsService,
    private readonly views: ViewsService,
    private readonly capabilities: QueryCapabilitiesService,
    private readonly boardAccess: BoardAccessService,
    private readonly relations: RelationsService,
    private readonly settings: SettingsService,
  ) {}

  async page(auth: AuthContext, boardId: string, query: BoardItemsQuery): Promise<BoardItemsPage> {
    await this.ctx.visibleBoard(auth, boardId);
    // Column view permissions: hidden columns can neither be filtered/sorted
    // on (they do not exist for the caller) nor appear in the payloads.
    const [hidden, teamIds] = await Promise.all([this.boardAccess.hiddenColumnIds(auth, boardId), this.boardAccess.teamIdsOf(auth)]);

    const [cols, groupRows, memberRows] = await Promise.all([
      this.db.select().from(columns).where(eq(columns.boardId, boardId)).orderBy(asc(columns.position)),
      this.db
        .select({ id: groups.id })
        .from(groups)
        .where(eq(groups.boardId, boardId))
        .orderBy(asc(groups.position), asc(groups.id)),
      this.db
        .select({ userId: boardMembers.userId, fullName: userProfiles.fullName })
        .from(boardMembers)
        .innerJoin(userProfiles, eq(boardMembers.userId, userProfiles.userId))
        .where(eq(boardMembers.boardId, boardId)),
    ]);
    const queryColumns: QueryColumn[] = cols.filter((c) => !hidden.has(c.id)).map((c) => ({
      id: c.id,
      type: c.type,
      title: c.title,
      settings: c.settings,
      position: c.position,
      scope: c.scope,
    }));
    const groupIds = groupRows.map((g) => g.id);
    if (query.groupId && !groupIds.includes(query.groupId)) throw new NotFoundException('Group not found on this board');

    const config = await this.effectiveConfig(boardId, query, queryColumns, groupIds);
    const limit = Math.min(Math.max(Math.trunc(query.limit ?? DEFAULT_PAGE_SIZE), 1), MAX_PAGE_SIZE);
    const queryCtx: QueryContext = {
      userId: auth.userId,
      now: new Date(),
      // Date presets follow the requester's calendar (EC months, EFY …), week start and zone.
      ...(await this.settings.presetOptionsFor(auth.accountId, auth.userId)),
      // Board members, the same names the CSV export sorts people by.
      memberNames: Object.fromEntries(memberRows.map((m) => [m.userId, m.fullName])),
      // "me" in a People filter also matches the caller's teams.
      teamIds,
    };

    const caps = await this.capabilities.get();
    const plan = new BoardQueryPlan(this.db, boardId, config, queryColumns);
    const compiled = compileView(config, queryColumns, queryCtx, caps, plan.refs);
    const scope = { boardId, filters: config.filters ?? null, sort: config.sort ?? null, groupId: query.groupId ?? null };

    if (!compiled.ok) {
      return this.memoryPage(auth, boardId, config, queryCtx, query, limit, scope, compiled.reason);
    }

    const walk = query.groupId ? [query.groupId] : groupIds;
    const sqlScope = { ...scope, evaluation: 'sql' };
    const at: SqlAt | null = query.cursor ? decodeCursor(query.cursor, sqlScope, isSqlAt) : null;
    if (at && !walk.includes(at.g)) {
      // The cursor's group was deleted since; restarting silently would repeat rows.
      throw new BadRequestException('Cursor is stale (its group no longer exists); start again without a cursor');
    }

    const rows: PlannedRow[] = [];
    let nextAt: SqlAt | null = null;
    const start = at ? walk.indexOf(at.g) : 0;
    for (let i = start; i < walk.length; i++) {
      const groupId = walk[i];
      const remaining = limit - rows.length;
      const after = at && at.g === groupId ? at.k : null;
      const batch = await plan.groupPage(compiled.view, groupId, after, remaining + 1);
      if (batch.length > remaining) {
        rows.push(...batch.slice(0, remaining));
        nextAt = { g: groupId, k: rows[rows.length - 1].keys };
        break;
      }
      rows.push(...batch);
      if (rows.length === limit) {
        nextAt = i + 1 < walk.length ? { g: walk[i + 1], k: null } : null;
        break;
      }
    }

    const [loaded, totals] = await Promise.all([
      loadItemPayloads(this.db, rows.map((r) => r.item)),
      query.cursor ? Promise.resolve(null) : plan.totals(compiled.view, query.groupId ?? null, groupIds),
    ]);
    // Link-backed and computed values (connect, mirror, formula, …) are not
    // stored cells; merge them in for the page's items and their subitems.
    let payloads = loaded;
    if (hasComputedColumns(cols)) {
      const ids = loaded.flatMap((p) => [p.id, ...p.subitems.map((s) => s.id)]);
      const computed = await this.relations.computeForBoardItems(this.db, auth, boardId, ids);
      const merge = (p: ItemPayload): ItemPayload => {
        const progress = computed.childProgress.get(p.id);
        return {
          ...p,
          values: { ...p.values, ...(computed.values.get(p.id) ?? {}) },
          subitems: p.subitems.map(merge),
          ...(progress ? { childProgress: progress } : {}),
        };
      };
      payloads = loaded.map(merge);
    }
    return {
      items: payloads.map((p) => redactItem(p, hidden)),
      nextCursor: nextAt ? encodeCursor(sqlScope, nextAt) : null,
      totals,
      evaluation: 'sql',
    };
  }

  /** The saved view's filters/sort with inline ones laid over, validated like a saved view. */
  private async effectiveConfig(
    boardId: string,
    query: BoardItemsQuery,
    queryColumns: QueryColumn[],
    groupIds: string[],
  ): Promise<ViewConfig> {
    const base: ViewConfig = query.viewId ? await this.views.configFor(boardId, query.viewId) : {};
    const merged = {
      filters: query.filters !== undefined ? query.filters : base.filters,
      sort: query.sort !== undefined ? query.sort : base.sort,
    };
    const validated = validateViewConfig(merged, queryColumns, groupIds);
    return { filters: validated.filters, sort: validated.sort };
  }

  /**
   * The explicit fallback: `applyView` over the full board, paged by offset.
   * Same result as the SQL path by definition; costs a full board load.
   */
  private async memoryPage(
    auth: AuthContext,
    boardId: string,
    config: ViewConfig,
    queryCtx: QueryContext,
    query: BoardItemsQuery,
    limit: number,
    scope: Record<string, unknown>,
    reason: string,
  ): Promise<BoardItemsPage> {
    const memoryScope = { ...scope, evaluation: 'memory' };
    const offset = query.cursor ? decodeCursor(query.cursor, memoryScope, isMemoryAt).o : 0;
    const board = await this.boards.getBoard(auth, boardId);
    const columnsForView: QueryColumn[] = board.columns.map((c) => ({ ...c }));
    const byId = new Map(board.groups.flatMap((g) => g.items).map((i) => [i.id, i]));
    const applied = applyView(
      board.groups.map((g) => ({
        id: g.id,
        title: g.title,
        position: g.position,
        items: g.items.map((i) => ({
          id: i.id,
          name: i.name,
          position: i.position,
          values: i.values,
          serial: i.serial,
          createdAt: i.createdAt,
          updatedAt: i.updatedAt,
          groupId: g.id,
        })),
      })),
      config,
      columnsForView,
      queryCtx,
    );
    const inScope = query.groupId ? applied.filter((g) => g.id === query.groupId) : applied;
    const ordered = inScope.flatMap((g) => g.items.map((i) => byId.get(i.id)!));
    const pageItems = ordered.slice(offset, offset + limit);
    const end = offset + pageItems.length;
    return {
      items: pageItems,
      nextCursor: end < ordered.length ? encodeCursor(memoryScope, { o: end }) : null,
      totals: query.cursor
        ? null
        : {
            total: inScope.reduce((n, g) => n + g.items.length, 0),
            groups: Object.fromEntries(applied.map((g) => [g.id, inScope.includes(g) ? g.items.length : 0])),
          },
      evaluation: 'memory',
      fallbackReason: reason,
    };
  }
}

/**
 * The SQL for one board + view config: a LEFT JOIN of `column_values` per
 * referenced column (each on the `(item_id, column_id)` unique index) and,
 * only when the view uses an Auto number column, a window over the whole
 * board numbering items in board order.
 */
export class BoardQueryPlan {
  private readonly cellAliases = new Map<string, ReturnType<typeof alias<typeof columnValues, string>>>();
  private readonly autoNumbers;
  readonly refs: ViewSqlRefs;

  constructor(
    private readonly db: Database,
    private readonly boardId: string,
    config: ViewConfig,
    queryColumns: QueryColumn[],
  ) {
    referencedColumnIds(config, queryColumns).forEach((columnId, i) => {
      this.cellAliases.set(columnId, alias(columnValues, `cv${i}`));
    });
    this.autoNumbers = usesAutoNumber(config, queryColumns)
      ? db
          .select({
            id: items.id,
            n: sql<number>`row_number() over (order by ${groups.position}, ${groups.id}, ${items.position}, ${items.id})`.as('n'),
          })
          .from(items)
          .innerJoin(groups, eq(groups.id, items.groupId))
          .where(and(eq(items.boardId, boardId), isNull(items.parentItemId), itemIsLive()))
          .as('auto_numbers')
      : null;
    this.refs = {
      cell: (columnId) => {
        const cv = this.cellAliases.get(columnId);
        // Every referenced column was aliased above; anything else is a compiler bug.
        if (!cv) throw new Error(`Column ${columnId} was not planned`);
        return sql`${cv.value}`;
      },
      autoNumber: () => {
        if (!this.autoNumbers) throw new Error('Auto number was not planned');
        return sql`${this.autoNumbers.n}`;
      },
    };
  }

  /** Live top-level items of the board, with the joins the view needs. */
  private base<T extends Record<string, unknown>>(selection: T, scopeWhere: SQL | undefined, view: CompiledView) {
    // The joins depend on the view, so the builder is typed loosely (PgSelect)
    // and callers cast the rows they selected.
    let q: PgSelect = this.db.select(selection as SelectedFields).from(items).$dynamic();
    for (const [columnId, cv] of this.cellAliases) {
      q = q.leftJoin(cv, and(eq(cv.itemId, items.id), eq(cv.columnId, columnId)));
    }
    if (this.autoNumbers) q = q.leftJoin(this.autoNumbers, eq(this.autoNumbers.id, items.id));
    return q.where(
      and(eq(items.boardId, this.boardId), isNull(items.parentItemId), itemIsLive(), scopeWhere, view.where),
    );
  }

  /** Up to `limit` rows of one group after the key tuple `after` (null = from the start). */
  async groupPage(view: CompiledView, groupId: string, after: KeyValue[] | null, limit: number): Promise<PlannedRow[]> {
    return (await this.groupPageQuery(view, groupId, after, limit)) as PlannedRow[];
  }

  /** The page query for one group, unexecuted (scripts/query-bench.ts EXPLAINs it). */
  groupPageQuery(view: CompiledView, groupId: string, after: KeyValue[] | null, limit: number) {
    const keyset = after ? keysetAfter(view.sortKeys, after) : undefined;
    return this.base({ item: itemFields, keys: keyTuple(view.sortKeys) }, and(eq(items.groupId, groupId), keyset), view)
      .orderBy(...orderBy(view.sortKeys))
      .limit(limit);
  }

  /** The per-group count query, unexecuted. */
  totalsQuery(view: CompiledView, groupId: string | null) {
    return this.base({ groupId: items.groupId, n: count() }, groupId ? eq(items.groupId, groupId) : undefined, view).groupBy(
      items.groupId,
    );
  }

  /** Filtered item counts per group (every board group, zeros included). */
  async totals(view: CompiledView, groupId: string | null, groupIds: string[]) {
    const rows = (await this.totalsQuery(view, groupId)) as Array<{ groupId: string; n: number }>;
    const groupsOut: Record<string, number> = Object.fromEntries(groupIds.map((id) => [id, 0]));
    let total = 0;
    for (const row of rows) {
      groupsOut[row.groupId] = Number(row.n);
      total += Number(row.n);
    }
    return { total, groups: groupsOut };
  }
}
