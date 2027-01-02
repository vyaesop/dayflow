import { BadRequestException, ForbiddenException, Inject, Injectable } from '@nestjs/common';
import { and, asc, desc, eq, inArray, isNull, ne, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import {
  boardAgileSettings,
  columns,
  itemFixVersions,
  itemRanks,
  items,
  itemStatusHistory,
  sprints,
  statusWorkflows,
  userProfiles,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import { BoardWritesService } from '../boards/board-writes.service';
import {
  labelIdOf,
  labelsOf,
  loadAgileSettings,
  loadCells,
  loadWorkflow,
  numberOf,
  primaryStatusColumn,
  sprintIdOf,
  typeIdOf,
  ensureRanks,
  type AgileSettings,
} from './agile-store';
import { missingRequiredColumns, normalizeItemTypes } from './item-types';
import { planRankMove } from './rank';
import { doneLabelsOf, type WorkflowConfig } from './workflow';

/**
 * Board agile settings (scrum mode, estimate field, item types), the
 * per-item agile view (type, sprint, rank, fix versions, required-column
 * flags), the ranked backlog, and status history (incl. the backfill from
 * the activity log).
 */
@Injectable()
export class AgileService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
    private readonly boardWrites: BoardWritesService,
  ) {}

  async getSettings(auth: AuthContext, boardId: string) {
    await this.ctx.visibleBoard(auth, boardId);
    return this.present(boardId);
  }

  /**
   * Board owners / admins. Turning sprints on (or defining item types)
   * adopts an existing Sprint (Type) column or creates one.
   */
  async updateSettings(
    auth: AuthContext,
    boardId: string,
    dto: { sprintsEnabled?: boolean; estimateColumnId?: string | null; statusColumnId?: string | null; itemTypes?: unknown[]; defaultItemTypeId?: string | null },
  ) {
    await this.ctx.writableBoard(auth, boardId);
    if (!(await this.ctx.isBoardManager(auth, boardId))) throw new ForbiddenException('Only board owners can change agile settings');
    const current = await loadAgileSettings(this.db, boardId);
    const boardColumns = await this.db.select().from(columns).where(eq(columns.boardId, boardId)).orderBy(asc(columns.position));
    const byId = new Map(boardColumns.map((c) => [c.id, c]));

    const next: AgileSettings = { ...current };
    if (dto.estimateColumnId !== undefined) {
      const column = dto.estimateColumnId ? byId.get(dto.estimateColumnId) : null;
      if (dto.estimateColumnId && (column?.type !== 'number' || column.scope !== 'items')) {
        throw new BadRequestException('estimateColumnId must be an item-level Number column on this board');
      }
      next.estimateColumnId = dto.estimateColumnId;
    }
    if (dto.statusColumnId !== undefined) {
      const column = dto.statusColumnId ? byId.get(dto.statusColumnId) : null;
      if (dto.statusColumnId && (column?.type !== 'status' || column.scope !== 'items')) {
        throw new BadRequestException('statusColumnId must be an item-level Status column on this board');
      }
      next.statusColumnId = dto.statusColumnId;
    }
    if (dto.itemTypes !== undefined) next.itemTypes = normalizeItemTypes(dto.itemTypes, new Set(byId.keys()));
    if (dto.defaultItemTypeId !== undefined) next.defaultItemTypeId = dto.defaultItemTypeId;
    if (next.defaultItemTypeId && !next.itemTypes.some((t) => t.id === next.defaultItemTypeId)) {
      throw new BadRequestException('defaultItemTypeId must be one of the item types');
    }
    if (dto.sprintsEnabled !== undefined) next.sprintsEnabled = dto.sprintsEnabled;

    // Columns the features need: adopt an existing one, else create it.
    const ensureColumn = async (type: 'sprint' | 'item_type', title: string, pointer: string | null) => {
      if (pointer && byId.get(pointer)?.type === type) return pointer;
      const existing = boardColumns.find((c) => c.type === type && c.scope === 'items');
      if (existing) return existing.id;
      return (await this.boardWrites.createColumn(auth, boardId, { type, title })).id;
    };
    if (next.sprintsEnabled) next.sprintColumnId = await ensureColumn('sprint', 'Sprint', next.sprintColumnId);
    if (next.itemTypes.length) next.itemTypeColumnId = await ensureColumn('item_type', 'Type', next.itemTypeColumnId);

    await this.events.transaction(async (tx) => {
      const values = {
        sprintsEnabled: next.sprintsEnabled,
        sprintColumnId: next.sprintColumnId,
        estimateColumnId: next.estimateColumnId,
        itemTypeColumnId: next.itemTypeColumnId,
        statusColumnId: next.statusColumnId,
        itemTypes: next.itemTypes,
        defaultItemTypeId: next.defaultItemTypeId,
        updatedAt: new Date(),
      };
      await tx.insert(boardAgileSettings).values({ boardId, ...values }).onConflictDoUpdate({ target: boardAgileSettings.boardId, set: values });
      if (next.sprintsEnabled) await ensureRanks(tx, boardId);
      await this.events.record(tx, auth, { type: 'board.updated', boardId, payload: { patch: { agile: 'settings' } } });
    });
    return this.present(boardId);
  }

  /**
   * Agile facts per top-level item: type, sprint, rank, estimate, status,
   * fix versions, and the required columns its type misses (grandfathered
   * items are flagged here rather than blocked).
   */
  async itemsInfo(auth: AuthContext, boardId: string) {
    await this.ctx.visibleBoard(auth, boardId);
    const settings = await loadAgileSettings(this.db, boardId);
    const rows = await this.db
      .select({ id: items.id, name: items.name, serial: items.serial, groupId: items.groupId, rank: itemRanks.rank })
      .from(items)
      .leftJoin(itemRanks, eq(itemRanks.itemId, items.id))
      .where(and(eq(items.boardId, boardId), isNull(items.parentItemId), isNull(items.archivedAt), isNull(items.trashedAt)))
      .orderBy(sql`${itemRanks.rank} asc nulls last`, asc(items.serial));
    return { settings: presentSettings(settings), items: await this.describe(this.db, settings, rows) };
  }

  /**
   * The scrum backlog: planned and active sprints (in order) with their items
   * by rank, then the backlog (items without a sprint) by rank.
   */
  async backlog(auth: AuthContext, boardId: string) {
    await this.ctx.visibleBoard(auth, boardId);
    const { items: described } = await this.itemsInfo(auth, boardId);
    const settings = await loadAgileSettings(this.db, boardId);
    const sprintRows = await this.db
      .select()
      .from(sprints)
      .where(and(eq(sprints.boardId, boardId), ne(sprints.state, 'closed')))
      .orderBy(sql`case when ${sprints.state} = 'active' then 0 else 1 end`, asc(sprints.position));
    const total = (list: typeof described) => ({
      count: list.length,
      points: list.reduce((s, i) => s + Math.max(0, i.estimate ?? 0), 0),
      unestimatedCount: list.filter((i) => i.estimate === null).length,
    });
    const openIds = new Set(sprintRows.map((s) => s.id));
    return {
      sprintsEnabled: settings.sprintsEnabled,
      sprints: sprintRows.map((s) => {
        const list = described.filter((i) => i.sprintId === s.id);
        return {
          id: s.id,
          name: s.name,
          goal: s.goal,
          state: s.state,
          startDate: s.startDate,
          endDate: s.endDate,
          capacityPoints: s.capacityPoints,
          ...total(list),
          items: list,
        };
      }),
      backlog: (() => {
        const list = described.filter((i) => !i.sprintId || !openIds.has(i.sprintId));
        // Items done in a closed sprint are history, not backlog.
        const open = list.filter((i) => !(i.sprintId && i.done));
        return { ...total(open), items: open };
      })(),
    };
  }

  /** Moves items (as a contiguous block, in the given order) in the board-wide backlog ranking. */
  async rank(auth: AuthContext, boardId: string, dto: { itemIds: string[]; afterItemId?: string | null; beforeItemId?: string }) {
    await this.ctx.writableBoard(auth, boardId);
    const ids = [...new Set(dto.itemIds)];
    const anchors = [dto.afterItemId, dto.beforeItemId].filter((id): id is string => !!id);
    if (anchors.some((a) => ids.includes(a))) throw new BadRequestException('An item cannot be ranked relative to itself');
    const found = await this.db
      .select({ id: items.id })
      .from(items)
      .where(and(eq(items.boardId, boardId), inArray(items.id, [...ids, ...anchors]), isNull(items.parentItemId), isNull(items.trashedAt)));
    if (found.length !== ids.length + anchors.length) throw new BadRequestException('Items and anchors must be top-level items on this board');

    const updated = await this.events.transaction(async (tx) => {
      // Serialise rankers per board on the settings row, then rank.
      await ensureRanks(tx, boardId);
      const ordered = await tx
        .select({ id: itemRanks.itemId, rank: itemRanks.rank })
        .from(itemRanks)
        .where(eq(itemRanks.boardId, boardId))
        .orderBy(asc(itemRanks.rank));
      const plan = planRankMove(ordered, ids, { afterId: dto.afterItemId, beforeId: dto.beforeItemId });
      for (const [itemId, rank] of plan.updates) await tx.update(itemRanks).set({ rank }).where(eq(itemRanks.itemId, itemId));
      await this.events.record(tx, auth, { type: 'board.updated', boardId, payload: { patch: { agile: 'rank', itemIds: ids } } });
      return plan;
    });
    return {
      rebalanced: updated.rebalanced,
      ranks: [...updated.updates.entries()].filter(([id]) => updated.rebalanced || ids.includes(id)).map(([itemId, rank]) => ({ itemId, rank })),
    };
  }

  async statusHistory(auth: AuthContext, itemId: string, columnId?: string) {
    const item = await this.ctx.visibleItem(auth, itemId, { includeInactive: true });
    const rows = await this.db
      .select({ h: itemStatusHistory, actorName: userProfiles.fullName })
      .from(itemStatusHistory)
      .leftJoin(userProfiles, eq(userProfiles.userId, itemStatusHistory.actorUserId))
      .where(and(eq(itemStatusHistory.itemId, item.id), columnId ? eq(itemStatusHistory.columnId, columnId) : undefined))
      .orderBy(desc(itemStatusHistory.changedAt), desc(itemStatusHistory.id))
      .limit(500);
    return rows.map(({ h, actorName }) => ({
      id: h.id,
      columnId: h.columnId,
      fromLabelId: h.fromLabelId,
      toLabelId: h.toLabelId,
      at: h.changedAt.toISOString(),
      actor: h.actorUserId ? { userId: h.actorUserId, fullName: actorName ?? '' } : null,
      source: h.source,
    }));
  }

  /** Owners/admins: imports pre-history status changes of the board from `activity_log` (idempotent). */
  async backfillHistory(auth: AuthContext, boardId: string) {
    await this.ctx.writableBoard(auth, boardId);
    if (!(await this.ctx.isBoardManager(auth, boardId))) throw new ForbiddenException('Only board owners can backfill history');
    const inserted = await backfillStatusHistory(this.db, boardId);
    return { inserted };
  }

  // ---------------------------------------------------------------- helpers

  private async present(boardId: string) {
    const settings = await loadAgileSettings(this.db, boardId);
    const workflowRows = await this.db
      .select({ columnId: statusWorkflows.columnId, config: statusWorkflows.config })
      .from(statusWorkflows)
      .where(eq(statusWorkflows.boardId, boardId));
    const statusColumn = await primaryStatusColumn(this.db, boardId, settings);
    return {
      boardId,
      ...presentSettings(settings),
      reportStatusColumnId: statusColumn?.id ?? null,
      doneLabelIds: statusColumn ? doneLabelsOf(await loadWorkflow(this.db, statusColumn), labelsOf(statusColumn)) : [],
      workflows: workflowRows.map((w) => ({ columnId: w.columnId, workflow: w.config as WorkflowConfig })),
    };
  }

  private async describe(
    exec: Executor,
    settings: AgileSettings,
    rows: Array<{ id: string; name: string; serial: number; groupId: string; rank: number | null }>,
  ) {
    const statusColumn = await primaryStatusColumn(exec, settings.boardId, settings);
    const done = new Set(statusColumn ? doneLabelsOf(await loadWorkflow(exec, statusColumn), labelsOf(statusColumn)) : []);
    const requiredIds = settings.itemTypes.flatMap((t) => t.requiredColumnIds);
    const columnIds = [
      ...new Set([settings.itemTypeColumnId, settings.sprintColumnId, settings.estimateColumnId, statusColumn?.id, ...requiredIds]),
    ].filter((id): id is string => !!id);
    const ids = rows.map((r) => r.id);
    const [cells, versions] = await Promise.all([
      loadCells(exec, ids, columnIds),
      ids.length ? exec.select().from(itemFixVersions).where(inArray(itemFixVersions.itemId, ids)) : Promise.resolve([]),
    ]);
    return rows.map((r) => {
      const bag = cells.get(r.id) ?? new Map<string, Record<string, unknown>>();
      const typeId = settings.itemTypeColumnId ? typeIdOf(bag.get(settings.itemTypeColumnId)) : null;
      const statusLabelId = statusColumn ? labelIdOf(bag.get(statusColumn.id)) : null;
      const type = settings.itemTypes.find((t) => t.id === typeId);
      return {
        itemId: r.id,
        name: r.name,
        serial: r.serial,
        groupId: r.groupId,
        rank: r.rank,
        typeId,
        sprintId: settings.sprintColumnId ? sprintIdOf(bag.get(settings.sprintColumnId)) : null,
        estimate: settings.estimateColumnId ? numberOf(bag.get(settings.estimateColumnId)) : null,
        statusLabelId,
        done: statusLabelId !== null && done.has(statusLabelId),
        fixVersionIds: versions.filter((v) => v.itemId === r.id).map((v) => v.releaseId),
        missingRequiredColumnIds: missingRequiredColumns(type, new Set(bag.keys())),
      };
    });
  }
}

