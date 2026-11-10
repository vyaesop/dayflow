import { BadRequestException, ConflictException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, isNull, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Tx } from '../../db/db.module';
import { columns, items, timeEntries, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService, type ItemRow } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import { bumpVersion } from '../boards/concurrency';
import { RelationsService } from './relations.service';

type ColumnRow = typeof columns.$inferSelect;

/** Longest single entry: 31 days. */
export const MAX_ENTRY_SECONDS = 31 * 86_400;
/** Clock skew tolerated for manual entries ending "now" on a client. */
const FUTURE_TOLERANCE_MS = 60_000;

export interface TimeEntryPayload {
  id: string;
  itemId: string;
  columnId: string;
  user: { userId: string; fullName: string | null };
  startedAt: string;
  endedAt: string | null;
  /** Null while running. */
  durationSeconds: number | null;
  note: string | null;
  source: string;
  running: boolean;
}

export interface ManualEntryInput {
  startedAt: string;
  endedAt?: string;
  durationSeconds?: number;
  note?: string;
}

function present(row: typeof timeEntries.$inferSelect, fullName: string | null): TimeEntryPayload {
  return {
    id: row.id,
    itemId: row.itemId,
    columnId: row.columnId,
    user: { userId: row.userId, fullName },
    startedAt: row.startedAt.toISOString(),
    endedAt: row.endedAt?.toISOString() ?? null,
    durationSeconds: row.endedAt ? Math.floor((row.endedAt.getTime() - row.startedAt.getTime()) / 1000) : null,
    note: row.note,
    source: row.source,
    running: row.endedAt === null,
  };
}

function parseInstant(value: unknown, field: string): Date {
  if (typeof value !== 'string') throw new BadRequestException(`${field} must be an ISO timestamp`);
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) throw new BadRequestException(`${field} must be an ISO timestamp`);
  return d;
}

/**
 * The Time tracking column: per-user timers (one running timer per user per
 * item and column) and manual entries. The server stamps timer start/stop
 * times; manual entries are validated (end after start, not in the future,
 * at most 31 days). Everyone who can edit the item may track time; entries
 * are edited or deleted by their owner, or by an account admin / board owner.
 */
