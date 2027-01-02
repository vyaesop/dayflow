import { ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, inArray, isNull, or, sql, type SQL } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import { boards, columns, columnValues, dashboards, items, userProfiles } from '../../db/schema';
import { BoardAccessService } from '../access/board-access.service';
import { ItemQueryService } from '../query/item-query.service';
import { computeWidget, needsItems, parseWidgets, type ColumnTotal, type Widget, type WidgetData } from './widgets';

type Row = typeof dashboards.$inferSelect;

export interface DashboardPayload {
  id: string;
  name: string;
  ownerUserId: string | null;
  isShared: boolean;
  canEdit: boolean;
  widgets: Widget[];
  updatedAt: string;
}

/**
 * Cross-board dashboards: private to their owner, or shared read-only with
 * every non-guest member. The configuration is shared, the numbers are not:
 * `data` counts only boards and columns the viewer can see.
 */
@Injectable()
export class DashboardsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
    private readonly itemQuery: ItemQueryService,
  ) {}

  async list(auth: AuthContext): Promise<DashboardPayload[]> {
    const rows = await this.db
      .select()
      .from(dashboards)
      .where(this.readable(auth))
      .orderBy(asc(sql`lower(${dashboards.name})`), asc(dashboards.id));
    return rows.map((r) => present(auth, r));
  }

  async get(auth: AuthContext, id: string): Promise<DashboardPayload> {
    return present(auth, await this.find(auth, id));
  }

  async create(auth: AuthContext, dto: { name: string; isShared?: boolean; widgets?: unknown }): Promise<DashboardPayload> {
    // Viewers are read-only and guests only see boards they were invited to.
    if (auth.role === 'viewer' || auth.role === 'guest') throw new ForbiddenException('Your role cannot create dashboards');
    const [row] = await this.db
      .insert(dashboards)
      .values({
        accountId: auth.accountId,
        ownerUserId: auth.userId,
        name: dto.name.trim(),
        isShared: dto.isShared ?? false,
        widgets: parseWidgets(dto.widgets ?? []),
      })
      .returning();
    return present(auth, row);
  }

  async update(auth: AuthContext, id: string, dto: { name?: string; isShared?: boolean; widgets?: unknown }): Promise<DashboardPayload> {
    await this.findEditable(auth, id);
    const [row] = await this.db
      .update(dashboards)
      .set({
        updatedAt: new Date(),
        ...(dto.name !== undefined && { name: dto.name.trim() }),
        ...(dto.isShared !== undefined && { isShared: dto.isShared }),
        ...(dto.widgets !== undefined && { widgets: parseWidgets(dto.widgets) }),
      })
      .where(and(eq(dashboards.id, id), eq(dashboards.accountId, auth.accountId)))
      .returning();
    if (!row) throw new NotFoundException('Dashboard not found');
    return present(auth, row);
  }

  async remove(auth: AuthContext, id: string): Promise<{ ok: true }> {
    await this.findEditable(auth, id);
    await this.db.delete(dashboards).where(and(eq(dashboards.id, id), eq(dashboards.accountId, auth.accountId)));
    return { ok: true };
  }

  /** Every widget's numbers, as this viewer may see them. `today` is the viewer's own day. */
  async data(auth: AuthContext, id: string, today?: string): Promise<{ widgets: WidgetData[] }> {
    const widgets = (await this.find(auth, id)).widgets as Widget[];
    if (widgets.length === 0) return { widgets: [] };

    const wanted = [...new Set(widgets.flatMap((w) => w.boardIds))];
    const visible = await this.db
      .select({ id: boards.id })
      .from(boards)
      .where(and(eq(boards.accountId, auth.accountId), boardIsLive(), inArray(boards.id, wanted), this.boardAccess.visibleTo(auth)));
    const visibleBoardIds = new Set(visible.map((b) => b.id));

    const itemBoards = [...new Set(widgets.filter(needsItems).flatMap((w) => w.boardIds))].filter((b) => visibleBoardIds.has(b));
    const columnIds = [...new Set(widgets.flatMap((w) => w.columnIds ?? []))];
    const [rows, totals] = await Promise.all([
      itemBoards.length ? this.itemQuery.all(auth, { boardIds: itemBoards, includeSubitems: false }) : [],
      this.totals(auth, columnIds, [...visibleBoardIds]),
    ]);
    const names = await this.names(widgets.some((w) => w.groupBy === 'person') ? rows.flatMap((r) => r.assigneeIds) : []);

    const input = { visibleBoardIds, items: rows, totals, names, today: today ?? new Date().toISOString().slice(0, 10) };
    return { widgets: widgets.map((w) => computeWidget(w, input)) };
  }

  /** Sum and count of number columns over live top-level items, skipping columns hidden from the caller. */
  private async totals(auth: AuthContext, columnIds: string[], boardIds: string[]): Promise<Map<string, ColumnTotal>> {
    if (columnIds.length === 0 || boardIds.length === 0) return new Map();
    const hidden = new Set(await this.boardAccess.hiddenColumnIdsInAccount(auth));
    const ids = columnIds.filter((c) => !hidden.has(c));
    if (ids.length === 0) return new Map();
    const rows = await this.db
      .select({
        columnId: columns.id,
        boardId: columns.boardId,
        sum: sql<string>`sum((${columnValues.value} ->> 'number')::numeric)`,
        count: sql<number>`count(*)::int`,
      })
      .from(columnValues)
      .innerJoin(columns, eq(columns.id, columnValues.columnId))
      .innerJoin(items, eq(items.id, columnValues.itemId))
      .where(
        and(
          inArray(columns.id, ids),
          inArray(columns.boardId, boardIds),
          eq(columns.type, 'number'),
          isNull(items.parentItemId),
          itemIsLive(),
          sql`jsonb_typeof(${columnValues.value} -> 'number') = 'number'`,
        ),
      )
      .groupBy(columns.id, columns.boardId);
    return new Map(rows.map((r) => [r.columnId, { boardId: r.boardId, sum: Number(r.sum), count: r.count }]));
  }

  private async names(userIds: string[]): Promise<Map<string, string>> {
    const ids = [...new Set(userIds)];
    if (ids.length === 0) return new Map();
    const rows = await this.db
      .select({ id: userProfiles.userId, name: userProfiles.fullName })
      .from(userProfiles)
      .where(inArray(userProfiles.userId, ids));
    return new Map(rows.map((r) => [r.id, r.name]));
  }

  /** The caller's own dashboards plus shared ones; guests never see shared ones. */
  private readable(auth: AuthContext): SQL | undefined {
    const mine = eq(dashboards.ownerUserId, auth.userId);
    return and(eq(dashboards.accountId, auth.accountId), auth.role === 'guest' ? mine : or(mine, eq(dashboards.isShared, true)));
  }

  private async find(auth: AuthContext, id: string): Promise<Row> {
    const [row] = await this.db.select().from(dashboards).where(and(eq(dashboards.id, id), this.readable(auth))).limit(1);
    if (!row) throw new NotFoundException('Dashboard not found');
    return row;
  }

  private async findEditable(auth: AuthContext, id: string): Promise<void> {
    if (!canEdit(auth, await this.find(auth, id))) {
      throw new ForbiddenException('Only the owner or an admin can change this dashboard');
    }
  }
}

/** Owners edit their own; admins also manage shared ones. Read-only roles never write. */
function canEdit(auth: AuthContext, row: Row): boolean {
  if (auth.role === 'viewer' || auth.role === 'guest') return false;
  return row.ownerUserId === auth.userId || (row.isShared && auth.role === 'admin');
}

function present(auth: AuthContext, row: Row): DashboardPayload {
  return {
    id: row.id,
    name: row.name,
    ownerUserId: row.ownerUserId,
    isShared: row.isShared,
    canEdit: canEdit(auth, row),
    widgets: row.widgets as Widget[],
    updatedAt: row.updatedAt.toISOString(),
  };
}
