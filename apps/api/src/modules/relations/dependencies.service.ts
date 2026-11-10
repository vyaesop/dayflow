import { BadRequestException, Injectable } from '@nestjs/common';
import { and, eq, inArray, sql } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { activityLog, columns, columnValues, items, itemLinks } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { EventInput } from '../events/event-types';
import { bumpVersion } from '../boards/concurrency';
import {
  addDaysIso,
  conflictingBlockers,
  daysBetween,
  planDependencyShift,
  shiftCell,
  spanOfCell,
  type Span,
} from './dependency-shift';

type ColumnRow = typeof columns.$inferSelect;

interface ItemRef {
  id: string;
  boardId: string;
  parentItemId: string | null;
}

function settingsOf(column: { settings: unknown }): Record<string, unknown> {
  const s = column.settings;
  return typeof s === 'object' && s !== null ? (s as Record<string, unknown>) : {};
}

/**
 * Dependency column behaviour on writes. The column itself is a view over
 * same-board `blocks` links (see LinksService); this service enforces its
 * mode when dates move:
 *
 * - `none` / `flexible`: nothing is enforced; flexible surfaces conflicts in
 *   the read value (`conflicts`).
 * - `strict`: a dependent's date may not start before a blocker ends (400),
 *   and moving a blocker shifts its dependents (transitively) to keep the
 *   gap — in the same transaction, as ordinary recorded cell changes.
 *
 * Shift writes return their events instead of recording them so callers can
 * record every event after all row writes (item locks before board locks).
 */
@Injectable()
export class DependenciesService {
  /** Strict dependency columns on a board that schedule by `dateColumnId`. */
  private async strictColumns(exec: Executor, boardId: string, dateColumnId?: string): Promise<ColumnRow[]> {
    const rows = await exec
      .select()
      .from(columns)
      .where(and(eq(columns.boardId, boardId), eq(columns.type, 'dependency')));
    return rows.filter((c) => {
      const s = settingsOf(c);
      return s.mode === 'strict' && typeof s.dateColumnId === 'string' && (!dateColumnId || s.dateColumnId === dateColumnId);
    });
  }

  /** dependent → blockers, for live top-level items of one board. */
  async boardBlockers(exec: Executor, boardId: string): Promise<Map<string, string[]>> {
    const rows = await exec.execute<{ source: string; target: string }>(sql`
      select l.source_item_id as source, l.target_item_id as target
      from ${itemLinks} l
      join ${items} s on s.id = l.source_item_id
      join ${items} t on t.id = l.target_item_id
      where l.kind = 'blocks' and s.board_id = ${boardId} and t.board_id = ${boardId}
        and s.archived_at is null and s.trashed_at is null
        and t.archived_at is null and t.trashed_at is null`);
    const out = new Map<string, string[]>();
    for (const r of rowsOf<{ source: string; target: string }>(rows)) {
      const list = out.get(r.target) ?? [];
      list.push(r.source);
      out.set(r.target, list);
    }
    return out;
  }