function presentSettings(s: AgileSettings) {
  return {
    sprintsEnabled: s.sprintsEnabled,
    sprintColumnId: s.sprintColumnId,
    estimateColumnId: s.estimateColumnId,
    itemTypeColumnId: s.itemTypeColumnId,
    statusColumnId: s.statusColumnId,
    itemTypes: s.itemTypes,
    defaultItemTypeId: s.defaultItemTypeId,
  };
}

/**
 * Status history from `activity_log` (`column_value_changed` on status
 * columns), for changes made before history was recorded. Only entries older
 * than an item's first recorded change are imported, so nothing is counted
 * twice; `activity_log_id` makes reruns no-ops. The same statement (without
 * the board filter) ships as custom SQL in the migration.
 */
export async function backfillStatusHistory(exec: Executor, boardId: string | null): Promise<number> {
  const result = await exec.execute(sql`
    insert into ${itemStatusHistory} (board_id, item_id, column_id, from_label_id, to_label_id, actor_user_id, source, activity_log_id, changed_at)
    select a.board_id, a.item_id, c.id, a.payload->'from'->>'labelId', a.payload->'to'->>'labelId', a.actor_user_id, 'backfill', a.id, a.created_at
    from activity_log a
    join ${columns} c on c.id::text = a.payload->>'columnId' and c.type = 'status'
    join ${items} i on i.id = a.item_id
    where a.event = 'column_value_changed'
      and (${boardId}::uuid is null or a.board_id = ${boardId}::uuid)
      and (a.payload->'from'->>'labelId') is distinct from (a.payload->'to'->>'labelId')
      and not exists (select 1 from ${itemStatusHistory} h where h.activity_log_id = a.id)
      and a.created_at < coalesce(
        (select min(h.changed_at) from ${itemStatusHistory} h
          where h.item_id = a.item_id and h.column_id = c.id and h.source <> 'backfill'),
        'infinity'::timestamptz)
    on conflict do nothing
  `);
  return result.rowCount ?? 0;
}
