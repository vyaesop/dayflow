import { BadRequestException, Inject, Injectable } from '@nestjs/common';
import { inArray, sql, type SQL } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { columns, columnValues } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { stripHiddenValues } from '../access/column-permissions';
import { COMPUTED_COLUMN_TYPES, hasComputedColumns } from '../relations/computed';
import { RelationsService, type ChildProgress } from '../relations/relations.service';
import { decodeCursor, encodeCursor } from './cursor';

export type CrossBoardSort = 'date' | 'name' | 'created_at' | 'updated_at';

export interface CrossBoardQuery {
  /** Case-insensitive substring of the item name. */
  q?: string;
  /** Items where any `people` column contains any of these users; `me` is the caller. */
  assigneeIds?: string[];
  /** Filter on the item's primary status label being marked `isDone`. */
  done?: boolean;
  /** Inclusive `YYYY-MM-DD` bounds on the item's primary date column (items without a date never match). */
  dateFrom?: string;
  dateTo?: string;
  boardIds?: string[];
  workspaceIds?: string[];
  /** Default true. */
  includeSubitems?: boolean;
  sort?: CrossBoardSort;
  direction?: 'asc' | 'desc';
  limit?: number;
  cursor?: string;
  /** Also count every match (first page only). */
  withTotal?: boolean;
}

export interface CrossBoardItem {
  id: string;
  name: string;
  boardId: string;
  boardName: string;
  boardType: string;
  workspaceId: string;
  workspaceName: string;
  groupId: string;
  groupTitle: string;
  groupColor: string;
  parentItemId: string | null;
  isSubitem: boolean;
  /** The primary date column's day, `YYYY-MM-DD`. */
  date: string | null;
  /** The primary status column's label. */
  status: { id: string; label: string; color: string; isDone: boolean } | null;
  /** Everyone assigned through any people column. */
  assigneeIds: string[];
  createdAt: string;
  updatedAt: string;
  /**
   * Values of the item's link-backed and computed columns (formula, mirror,
   * progress, time tracking, connect, dependency) — columnId → value, as
   * merged into `item.values` by the board payload. Columns hidden from the
   * caller are absent and never feed a formula or progress column.
   */
  computed: Record<string, unknown>;
  /** Children done/total, for items with children (as in board payloads). */
  childProgress?: ChildProgress;
}

export interface CrossBoardPage {
  items: CrossBoardItem[];
  nextCursor: string | null;
  total: number | null;
}

interface At {
  k: string | null;
  id: string;
}

const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const CROSS_BOARD_MAX_LIMIT = 500;

function isAt(at: unknown): at is At {
  const v = at as At | null;
  return !!v && typeof v === 'object' && (v.k === null || typeof v.k === 'string') && typeof v.id === 'string' && UUID.test(v.id);
}

interface Row extends Record<string, unknown> {
  id: string;
  name: string;
  board_id: string;
  board_name: string;
  board_type: string;
  workspace_id: string;
  workspace_name: string;
  group_id: string;
  group_title: string;
  group_color: string;
  parent_item_id: string | null;
  created_at: Date | string;
  updated_at: Date | string;
  serial: number;
  date: string | null;
  label_id: string | null;
  labels: unknown;
  assignee_ids: string[] | null;
  sort_key: string | null;
}

/**
 * Items across every board the caller can see — the backbone for My Work and
 * cross-board dashboards (`POST /items/query`).
 *
 * Visibility is exactly `getBoard`'s: the caller's account, live boards, and
 * `BoardAccessService.visibleTo` (main boards for members, private/shareable
 * boards only for their board members, guests only where invited, admins
 * everywhere). Archived and trashed items never appear.
 *
 * "Primary" date/status column means the first column of that type, by
 * position, in the item's own column set (item columns for items, the subitem
 * set for subitems) — what My Work has always shown.
 *
 * Written as one SQL statement through `db.execute`: the per-row LATERAL
 * lookups of the primary columns are not expressible in the query builder.
 * Membership lists bind as single array parameters, so no input size can hit
 * the 65,535-parameter limit.
 */
