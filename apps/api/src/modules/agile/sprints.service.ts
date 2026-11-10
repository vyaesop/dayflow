import { BadRequestException, Inject, Injectable } from '@nestjs/common';
import { and, asc, eq, inArray, isNull, ne, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { columnValues, items, sprints, sprintScopeChanges } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import { ItemWritesService } from '../boards/item-writes.service';
import { positionAtEnd } from '../boards/positioning';
import { conflict, labelIdOf, labelsOf, loadAgileSettings, loadCells, loadWorkflow, numberOf, primaryStatusColumn, unprocessable, type AgileSettings } from './agile-store';
import { dayKey } from './reports';
import { ReportsService, type SprintRow } from './reports.service';
import { doneLabelsOf } from './workflow';

/**
 * Sprints on scrum boards. An item's sprint is its `sprint` column cell
 * (backlog = empty), so assigning one is an ordinary cell write — through
 * `ItemWritesService.writeCellsInTx`, which validates the sprint and records
 * scope changes while the sprint is active.
 *
 * Lifecycle: planned → active (start: one per board, scope snapshot taken)
 * → closed (complete: report cached, unfinished items moved to the backlog,
 * a planned sprint or a new one).
 */
@Injectable()
export class SprintsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
    private readonly itemWrites: ItemWritesService,
    private readonly reports: ReportsService,
  ) {}

  async list(auth: AuthContext, boardId: string, options: { includeClosed?: boolean } = {}) {
    await this.ctx.visibleBoard(auth, boardId);
    const rows = await this.db
      .select()
      .from(sprints)
      .where(and(eq(sprints.boardId, boardId), options.includeClosed ? undefined : ne(sprints.state, 'closed')))
      .orderBy(asc(sprints.position));
    const stats = await this.sprintStats(this.db, boardId, rows.map((r) => r.id));
    return rows.map((r) => this.present(r, stats.get(r.id)));
  }

  async get(auth: AuthContext, sprintId: string) {
    const sprint = await this.reports.visibleSprint(auth, sprintId);
    const stats = await this.sprintStats(this.db, sprint.boardId, [sprint.id]);
    return this.present(sprint, stats.get(sprint.id));
  }

  async create(
    auth: AuthContext,
    boardId: string,
    dto: { name?: string; goal?: string; startDate?: string; endDate?: string; capacityPoints?: number },
  ) {
    await this.ctx.writableBoard(auth, boardId);
    await this.requireSprints(boardId);
    checkDates(dto.startDate, dto.endDate);
    const row = await this.events.transaction(async (tx) => {
      const created = await this.insertSprint(tx, auth, boardId, dto);
      await this.announce(tx, auth, boardId, 'sprint.created', created.id);
      return created;
    });
    return this.present(row, undefined);
  }

  async update(
    auth: AuthContext,
    sprintId: string,
    dto: { name?: string; goal?: string | null; startDate?: string | null; endDate?: string | null; capacityPoints?: number | null },
  ) {
    const sprint = await this.writableSprint(auth, sprintId);
    if (sprint.state === 'closed') throw unprocessable('sprint_closed', 'Closed sprints cannot be edited', { sprintId });
    const patch: Partial<typeof sprints.$inferInsert> = { updatedAt: new Date() };
    if (dto.name !== undefined) patch.name = dto.name.trim();
    if (dto.goal !== undefined) patch.goal = dto.goal?.trim() || null;
    if (dto.startDate !== undefined) patch.startDate = dto.startDate;
    if (dto.endDate !== undefined) patch.endDate = dto.endDate;
    if (dto.capacityPoints !== undefined) patch.capacityPoints = dto.capacityPoints;
    checkDates(patch.startDate ?? sprint.startDate ?? undefined, patch.endDate ?? sprint.endDate ?? undefined);
    if (sprint.state === 'active' && patch.endDate === null) throw new BadRequestException('An active sprint needs an end date');
    const row = await this.events.transaction(async (tx) => {
      const [updated] = await tx.update(sprints).set(patch).where(eq(sprints.id, sprintId)).returning();
      await this.announce(tx, auth, sprint.boardId, 'sprint.updated', sprintId);
      return updated;
    });
    const stats = await this.sprintStats(this.db, row.boardId, [row.id]);
    return this.present(row, stats.get(row.id));
  }

  /** Planned sprints only; their items go back to the backlog. */
  async remove(auth: AuthContext, sprintId: string) {
    const sprint = await this.writableSprint(auth, sprintId);
    if (sprint.state !== 'planned') throw unprocessable('sprint_not_planned', 'Only planned sprints can be deleted', { sprintId });
    const settings = await loadAgileSettings(this.db, sprint.boardId);
    await this.events.transaction(async (tx) => {
      const members = await this.memberIds(tx, settings, sprintId);
      await this.itemWrites.writeCellsInTx(
        tx,
        auth,
        sprint.boardId,
        members.map((itemId) => ({ itemId, columnId: settings.sprintColumnId!, value: null })),
      );
      await tx.delete(sprints).where(eq(sprints.id, sprintId));
      await this.announce(tx, auth, sprint.boardId, 'sprint.deleted', sprintId);
    });
    return { ok: true as const };
  }

  async addItems(auth: AuthContext, sprintId: string, itemIds: string[]) {
    const sprint = await this.writableSprint(auth, sprintId);
    if (sprint.state === 'closed') throw unprocessable('sprint_closed', 'Closed sprints cannot take new items', { sprintId });
    return this.setSprintOf(auth, sprint.boardId, itemIds, sprintId);
  }

  /** Back to the backlog. */
  async removeItems(auth: AuthContext, sprintId: string, itemIds: string[]) {
    const sprint = await this.writableSprint(auth, sprintId);
    const settings = await loadAgileSettings(this.db, sprint.boardId);
    const cells = await loadCells(this.db, itemIds, settings.sprintColumnId ? [settings.sprintColumnId] : []);
    const inSprint = itemIds.filter((id) => cells.get(id)?.get(settings.sprintColumnId!)?.sprintId === sprintId);
    return this.setSprintOf(auth, sprint.boardId, inSprint, null);
  }

  /** Starts a planned sprint: one active sprint per board; takes the committed-scope snapshot. */
  async start(auth: AuthContext, sprintId: string, dto: { startDate?: string; endDate?: string }) {
    const sprint = await this.writableSprint(auth, sprintId);
    if (sprint.state !== 'planned') throw unprocessable('sprint_not_planned', 'Only planned sprints can be started', { sprintId });
    const startDate = dto.startDate ?? sprint.startDate ?? dayKey(new Date());
    const endDate = dto.endDate ?? sprint.endDate;
    if (!endDate) throw new BadRequestException('Set an end date to start the sprint');
    checkDates(startDate, endDate);
    const [active] = await this.db
      .select({ id: sprints.id, name: sprints.name })
      .from(sprints)
      .where(and(eq(sprints.boardId, sprint.boardId), eq(sprints.state, 'active')))
      .limit(1);
    if (active) throw conflict('sprint_already_active', `"${active.name}" is still running — complete it first`, { activeSprintId: active.id });
    const settings = await loadAgileSettings(this.db, sprint.boardId);

    try {
      await this.events.transaction(async (tx) => {
        const now = new Date();
        const [updated] = await tx
          .update(sprints)
          .set({ state: 'active', startDate, endDate, startedAt: now, updatedAt: now })
          .where(and(eq(sprints.id, sprintId), eq(sprints.state, 'planned')))
          .returning({ id: sprints.id });
        if (!updated) throw conflict('sprint_state_changed', 'The sprint changed meanwhile — reload');
        const members = await this.memberIds(tx, settings, sprintId);
        const points = await this.estimates(tx, settings, members);
        if (members.length) {
          await tx.insert(sprintScopeChanges).values(
            members.map((itemId) => ({ sprintId, itemId, kind: 'committed', points: points.get(itemId) ?? null, actorUserId: auth.userId, at: now })),
          );
        }
        const committedPoints = members.reduce((sum, id) => sum + Math.max(0, points.get(id) ?? 0), 0);
        await tx
          .update(sprints)
          .set({ committed: { count: members.length, points: committedPoints, itemIds: members } })
          .where(eq(sprints.id, sprintId));
        await this.announce(tx, auth, sprint.boardId, 'sprint.started', sprintId);
      });
    } catch (err) {
      // The partial unique index is the real guard against two concurrent starts.
      if ((err as { code?: string }).code === '23505') throw conflict('sprint_already_active', 'Another sprint is already active on this board');
      throw err;
    }
    return this.get(auth, sprintId);
  }

  /**
   * Closes the active sprint: caches its report (committed vs completed,
   * burndown in points and count) and moves every unfinished item to
   * `moveOpenItemsTo` — 'backlog', 'new_sprint' or a planned sprint's id.
   * Done items stay in the closed sprint.
   */
  async complete(auth: AuthContext, sprintId: string, dto: { moveOpenItemsTo: string }) {
    const sprint = await this.writableSprint(auth, sprintId);
    if (sprint.state !== 'active') throw unprocessable('sprint_not_active', 'Only the active sprint can be completed', { sprintId });
    const settings = await loadAgileSettings(this.db, sprint.boardId);
    const target = dto.moveOpenItemsTo;
    if (target !== 'backlog' && target !== 'new_sprint') {
      const [next] = await this.db
        .select({ state: sprints.state })
        .from(sprints)
        .where(and(eq(sprints.id, target), eq(sprints.boardId, sprint.boardId)))
        .limit(1);
      if (!next) throw new BadRequestException('moveOpenItemsTo is not a sprint on this board');
      if (next.state !== 'planned') throw unprocessable('sprint_not_planned', 'Unfinished items can only move to a planned sprint');
    }

    const result = await this.events.transaction(async (tx) => {
      const now = new Date();
      const [locked] = await tx
        .update(sprints)
        .set({ state: 'closed', completedAt: now, updatedAt: now })
        .where(and(eq(sprints.id, sprintId), eq(sprints.state, 'active')))
        .returning();
      if (!locked) throw conflict('sprint_state_changed', 'The sprint changed meanwhile — reload');
      const report = await this.reports.computeSprintReport(tx, locked, now);
      await tx.update(sprints).set({ report }).where(eq(sprints.id, sprintId));

      // Unfinished = still assigned to the sprint and not done (whether or not
      // it was in the tracked scope, e.g. assigned before tracking existed).
      const members = await this.memberIds(tx, settings, sprintId);
      const done = await this.doneItemIds(tx, sprint.boardId, settings, members);
      const open = members.filter((id) => !done.has(id));
      let targetSprintId: string | null = null;
      if (open.length && target === 'new_sprint') targetSprintId = (await this.insertSprint(tx, auth, sprint.boardId, {})).id;
      else if (target !== 'backlog' && target !== 'new_sprint') targetSprintId = target;
      await this.itemWrites.writeCellsInTx(
        tx,
        auth,
        sprint.boardId,
        open.map((itemId) => ({ itemId, columnId: settings.sprintColumnId!, value: targetSprintId ? { sprintId: targetSprintId } : null })),
        { mode: 'automation' },
      );
      await this.announce(tx, auth, sprint.boardId, 'sprint.completed', sprintId);
      return { report, open, targetSprintId };
    });

    return {
      sprint: await this.get(auth, sprintId),
      committed: { points: result.report.points.committed, count: result.report.count.committed },
      completed: { points: result.report.points.completedAtEnd, count: result.report.count.completedAtEnd },
      movedItemIds: result.open,
      movedTo: result.targetSprintId ? { sprintId: result.targetSprintId } : 'backlog',
    };
  }

  // ---------------------------------------------------------------- helpers

  private async setSprintOf(auth: AuthContext, boardId: string, itemIds: string[], sprintId: string | null) {
    const settings = await this.requireSprints(boardId);
    const ids = [...new Set(itemIds)];
    const rows = ids.length
      ? await this.db
          .select({ id: items.id, parentItemId: items.parentItemId })
          .from(items)
          .where(and(eq(items.boardId, boardId), inArray(items.id, ids), isNull(items.archivedAt), isNull(items.trashedAt)))
      : [];
    if (rows.length !== ids.length) throw new BadRequestException('Some items are not live items on this board');
    if (rows.some((r) => r.parentItemId)) throw new BadRequestException('Subitems follow their parent; put the parent in the sprint');
    await this.events.transaction(async (tx) => {
      await this.itemWrites.writeCellsInTx(
        tx,
        auth,
        boardId,
        ids.map((itemId) => ({ itemId, columnId: settings.sprintColumnId!, value: sprintId ? { sprintId } : null })),
      );
      await this.announce(tx, auth, boardId, 'sprint.items', sprintId);
    });
    return { affected: ids.length };
  }

  private async requireSprints(boardId: string): Promise<AgileSettings> {
    const settings = await loadAgileSettings(this.db, boardId);
    if (!settings.sprintsEnabled || !settings.sprintColumnId) {
      throw unprocessable('sprints_not_enabled', 'Turn on sprints for this board first (PATCH /boards/:id/agile {sprintsEnabled:true})');
    }
    return settings;
  }

  private async insertSprint(
    tx: Executor,
    auth: AuthContext,
    boardId: string,
    dto: { name?: string; goal?: string; startDate?: string; endDate?: string; capacityPoints?: number },
  ): Promise<SprintRow> {
    const existing = await tx.select({ position: sprints.position }).from(sprints).where(eq(sprints.boardId, boardId));
    const [created] = await tx
      .insert(sprints)
      .values({
        boardId,
        name: dto.name?.trim() || `Sprint ${existing.length + 1}`,
        goal: dto.goal?.trim() || null,
        startDate: dto.startDate ?? null,
        endDate: dto.endDate ?? null,
        capacityPoints: dto.capacityPoints ?? null,
        position: positionAtEnd(existing.map((s) => s.position)),
        createdByUserId: auth.userId,
      })
      .returning();
    return created;
  }

  /** Live top-level items whose sprint cell is `sprintId`. */
  private async memberIds(exec: Executor, settings: AgileSettings, sprintId: string): Promise<string[]> {
    if (!settings.sprintColumnId) return [];
    const rows = await exec
      .select({ id: items.id })
      .from(items)
      .innerJoin(columnValues, and(eq(columnValues.itemId, items.id), eq(columnValues.columnId, settings.sprintColumnId)))
      .where(and(sql`${columnValues.value}->>'sprintId' = ${sprintId}`, isNull(items.trashedAt), isNull(items.parentItemId)))
      .orderBy(asc(items.serial));
    return rows.map((r) => r.id);
  }

  private async estimates(exec: Executor, settings: AgileSettings, itemIds: string[]): Promise<Map<string, number | null>> {
    const out = new Map<string, number | null>();
    if (!settings.estimateColumnId) return out;
    const cells = await loadCells(exec, itemIds, [settings.estimateColumnId]);
    for (const id of itemIds) out.set(id, numberOf(cells.get(id)?.get(settings.estimateColumnId)));
    return out;
  }

  private async doneItemIds(exec: Executor, boardId: string, settings: AgileSettings, itemIds: string[]): Promise<Set<string>> {
    const column = await primaryStatusColumn(exec, boardId, settings);
    if (!column) return new Set();
    const done = new Set(doneLabelsOf(await loadWorkflow(exec, column), labelsOf(column)));
    const cells = await loadCells(exec, itemIds, [column.id]);
    return new Set(itemIds.filter((id) => {
      const label = labelIdOf(cells.get(id)?.get(column.id));
      return label !== null && done.has(label);
    }));
  }

  /** Per sprint: items, points, done items/points (current cells). */
  private async sprintStats(exec: Executor, boardId: string, sprintIds: string[]) {
    const out = new Map<string, { itemCount: number; points: number; doneCount: number; donePoints: number; unestimated: number }>();
    if (!sprintIds.length) return out;
    const settings = await loadAgileSettings(exec, boardId);
    if (!settings.sprintColumnId) return out;
    const rows = await exec
      .select({ id: items.id, sprintId: sql<string>`${columnValues.value}->>'sprintId'` })
      .from(items)
      .innerJoin(columnValues, and(eq(columnValues.itemId, items.id), eq(columnValues.columnId, settings.sprintColumnId)))
      .where(and(eq(items.boardId, boardId), isNull(items.trashedAt), isNull(items.parentItemId)));
    const ids = rows.filter((r) => sprintIds.includes(r.sprintId)).map((r) => r.id);
    const [points, done] = await Promise.all([this.estimates(exec, settings, ids), this.doneItemIds(exec, boardId, settings, ids)]);
    for (const sprintId of sprintIds) out.set(sprintId, { itemCount: 0, points: 0, doneCount: 0, donePoints: 0, unestimated: 0 });
    for (const row of rows) {
      const stat = out.get(row.sprintId);
      if (!stat) continue;
      const p = points.get(row.id) ?? null;
      stat.itemCount += 1;
      stat.points += Math.max(0, p ?? 0);
      if (p === null) stat.unestimated += 1;
      if (done.has(row.id)) {
        stat.doneCount += 1;
        stat.donePoints += Math.max(0, p ?? 0);
      }
    }
    return out;
  }

  private present(
    sprint: SprintRow,
    stats: { itemCount: number; points: number; doneCount: number; donePoints: number; unestimated: number } | undefined,
  ) {
    const s = stats ?? { itemCount: 0, points: 0, doneCount: 0, donePoints: 0, unestimated: 0 };
    const committed = sprint.committed as { count: number; points: number } | null;
    return {
      id: sprint.id,
      boardId: sprint.boardId,
      name: sprint.name,
      goal: sprint.goal,
      state: sprint.state,
      startDate: sprint.startDate,
      endDate: sprint.endDate,
      startedAt: sprint.startedAt?.toISOString() ?? null,
      completedAt: sprint.completedAt?.toISOString() ?? null,
      position: sprint.position,
      capacityPoints: sprint.capacityPoints,
      committed: committed ? { count: committed.count, points: committed.points } : null,
      itemCount: s.itemCount,
      points: s.points,
      unestimatedCount: s.unestimated,
      doneCount: s.doneCount,
      donePoints: s.donePoints,
      /** Points over capacity (0 when within it or no capacity set). */
      overCapacityBy: sprint.capacityPoints !== null && s.points > sprint.capacityPoints ? s.points - sprint.capacityPoints : 0,
    };
  }

  private async writableSprint(auth: AuthContext, sprintId: string): Promise<SprintRow> {
    const sprint = await this.reports.visibleSprint(auth, sprintId);
    await this.ctx.writableBoard(auth, sprint.boardId);
    return sprint;
  }

  private async announce(tx: Executor, auth: AuthContext, boardId: string, change: string, sprintId: string | null): Promise<void> {
    await this.events.record(tx, auth, { type: 'board.updated', boardId, payload: { patch: { agile: change, sprintId } } });
  }
}

function checkDates(start?: string | null, end?: string | null): void {
  if (start && end && start > end) throw new BadRequestException('startDate must not be after endDate');
}
