import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, inArray, isNull } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { boards, itemFixVersions, items, releases } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import { positionAtEnd } from '../boards/positioning';
import { conflict, labelIdOf, labelsOf, loadAgileSettings, loadCells, loadWorkflow, primaryStatusColumn, typeIdOf, unprocessable } from './agile-store';
import { dayKey } from './reports';
import { doneLabelsOf } from './workflow';

type ReleaseRow = typeof releases.$inferSelect;

/**
 * Releases (versions) per board and items' fix versions (many-to-many).
 * Releasing a version with unresolved items requires choosing what happens
 * to them: move to another version, remove the fix version, or keep.
 */
@Injectable()
export class ReleasesService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
  ) {}

  async list(auth: AuthContext, boardId: string) {
    await this.ctx.visibleBoard(auth, boardId);
    const rows = await this.db.select().from(releases).where(eq(releases.boardId, boardId)).orderBy(asc(releases.position));
    const progress = await this.progress(this.db, boardId, rows.map((r) => r.id));
    return rows.map((r) => present(r, progress.get(r.id)));
  }

  async create(auth: AuthContext, boardId: string, dto: { name: string; description?: string; startDate?: string; releaseDate?: string }) {
    await this.ctx.writableBoard(auth, boardId);
    checkDates(dto.startDate, dto.releaseDate);
    const row = await this.events.transaction(async (tx) => {
      const existing = await tx.select({ position: releases.position, name: releases.name }).from(releases).where(eq(releases.boardId, boardId));
      if (existing.some((r) => r.name.toLowerCase() === dto.name.trim().toLowerCase())) {
        throw conflict('release_name_taken', `A version named "${dto.name.trim()}" already exists on this board`);
      }
      const [created] = await tx
        .insert(releases)
        .values({
          boardId,
          name: dto.name.trim(),
          description: dto.description?.trim() || null,
          startDate: dto.startDate ?? null,
          releaseDate: dto.releaseDate ?? null,
          position: positionAtEnd(existing.map((r) => r.position)),
          createdByUserId: auth.userId,
        })
        .returning();
      await this.announce(tx, auth, boardId, 'release.created', created.id);
      return created;
    });
    return present(row, undefined);
  }

  async update(
    auth: AuthContext,
    releaseId: string,
    dto: { name?: string; description?: string | null; startDate?: string | null; releaseDate?: string | null },
  ) {
    const release = await this.writableRelease(auth, releaseId);
    const patch: Partial<typeof releases.$inferInsert> = { updatedAt: new Date() };
    if (dto.name !== undefined) patch.name = dto.name.trim();
    if (dto.description !== undefined) patch.description = dto.description?.trim() || null;
    if (dto.startDate !== undefined) patch.startDate = dto.startDate;
    if (dto.releaseDate !== undefined) patch.releaseDate = dto.releaseDate;
    checkDates(patch.startDate ?? release.startDate ?? undefined, patch.releaseDate ?? release.releaseDate ?? undefined);
    const row = await this.events.transaction(async (tx) => {
      try {
        const [updated] = await tx.update(releases).set(patch).where(eq(releases.id, releaseId)).returning();
        await this.announce(tx, auth, release.boardId, 'release.updated', releaseId);
        return updated;
      } catch (err) {
        if ((err as { code?: string }).code === '23505') throw conflict('release_name_taken', 'A version with that name already exists');
        throw err;
      }
    });
    const progress = await this.progress(this.db, row.boardId, [row.id]);
    return present(row, progress.get(row.id));
  }

  async remove(auth: AuthContext, releaseId: string) {
    const release = await this.writableRelease(auth, releaseId);
    await this.events.transaction(async (tx) => {
      await tx.delete(releases).where(eq(releases.id, releaseId));
      await this.announce(tx, auth, release.boardId, 'release.deleted', releaseId);
    });
    return { ok: true as const };
  }

  /** Replaces an item's fix versions. */
  async setFixVersions(auth: AuthContext, itemId: string, releaseIds: string[]) {
    const item = await this.ctx.writableItem(auth, itemId);
    if (item.parentItemId) throw new BadRequestException('Fix versions belong to top-level items');
    const ids = [...new Set(releaseIds)];
    if (ids.length) {
      const found = await this.db.select({ id: releases.id }).from(releases).where(and(eq(releases.boardId, item.boardId), inArray(releases.id, ids)));
      if (found.length !== ids.length) throw new BadRequestException('Some versions are not on this board');
    }
    await this.events.transaction(async (tx) => {
      await tx.delete(itemFixVersions).where(eq(itemFixVersions.itemId, itemId));
      if (ids.length) await tx.insert(itemFixVersions).values(ids.map((releaseId) => ({ itemId, releaseId })));
      await this.events.record(tx, auth, { type: 'board.updated', boardId: item.boardId, payload: { patch: { agile: 'fixVersions', itemIds: [itemId] } } });
    });
    return { itemId, releaseIds: ids };
  }

  async addItems(auth: AuthContext, releaseId: string, itemIds: string[]) {
    const release = await this.writableRelease(auth, releaseId);
    const ids = await this.liveTopLevel(release.boardId, itemIds);
    await this.events.transaction(async (tx) => {
      await tx.insert(itemFixVersions).values(ids.map((itemId) => ({ itemId, releaseId }))).onConflictDoNothing();
      await this.events.record(tx, auth, { type: 'board.updated', boardId: release.boardId, payload: { patch: { agile: 'fixVersions', itemIds: ids } } });
    });
    return { affected: ids.length };
  }

  async removeItems(auth: AuthContext, releaseId: string, itemIds: string[]) {
    const release = await this.writableRelease(auth, releaseId);
    await this.events.transaction(async (tx) => {
      await tx.delete(itemFixVersions).where(and(eq(itemFixVersions.releaseId, releaseId), inArray(itemFixVersions.itemId, itemIds)));
      await this.events.record(tx, auth, { type: 'board.updated', boardId: release.boardId, payload: { patch: { agile: 'fixVersions', itemIds } } });
    });
    return { affected: itemIds.length };
  }

  /**
   * Release notes: the version's items grouped by item type (in the board's
   * type order, untyped last) with their status, plus a Markdown rendering.
   */
  async notes(auth: AuthContext, releaseId: string) {
    const release = await this.visibleRelease(auth, releaseId);
    const settings = await loadAgileSettings(this.db, release.boardId);
    const entries = await this.entries(this.db, release);
    const groups = [
      ...settings.itemTypes.map((t) => ({ typeId: t.id as string | null, name: t.name, icon: t.icon, color: t.color })),
      { typeId: null, name: 'Other', icon: 'task', color: 'grey' },
    ]
      .map((g) => ({ ...g, items: entries.filter((e) => (settings.itemTypes.some((t) => t.id === e.typeId) ? e.typeId : null) === g.typeId) }))
      .filter((g) => g.items.length);
    const lines = [`# ${release.name}${release.releaseDate ? ` (${release.releaseDate})` : ''}`, ''];
    if (release.description) lines.push(release.description, '');
    for (const group of groups) {
      lines.push(`## ${group.name}`, '');
      for (const e of group.items) lines.push(`- ${e.name} (#${e.serial})${e.status ? ` — ${e.status.label}` : ''}`);
      lines.push('');
    }
    return {
      release: present(release, undefined),
      totals: { items: entries.length, done: entries.filter((e) => e.done).length },
      groups,
      markdown: lines.join('\n').trimEnd() + '\n',
    };
  }

  /**
   * Marks the version released. Unresolved (not done) items need a decision:
   * `unresolved: 'move'` (to `moveToReleaseId`), `'remove'` or `'keep'`;
   * without one the call answers 422 `release_has_unresolved_items` listing them.
   */
  async release(
    auth: AuthContext,
    releaseId: string,
    dto: { releaseDate?: string; unresolved?: 'move' | 'remove' | 'keep'; moveToReleaseId?: string },
  ) {
    const release = await this.writableRelease(auth, releaseId);
    if (release.released) throw unprocessable('release_already_released', 'This version is already released');
    const unresolved = (await this.entries(this.db, release)).filter((e) => !e.done);
    if (unresolved.length && !dto.unresolved) {
      throw unprocessable('release_has_unresolved_items', `${unresolved.length} item(s) in this version are not done`, {
        unresolvedItems: unresolved.map((e) => ({ itemId: e.itemId, name: e.name, serial: e.serial, status: e.status })),
        options: ['move', 'remove', 'keep'],
      });
    }
    if (dto.unresolved === 'move') {
      if (!dto.moveToReleaseId || dto.moveToReleaseId === releaseId) throw new BadRequestException('moveToReleaseId must name another version');
      const [target] = await this.db
        .select({ released: releases.released })
        .from(releases)
        .where(and(eq(releases.id, dto.moveToReleaseId), eq(releases.boardId, release.boardId)))
        .limit(1);
      if (!target) throw new BadRequestException('moveToReleaseId is not a version on this board');
      if (target.released) throw unprocessable('release_already_released', 'Cannot move items into a released version');
    }
    const ids = unresolved.map((e) => e.itemId);
    const row = await this.events.transaction(async (tx) => {
      if (ids.length && dto.unresolved !== 'keep') {
        await tx.delete(itemFixVersions).where(and(eq(itemFixVersions.releaseId, releaseId), inArray(itemFixVersions.itemId, ids)));
        if (dto.unresolved === 'move') {
          await tx.insert(itemFixVersions).values(ids.map((itemId) => ({ itemId, releaseId: dto.moveToReleaseId! }))).onConflictDoNothing();
        }
      }
      const [updated] = await tx
        .update(releases)
        .set({ released: true, releasedAt: new Date(), releaseDate: dto.releaseDate ?? release.releaseDate ?? dayKey(new Date()), updatedAt: new Date() })
        .where(eq(releases.id, releaseId))
        .returning();
      await this.announce(tx, auth, release.boardId, 'release.released', releaseId);
      return updated;
    });
    const progress = await this.progress(this.db, row.boardId, [row.id]);
    return { release: present(row, progress.get(row.id)), unresolvedItemIds: ids, unresolved: ids.length ? dto.unresolved : null };
  }

  async unrelease(auth: AuthContext, releaseId: string) {
    const release = await this.writableRelease(auth, releaseId);
    const row = await this.events.transaction(async (tx) => {
      const [updated] = await tx.update(releases).set({ released: false, releasedAt: null, updatedAt: new Date() }).where(eq(releases.id, releaseId)).returning();
      await this.announce(tx, auth, release.boardId, 'release.unreleased', releaseId);
      return updated;
    });
    return present(row, undefined);
  }

  // ---------------------------------------------------------------- helpers

  /** Live items of a version with type, status label and done-ness. */
  private async entries(exec: Executor, release: ReleaseRow) {
    const settings = await loadAgileSettings(exec, release.boardId);
    const rows = await exec
      .select({ id: items.id, name: items.name, serial: items.serial })
      .from(itemFixVersions)
      .innerJoin(items, eq(itemFixVersions.itemId, items.id))
      .where(and(eq(itemFixVersions.releaseId, release.id), isNull(items.trashedAt), isNull(items.archivedAt)))
      .orderBy(asc(items.serial));
    const statusColumn = await primaryStatusColumn(exec, release.boardId, settings);
    const labels = statusColumn ? labelsOf(statusColumn) : [];
    const done = new Set(statusColumn ? doneLabelsOf(await loadWorkflow(exec, statusColumn), labels) : []);
    const columnIds = [statusColumn?.id, settings.itemTypeColumnId].filter((id): id is string => !!id);
    const cells = await loadCells(exec, rows.map((r) => r.id), columnIds);
    return rows.map((r) => {
      const bag = cells.get(r.id);
      const labelId = statusColumn ? labelIdOf(bag?.get(statusColumn.id)) : null;
      const label = labels.find((l) => l.id === labelId);
      return {
        itemId: r.id,
        name: r.name,
        serial: r.serial,
        typeId: settings.itemTypeColumnId ? typeIdOf(bag?.get(settings.itemTypeColumnId)) : null,
        status: label ? { labelId: label.id, label: label.label, color: label.color } : null,
        done: labelId !== null && done.has(labelId),
      };
    });
  }

  private async progress(exec: Executor, boardId: string, releaseIds: string[]) {
    const out = new Map<string, { itemCount: number; doneCount: number }>();
    if (!releaseIds.length) return out;
    const rows = await exec.select().from(releases).where(and(eq(releases.boardId, boardId), inArray(releases.id, releaseIds)));
    for (const row of rows) {
      const entries = await this.entries(exec, row);
      out.set(row.id, { itemCount: entries.length, doneCount: entries.filter((e) => e.done).length });
    }
    return out;
  }

  private async liveTopLevel(boardId: string, itemIds: string[]): Promise<string[]> {
    const ids = [...new Set(itemIds)];
    const rows = await this.db
      .select({ id: items.id, parentItemId: items.parentItemId })
      .from(items)
      .where(and(eq(items.boardId, boardId), inArray(items.id, ids), isNull(items.trashedAt)));
    if (rows.length !== ids.length) throw new BadRequestException('Some items are not on this board');
    if (rows.some((r) => r.parentItemId)) throw new BadRequestException('Fix versions belong to top-level items');
    return ids;
  }

  private async visibleRelease(auth: AuthContext, releaseId: string): Promise<ReleaseRow> {
    const [row] = await this.db
      .select({ release: releases })
      .from(releases)
      .innerJoin(boards, eq(releases.boardId, boards.id))
      .where(and(eq(releases.id, releaseId), eq(boards.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Version not found');
    await this.ctx.visibleBoard(auth, row.release.boardId);
    return row.release;
  }

  private async writableRelease(auth: AuthContext, releaseId: string): Promise<ReleaseRow> {
    const release = await this.visibleRelease(auth, releaseId);
    await this.ctx.writableBoard(auth, release.boardId);
    return release;
  }

  private async announce(tx: Executor, auth: AuthContext, boardId: string, change: string, releaseId: string): Promise<void> {
    await this.events.record(tx, auth, { type: 'board.updated', boardId, payload: { patch: { agile: change, releaseId } } });
  }
}

function present(row: ReleaseRow, progress: { itemCount: number; doneCount: number } | undefined) {
  return {
    id: row.id,
    boardId: row.boardId,
    name: row.name,
    description: row.description,
    startDate: row.startDate,
    releaseDate: row.releaseDate,
    released: row.released,
    releasedAt: row.releasedAt?.toISOString() ?? null,
    position: row.position,
    itemCount: progress?.itemCount ?? 0,
    doneCount: progress?.doneCount ?? 0,
  };
}

function checkDates(start?: string | null, end?: string | null): void {
  if (start && end && start > end) throw new BadRequestException('startDate must not be after releaseDate');
}