@Injectable()
export class ItemQueryService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
    private readonly relations: RelationsService,
  ) {}

  /**
   * `options.computed: false` skips the computed values (internal callers that
   * only need names, dates and statuses, e.g. My Work).
   */
  async query(auth: AuthContext, input: CrossBoardQuery, options: { computed?: boolean } = {}): Promise<CrossBoardPage> {
    for (const d of [input.dateFrom, input.dateTo]) {
      if (d !== undefined && !ISO_DATE.test(d)) throw new BadRequestException('dateFrom/dateTo must be YYYY-MM-DD');
    }
    const assignees = (input.assigneeIds ?? []).map((id) => (id === 'me' ? auth.userId : id));
    if (assignees.some((id) => !UUID.test(id))) throw new BadRequestException('assigneeIds must be user ids or "me"');
    const sort: CrossBoardSort = input.sort ?? 'date';
    const direction = input.direction ?? 'asc';
    const limit = Math.min(Math.max(Math.trunc(input.limit ?? 100), 1), CROSS_BOARD_MAX_LIMIT);

    const scope = {
      user: auth.userId,
      account: auth.accountId,
      q: input.q?.trim() || null,
      assignees,
      done: input.done ?? null,
      dateFrom: input.dateFrom ?? null,
      dateTo: input.dateTo ?? null,
      boardIds: input.boardIds ?? null,
      workspaceIds: input.workspaceIds ?? null,
      includeSubitems: input.includeSubitems ?? true,
      sort,
      direction,
    };
    const at = input.cursor ? decodeCursor(input.cursor, scope, isAt) : null;

    const key = sortKey(sort);
    // Two tiers. `candidate` predicates read only the item (and index-backed
    // subqueries); they run first, in a materialised CTE, so the selective ones
    // — assignee GIN, date index, name trigram — bound the work. `outer`
    // predicates need the primary date/status cells, looked up afterwards with
    // one index probe per candidate.
    const candidate: SQL[] = [sql`i.archived_at is null and i.trashed_at is null`];
    const outer: SQL[] = [];
    if (!scope.includeSubitems) candidate.push(sql`i.parent_item_id is null`);
    if (scope.q) candidate.push(sql`i.name ilike ${`%${escapeLike(scope.q)}%`}`);
    // Column view permissions: cells of columns hidden from the caller never
    // assign, date, status or show assignees here.
    const hidden = await this.boardAccess.hiddenColumnIdsInAccount(auth);
    const notHidden = (col: SQL) => (hidden.length ? sql`not (${col} = any(${sql.param(hidden)}::uuid[]))` : sql`true`);
    if (assignees.length) {
      // Containment probes ride the jsonb_path_ops GIN on column_values.
      // The caller counts as assigned through their teams too (People `teamIds`).
      const teamIds = assignees.includes(auth.userId) ? await this.boardAccess.teamIdsOf(auth) : [];
      const probes = [
        ...assignees.map((id) => sql`pv.value @> ${JSON.stringify({ userIds: [id] })}::jsonb`),
        ...teamIds.map((id) => sql`pv.value @> ${JSON.stringify({ teamIds: [id] })}::jsonb`),
      ];
      candidate.push(sql`i.id in (
        select pv.item_id from column_values pv
        join columns pc on pc.id = pv.column_id and pc.type = 'people'
        where (${sql.join(probes, sql` or `)}) and ${notHidden(sql`pc.id`)}
      )`);
    }
    if (scope.done !== null) outer.push(scope.done ? sql`${IS_DONE}` : sql`not ${IS_DONE}`);
    if (scope.dateFrom || scope.dateTo) {
      const range = (expr: SQL) =>
        sql.join(
          [
            scope.dateFrom ? sql`${expr} >= ${scope.dateFrom}` : sql`true`,
            scope.dateTo ? sql`${expr} <= ${scope.dateTo}` : sql`true`,
          ],
          sql` and `,
        );
      // The exact test is on the primary date column (outer). The candidate
      // filter is a superset — any date column of a visible board in range —
      // that starts from column_values_date_idx instead of every item.
      outer.push(range(sql`(dc.value ->> 'date') collate "C"`));
      candidate.push(sql`i.id in (
        select cv.item_id from column_values cv
        where cv.column_id in (select c.id from columns c join vis on vis.id = c.board_id where c.type = 'date' and ${notHidden(sql`c.id`)})
          and ${range(sql`(cv.value ->> 'date') collate "C"`)}
      )`);
    }
    if (at) outer.push(keysetAfter(key, direction, at));

    const visibleBoards = sql.join(
      [
        sql`boards.account_id = ${auth.accountId}`,
        sql`boards.archived_at is null and boards.trashed_at is null`,
        this.boardAccess.visibleTo(auth) ?? sql`true`,
        scope.boardIds ? sql`boards.id = any(${sql.param(scope.boardIds)}::uuid[])` : sql`true`,
        scope.workspaceIds ? sql`boards.workspace_id = any(${sql.param(scope.workspaceIds)}::uuid[])` : sql`true`,
      ],
      sql` and `,
    );
    const order = direction === 'desc' ? sql`desc` : sql`asc`;

    const ctes = sql`
      vis as materialized (
        select boards.id, boards.name, boards.type, boards.workspace_id from boards where ${visibleBoards}
      ),
      prim as materialized (
        select distinct on (c.board_id, c.scope, c.type) c.id, c.board_id, c.scope, c.type, c.settings
        from columns c join vis on vis.id = c.board_id
        where c.type in ('date', 'status')
        order by c.board_id, c.scope, c.type, c.position, c.id
      ),
      cand as materialized (
        select i.id, i.name, i.board_id, i.group_id, i.parent_item_id, i.created_at, i.updated_at, i.serial,
               (case when i.parent_item_id is null then 'items' else 'subitems' end)::column_scope as scope
        from items i join vis on vis.id = i.board_id
        where ${sql.join(candidate, sql` and `)}
      )`;
    // Scalar subqueries, not joins, for the cells: one probe of
    // column_values_uq per candidate, never a hash of the whole table.
    const from = sql`
      from cand i
      join vis on vis.id = i.board_id
      left join prim dcol on dcol.board_id = i.board_id and dcol.type = 'date' and dcol.scope = i.scope
      left join prim scol on scol.board_id = i.board_id and scol.type = 'status' and scol.scope = i.scope
      cross join lateral (
        select (select cv.value from column_values cv where cv.item_id = i.id and cv.column_id = dcol.id and ${notHidden(sql`dcol.id`)}) as value
      ) dc
      cross join lateral (
        select scol.settings,
               (select cv.value from column_values cv where cv.item_id = i.id and cv.column_id = scol.id and ${notHidden(sql`scol.id`)}) as value
      ) sc`;
    const where = outer.length ? sql`where ${sql.join(outer, sql` and `)}` : sql``;

    const statement = sql`
      with ${ctes}
      select i.id, i.name, i.board_id, vis.name as board_name, vis.type as board_type, vis.workspace_id,
             w.name as workspace_name, i.group_id, g.title as group_title, g.color as group_color,
             i.parent_item_id, i.created_at, i.updated_at, i.serial,
             dc.value ->> 'date' as date,
             case when jsonb_typeof(sc.value -> 'labelId') = 'string' then sc.value ->> 'labelId' end as label_id,
             sc.settings -> 'labels' as labels,
             (
               select coalesce(array_agg(distinct u.uid), '{}')
               from column_values av
               join columns ac on ac.id = av.column_id and ac.type = 'people'
               cross join lateral jsonb_array_elements_text(
                 case when jsonb_typeof(av.value -> 'userIds') = 'array' then av.value -> 'userIds' else '[]'::jsonb end
               ) as u(uid)
               where av.item_id = i.id and ${notHidden(sql`ac.id`)}
             ) as assignee_ids,
             (${key.expr})::text as sort_key
      ${from}
      join workspaces w on w.id = vis.workspace_id
      join groups g on g.id = i.group_id
      ${where}
      order by ${key.expr} ${order} nulls last, i.id asc
      limit ${limit + 1}
    `;


    const result = await this.db.execute<Row>(statement);
    const rows = result.rows;
    const page = rows.slice(0, limit);
    const last = page[page.length - 1];
    const nextCursor = rows.length > limit && last ? encodeCursor(scope, { k: last.sort_key, id: last.id }) : null;

    let total: number | null = null;
    if (input.withTotal && !at) {
      const counted = await this.db.execute<{ n: number }>(sql`
        with ${ctes}
        select count(*)::int as n
        ${from}
        ${where}
      `);
      total = Number(counted.rows[0]?.n ?? 0);
    }

    const presented = page.map(present);
    if (options.computed !== false) await this.mergeComputed(auth, page, presented, new Set(hidden));
    return { items: presented, nextCursor, total };
  }

  /**
   * Adds computed values the way the board payload does
   * (`RelationsService.computeForItems`), for every board on the page at once:
   * one query for the boards' columns, one for the page's stored cells, then
   * the relation service's constant number of batched queries.
   */
  private async mergeComputed(auth: AuthContext, rows: Row[], out: CrossBoardItem[], hidden: Set<string>): Promise<void> {
    if (rows.length === 0) return;
    const boardIds = [...new Set(rows.map((r) => r.board_id))];
    const cols = (await this.db.select().from(columns).where(inArray(columns.boardId, boardIds))).filter((c) => !hidden.has(c.id));
    if (!hasComputedColumns(cols)) return;
    const columnsByBoard = new Map<string, typeof cols>();
    for (const c of cols) columnsByBoard.set(c.boardId, [...(columnsByBoard.get(c.boardId) ?? []), c]);
    for (const list of columnsByBoard.values()) list.sort((a, b) => a.position - b.position);

    const itemIds = rows.map((r) => r.id);
    const stored = new Map<string, Record<string, unknown>>();
    const valueRows = await this.db
      .select({ itemId: columnValues.itemId, columnId: columnValues.columnId, value: columnValues.value })
      .from(columnValues)
      .where(sql`${columnValues.itemId} = any(${sql.param(itemIds)}::uuid[])`);
    for (const v of valueRows) {
      const bag = stored.get(v.itemId) ?? {};
      bag[v.columnId] = v.value;
      stored.set(v.itemId, bag);
    }
    for (const [id, bag] of stored) stored.set(id, stripHiddenValues(bag, hidden));

    const computed = await this.relations.computeForItems(
      this.db,
      auth,
      rows.map((r) => ({
        id: r.id,
        name: r.name,
        boardId: r.board_id,
        parentItemId: r.parent_item_id,
        serial: Number(r.serial ?? 0),
        createdAt: new Date(r.created_at),
        updatedAt: new Date(r.updated_at),
      })),
      columnsByBoard,
      stored,
    );
    const computedTypes = new Map(cols.map((c) => [c.id, COMPUTED_COLUMN_TYPES.has(c.type)] as const));
    for (const item of out) {
      const values = computed.values.get(item.id) ?? {};
      item.computed = Object.fromEntries(Object.entries(values).filter(([id]) => computedTypes.get(id) && !hidden.has(id)));
      const progress = computed.childProgress.get(item.id);
      if (progress) item.childProgress = progress;
    }
  }

  /** Every match, following cursors to the end (My Work's unpaged response). */
  async all(auth: AuthContext, input: Omit<CrossBoardQuery, 'cursor' | 'limit'>): Promise<CrossBoardItem[]> {
    const out: CrossBoardItem[] = [];
    let cursor: string | undefined;
    do {
      const page = await this.query(auth, { ...input, limit: CROSS_BOARD_MAX_LIMIT, cursor }, { computed: false });
      out.push(...page.items);
      cursor = page.nextCursor ?? undefined;
    } while (cursor);
    return out;
  }
}