@Injectable()
export class TimeTrackingService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly ctx: BoardContextService,
    private readonly relations: RelationsService,
  ) {}

  private async column(itemBoardId: string, columnId: string, item: ItemRow): Promise<ColumnRow> {
    const [column] = await this.db
      .select()
      .from(columns)
      .where(and(eq(columns.id, columnId), eq(columns.boardId, itemBoardId)))
      .limit(1);
    if (!column || column.type !== 'time_tracking') throw new NotFoundException('Time tracking column not found on this board');
    if (column.scope !== (item.parentItemId ? 'subitems' : 'items')) {
      throw new BadRequestException('That column belongs to the other item level');
    }
    return column;
  }

  async list(auth: AuthContext, itemId: string, columnId: string) {
    const item = await this.ctx.visibleItem(auth, itemId);
    await this.column(item.boardId, columnId, item);
    const rows = await this.db
      .select({ entry: timeEntries, fullName: userProfiles.fullName })
      .from(timeEntries)
      .leftJoin(userProfiles, eq(userProfiles.userId, timeEntries.userId))
      .where(and(eq(timeEntries.itemId, itemId), eq(timeEntries.columnId, columnId)))
      .orderBy(asc(timeEntries.startedAt));
    return { entries: rows.map((r) => present(r.entry, r.fullName)), value: await this.value(item, columnId) };
  }

  async start(auth: AuthContext, itemId: string, columnId: string) {
    const item = await this.ctx.writableItem(auth, itemId);
    const column = await this.column(item.boardId, columnId, item);
    const entry = await this.write(auth, item, column, async (tx) => {
      const [row] = await tx
        .insert(timeEntries)
        .values({ itemId, columnId, userId: auth.userId, startedAt: sql`now()`, source: 'timer' })
        .onConflictDoNothing()
        .returning();
      if (!row) throw new ConflictException('Your timer is already running on this item');
      return row;
    });
    return { entry, value: await this.value(item, columnId) };
  }

  async stop(auth: AuthContext, itemId: string, columnId: string) {
    const item = await this.ctx.writableItem(auth, itemId);
    const column = await this.column(item.boardId, columnId, item);
    const entry = await this.write(auth, item, column, async (tx) => {
      const [row] = await tx
        .update(timeEntries)
        .set({ endedAt: sql`now()`, updatedAt: new Date() })
        .where(
          and(
            eq(timeEntries.itemId, itemId),
            eq(timeEntries.columnId, columnId),
            eq(timeEntries.userId, auth.userId),
            isNull(timeEntries.endedAt),
          ),
        )
        .returning();
      if (!row) throw new ConflictException('You have no running timer on this item');
      return row;
    });
    return { entry, value: await this.value(item, columnId) };
  }

  async addManual(auth: AuthContext, itemId: string, columnId: string, input: ManualEntryInput) {
    const item = await this.ctx.writableItem(auth, itemId);
    const column = await this.column(item.boardId, columnId, item);
    const { startedAt, endedAt } = this.span(input.startedAt, input.endedAt, input.durationSeconds);
    const entry = await this.write(auth, item, column, async (tx) => {
      const [row] = await tx
        .insert(timeEntries)
        .values({ itemId, columnId, userId: auth.userId, startedAt, endedAt, note: this.note(input.note), source: 'manual' })
        .returning();
      return row;
    });
    return { entry, value: await this.value(item, columnId) };
  }

  async update(auth: AuthContext, entryId: string, input: Partial<ManualEntryInput>) {
    const { entry, item, column } = await this.ownedEntry(auth, entryId);
    const patch: Partial<typeof timeEntries.$inferInsert> = { updatedAt: new Date() };
    if (input.note !== undefined) patch.note = this.note(input.note);
    if (input.startedAt !== undefined || input.endedAt !== undefined || input.durationSeconds !== undefined) {
      if (entry.endedAt === null && input.endedAt === undefined && input.durationSeconds === undefined) {
        // A running timer may have its start corrected; it keeps running.
        const startedAt = parseInstant(input.startedAt, 'startedAt');
        if (startedAt.getTime() > Date.now() + FUTURE_TOLERANCE_MS) throw new BadRequestException('startedAt cannot be in the future');
        patch.startedAt = startedAt;
      } else {
        const span = this.span(input.startedAt ?? entry.startedAt.toISOString(), input.endedAt ?? (input.durationSeconds === undefined ? entry.endedAt?.toISOString() : undefined), input.durationSeconds);
        patch.startedAt = span.startedAt;
        patch.endedAt = span.endedAt;
      }
    }
    const updated = await this.write(auth, item, column, async (tx) => {
      const [row] = await tx.update(timeEntries).set(patch).where(eq(timeEntries.id, entryId)).returning();
      return row;
    });
    return { entry: updated, value: await this.value(item, column.id) };
  }

  async remove(auth: AuthContext, entryId: string) {
    const { item, column } = await this.ownedEntry(auth, entryId);
    await this.write(auth, item, column, async (tx) => {
      await tx.delete(timeEntries).where(eq(timeEntries.id, entryId));
      return null;
    });
    return { ok: true as const, value: await this.value(item, column.id) };
  }

  // ------------------------------------------------------------- helpers

  private note(note: string | undefined): string | null {
    if (note === undefined || note === null) return null;
    if (typeof note !== 'string') throw new BadRequestException('note must be a string');
    const trimmed = note.trim();
    if (trimmed.length > 500) throw new BadRequestException('note must be at most 500 characters');
    return trimmed || null;
  }

  /** Validates a manual span given an end or a duration. */
  private span(start: unknown, end: unknown, duration: unknown): { startedAt: Date; endedAt: Date } {
    const startedAt = parseInstant(start, 'startedAt');
    let endedAt: Date;
    if (end !== undefined && end !== null) {
      endedAt = parseInstant(end, 'endedAt');
    } else if (duration !== undefined && duration !== null) {
      if (typeof duration !== 'number' || !Number.isInteger(duration) || duration < 1) {
        throw new BadRequestException('durationSeconds must be a positive whole number');
      }
      endedAt = new Date(startedAt.getTime() + duration * 1000);
    } else {
      throw new BadRequestException('Give either endedAt or durationSeconds');
    }
    if (endedAt.getTime() <= startedAt.getTime()) throw new BadRequestException('endedAt must be after startedAt');
    if (endedAt.getTime() - startedAt.getTime() > MAX_ENTRY_SECONDS * 1000) {
      throw new BadRequestException('A time entry may be at most 31 days long');
    }
    if (endedAt.getTime() > Date.now() + FUTURE_TOLERANCE_MS) throw new BadRequestException('A time entry cannot end in the future');
    return { startedAt, endedAt };
  }

  private async ownedEntry(auth: AuthContext, entryId: string) {
    const [row] = await this.db.select().from(timeEntries).where(eq(timeEntries.id, entryId)).limit(1);
    if (!row) throw new NotFoundException('Time entry not found');
    const item = await this.ctx.writableItem(auth, row.itemId).catch(() => {
      throw new NotFoundException('Time entry not found');
    });
    const column = await this.column(item.boardId, row.columnId, item);
    if (row.userId !== auth.userId && !(await this.ctx.isBoardManager(auth, item.boardId))) {
      throw new ForbiddenException('Only the entry’s owner, board owners and admins can change it');
    }
    return { entry: row, item, column };
  }

  /** The column value for one item, as board payloads show it. */
  private async value(item: ItemRow, columnId: string): Promise<unknown> {
    const computed = await this.relations.computeForBoardItems(this.db, null, item.boardId, [item.id]);
    return computed.values.get(item.id)?.[columnId] ?? null;
  }

  /**
   * Runs an entry write in a transaction that also bumps the item's version
   * and records `cell.changed` (value = the column's new computed value) and
   * `item.updated`, like any cell write.
   */
  private async write<T extends typeof timeEntries.$inferSelect | null>(
    auth: AuthContext,
    item: ItemRow,
    column: ColumnRow,
    change: (tx: Tx) => Promise<T>,
  ): Promise<TimeEntryPayload | null> {
    return this.events.transaction(async (tx) => {
      const before = await this.relations.computeForBoardItems(tx, null, item.boardId, [item.id]);
      const updatedAt = new Date();
      const [stamped] = await tx
        .update(items)
        .set({ updatedAt, updatedByUserId: auth.userId, version: bumpVersion() })
        .where(eq(items.id, item.id))
        .returning({ version: items.version });
      const row = await change(tx);
      const after = await this.relations.computeForBoardItems(tx, null, item.boardId, [item.id]);
      const previous = (before.values.get(item.id)?.[column.id] ?? null) as Record<string, unknown> | null;
      const value = (after.values.get(item.id)?.[column.id] ?? null) as Record<string, unknown> | null;
      await this.events.recordAll(tx, auth, [
        {
          type: 'cell.changed',
          boardId: item.boardId,
          itemId: item.id,
          payload: { itemId: item.id, columnId: column.id, columnType: column.type, value, previous, version: stamped.version },
        },
        {
          type: 'item.updated',
          boardId: item.boardId,
          itemId: item.id,
          payload: { itemId: item.id, patch: { updatedAt: updatedAt.toISOString(), updatedByUserId: auth.userId, version: stamped.version } },
        },
        ...(await this.relations.staleComputedEvents(tx, [item.id])),
      ]);
      if (!row) return null;
      const [profile] = await tx.select({ fullName: userProfiles.fullName }).from(userProfiles).where(eq(userProfiles.userId, row.userId)).limit(1);
      return present(row, profile?.fullName ?? null);
    });
  }
}