  private async spans(exec: Executor, column: ColumnRow, itemIds: string[]): Promise<Map<string, { span: Span | null; value: Record<string, unknown> | null }>> {
    const out = new Map<string, { span: Span | null; value: Record<string, unknown> | null }>();
    if (itemIds.length === 0) return out;
    const rows = await exec
      .select({ itemId: columnValues.itemId, value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.columnId, column.id), inArray(columnValues.itemId, itemIds)));
    for (const id of itemIds) out.set(id, { span: null, value: null });
    for (const r of rows) {
      const value = r.value as Record<string, unknown> | null;
      out.set(r.itemId, { span: spanOfCell(column.type, value), value });
    }
    return out;
  }

  /**
   * Refuses a direct date write that would start a dependent before one of
   * its blockers ends, when a strict dependency column schedules by `column`.
   */
  async assertDateAllowed(exec: Executor, item: ItemRef, column: ColumnRow, next: Record<string, unknown> | null): Promise<void> {
    if (item.parentItemId || (column.type !== 'date' && column.type !== 'timeline') || !next) return;
    const strict = await this.strictColumns(exec, item.boardId, column.id);
    if (strict.length === 0) return;
    const span = spanOfCell(column.type, next);
    if (!span) return;
    const blockers = (await this.boardBlockers(exec, item.boardId)).get(item.id) ?? [];
    if (blockers.length === 0) return;
    const spans = await this.spans(exec, column, blockers);
    const conflicts = conflictingBlockers(span, blockers, new Map([...spans].map(([id, s]) => [id, s.span])));
    if (conflicts.length) {
      const [blocker] = await exec.select({ name: items.name }).from(items).where(eq(items.id, conflicts[0])).limit(1);
      const end = spans.get(conflicts[0])?.span?.end;
      throw new BadRequestException(
        `Strict dependency: this item cannot start before "${blocker?.name ?? 'its blocker'}" ends (${end})`,
      );
    }
  }

  /** After `item`'s date moved from `previous` to `next`, shifts its dependents (strict mode). */
  async afterDateWrite(
    exec: Executor,
    auth: AuthContext,
    item: ItemRef,
    column: ColumnRow,
    previous: Record<string, unknown> | null,
    next: Record<string, unknown> | null,
  ): Promise<EventInput[]> {
    if (item.parentItemId || (column.type !== 'date' && column.type !== 'timeline')) return [];
    if ((await this.strictColumns(exec, item.boardId, column.id)).length === 0) return [];
    const before = spanOfCell(column.type, previous);
    const after = spanOfCell(column.type, next);
    if (!after || (before && before.start === after.start && before.end === after.end)) return [];
    return this.cascade(exec, auth, item.boardId, column, item.id, before, after);
  }

  /**
   * Makes a dependent satisfy its strict blockers (used when a blocks link is
   * added): moves it to start when its last blocker ends, then cascades.
   */
  async enforceDependent(exec: Executor, auth: AuthContext, boardId: string, dependentId: string): Promise<EventInput[]> {
    const strict = await this.strictColumns(exec, boardId);
    const events: EventInput[] = [];
    for (const dep of strict) {
      const [column] = await exec
        .select()
        .from(columns)
        .where(and(eq(columns.id, settingsOf(dep).dateColumnId as string), eq(columns.boardId, boardId)))
        .limit(1);
      if (!column || (column.type !== 'date' && column.type !== 'timeline')) continue;
      const blockers = (await this.boardBlockers(exec, boardId)).get(dependentId) ?? [];
      const spans = await this.spans(exec, column, [dependentId, ...blockers]);
      const own = spans.get(dependentId);
      if (!own?.span || !own.value) continue;
      const ends = blockers.map((b) => spans.get(b)?.span?.end).filter((e): e is string => !!e);
      if (ends.length === 0) continue;
      const minStart = ends.reduce((m, e) => (e > m ? e : m));
      if (own.span.start >= minStart) continue;
      const days = daysBetween(own.span.start, minStart);
      const after: Span = { start: minStart, end: addDaysIso(own.span.end, days) };
      events.push(...(await this.writeShifted(exec, auth, boardId, column, [{ itemId: dependentId, value: own.value, days }])));
      events.push(...(await this.cascade(exec, auth, boardId, column, dependentId, own.span, after)));
    }
    return events;
  }

  private async cascade(
    exec: Executor,
    auth: AuthContext,
    boardId: string,
    column: ColumnRow,
    changedId: string,
    before: Span | null,
    after: Span,
  ): Promise<EventInput[]> {
    const blockersOf = await this.boardBlockers(exec, boardId);
    const ids = new Set<string>();
    for (const [dependent, blockers] of blockersOf) {
      ids.add(dependent);
      for (const b of blockers) ids.add(b);
    }
    ids.delete(changedId);
    const current = await this.spans(exec, column, [...ids]);
    const plan = planDependencyShift({
      changedId,
      before,
      after,
      spans: new Map([...current].map(([id, s]) => [id, s.span])),
      blockersOf,
    });
    if (plan.length === 0) return [];
    return this.writeShifted(
      exec,
      auth,
      boardId,
      column,
      plan.map((p) => ({ itemId: p.itemId, value: current.get(p.itemId)!.value!, days: p.days })),
    );
  }

  /** Writes shifted date cells as ordinary changes; returns their events. */
  private async writeShifted(
    exec: Executor,
    auth: AuthContext,
    boardId: string,
    column: ColumnRow,
    shifts: Array<{ itemId: string; value: Record<string, unknown>; days: number }>,
  ): Promise<EventInput[]> {
    const events: EventInput[] = [];
    const updatedAt = new Date();
    // Item rows in id order, so two cascades cannot lock each other's items in opposite orders.
    for (const shift of [...shifts].sort((a, b) => a.itemId.localeCompare(b.itemId))) {
      const [stamped] = await exec
        .update(items)
        .set({ updatedAt, updatedByUserId: auth.userId, version: bumpVersion() })
        .where(and(eq(items.id, shift.itemId), itemIsLive()))
        .returning({ version: items.version });
      if (!stamped) continue;
      const next = shiftCell(column.type, shift.value, shift.days);
      await exec
        .insert(columnValues)
        .values({ itemId: shift.itemId, columnId: column.id, value: next, updatedByUserId: auth.userId })
        .onConflictDoUpdate({
          target: [columnValues.itemId, columnValues.columnId],
          set: { value: next, updatedByUserId: auth.userId, updatedAt },
        });
      await exec.insert(activityLog).values({
        boardId,
        itemId: shift.itemId,
        actorUserId: auth.userId,
        event: 'column_value_changed',
        payload: { columnId: column.id, columnTitle: column.title, from: shift.value, to: next, reason: 'dependency_shift' },
      });
      events.push(
        {
          type: 'cell.changed',
          boardId,
          itemId: shift.itemId,
          payload: {
            itemId: shift.itemId,
            columnId: column.id,
            columnType: column.type,
            value: next,
            previous: shift.value,
            version: stamped.version,
          },
        },
        {
          type: 'item.updated',
          boardId,
          itemId: shift.itemId,
          payload: {
            itemId: shift.itemId,
            patch: { updatedAt: updatedAt.toISOString(), updatedByUserId: auth.userId, version: stamped.version },
          },
        },
      );
    }
    return events;
  }
}

function rowsOf<T>(result: unknown): T[] {
  const r = result as { rows?: T[] } | T[];
  return Array.isArray(r) ? r : (r.rows ?? []);
}