/** The primary status label is marked done. */
const IS_DONE = sql`exists (
  select 1 from jsonb_array_elements(
    case when jsonb_typeof(sc.settings -> 'labels') = 'array' then sc.settings -> 'labels' else '[]'::jsonb end
  ) l
  where l ->> 'id' = sc.value ->> 'labelId' and l -> 'isDone' = 'true'::jsonb
)`;

interface Key {
  expr: SQL;
  /** The cursor's text form back to a comparable value. */
  cast: (text: string) => SQL;
}

function sortKey(sort: CrossBoardSort): Key {
  switch (sort) {
    case 'date':
      return { expr: sql`((dc.value ->> 'date') collate "C")`, cast: (t) => sql`(${t}::text collate "C")` };
    case 'name':
      return { expr: sql`(lower(i.name) collate "C")`, cast: (t) => sql`(${t}::text collate "C")` };
    case 'created_at':
      return { expr: sql`extract(epoch from i.created_at)`, cast: (t) => sql`${t}::numeric` };
    case 'updated_at':
      return { expr: sql`extract(epoch from i.updated_at)`, cast: (t) => sql`${t}::numeric` };
  }
}

/** Rows after `at` in `key dir NULLS LAST, id` order. */
function keysetAfter(key: Key, direction: 'asc' | 'desc', at: At): SQL {
  const idAfter = sql`i.id > ${at.id}::uuid`;
  if (at.k === null) return sql`(${key.expr} is null and ${idAfter})`;
  const c = key.cast(at.k);
  const beyond = direction === 'desc' ? sql`${key.expr} < ${c}` : sql`${key.expr} > ${c}`;
  return sql`(${beyond} or ${key.expr} is null or (${key.expr} = ${c} and ${idAfter}))`;
}

