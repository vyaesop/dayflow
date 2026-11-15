import { ConflictException } from '@nestjs/common';
import { and, eq, sql } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { columns, columnValues } from '../../db/schema';
import { approvalSettingsOf } from './approval-model';

/** 409 `approval_locked`: the column is locked by a pending approval on the item. */
export function approvalLocked(columnId: string, approval: { id: string; title: string }): ConflictException {
  return new ConflictException({
    statusCode: 409,
    error: 'Conflict',
    code: 'approval_locked',
    message: `"${approval.title}" is pending approval; this column is locked until it is decided or withdrawn`,
    columnId,
    approvalColumnId: approval.id,
  });
}

/**
 * Refuses a write to `columnId` while an approval on the item that locks it
 * is pending. Called by every cell write path (ItemWritesService.writeCell),
 * inside the write's transaction after the item row is locked, so a
 * concurrent submit and edit serialize. One indexed query per write.
 */
export async function assertColumnUnlocked(
  exec: Executor,
  item: { id: string; boardId: string },
  columnId: string,
): Promise<void> {
  const pending = await exec
    .select({ id: columns.id, title: columns.title, settings: columns.settings })
    .from(columnValues)
    .innerJoin(columns, eq(columns.id, columnValues.columnId))
    .where(
      and(
        eq(columnValues.itemId, item.id),
        eq(columns.boardId, item.boardId),
        eq(columns.type, 'approval'),
        sql`${columnValues.value} @> '{"state":"pending"}'::jsonb`,
      ),
    );
  for (const approval of pending) {
    if (approvalSettingsOf(approval.settings).lockColumnIds.includes(columnId)) throw approvalLocked(columnId, approval);
  }
}