function iso(value: Date | string): string {
  return value instanceof Date ? value.toISOString() : new Date(value).toISOString();
}

function present(row: Row): CrossBoardItem {
  const labels = Array.isArray(row.labels) ? (row.labels as Array<{ id?: unknown; label?: unknown; color?: unknown; isDone?: unknown }>) : [];
  const label = row.label_id ? labels.find((l) => l?.id === row.label_id) : undefined;
  return {
    id: row.id,
    name: row.name,
    boardId: row.board_id,
    boardName: row.board_name,
    boardType: row.board_type,
    workspaceId: row.workspace_id,
    workspaceName: row.workspace_name,
    groupId: row.group_id,
    groupTitle: row.group_title,
    groupColor: row.group_color,
    parentItemId: row.parent_item_id,
    isSubitem: row.parent_item_id !== null,
    date: row.date,
    status: label
      ? { id: String(label.id), label: String(label.label ?? ''), color: String(label.color ?? ''), isDone: label.isDone === true }
      : null,
    assigneeIds: row.assignee_ids ?? [],
    createdAt: iso(row.created_at),
    updatedAt: iso(row.updated_at),
    computed: {},
  };
}

/** Escapes LIKE wildcards so user input matches literally. */
function escapeLike(value: string): string {
  return value.replace(/[\\%_]/g, (match) => `\\${match}`);
}
