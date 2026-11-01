import { ConflictException } from '@nestjs/common';
import { and, eq, sql, type SQL } from 'drizzle-orm';
import { items } from '../../db/schema';
import type { ItemPayload } from './presenters';

/**
 * Optimistic concurrency for items. Every write to an item or its cells bumps
 * `items.version`; renames and cell writes may carry the version the client
 * last saw (`expectedVersion`), and the write only applies if it still
 * matches. The check is the `WHERE version = $expected` of the same UPDATE
 * that bumps it, so two racing writers cannot both pass.
 */

/** Thrown inside a write transaction when the item moved on; rolls it back. */
export class StaleVersionError extends Error {
  constructor(readonly itemId: string) {
    super(`Item ${itemId} was modified concurrently`);
  }
}

/** `version = version + 1`, for every UPDATE that changes an item or its cells. */
export const bumpVersion = (): SQL => sql`${items.version} + 1`;

/** WHERE clause for the item, plus the version guard when the caller sent one. */
export function itemVersionGuard(itemId: string, expectedVersion: number | undefined): SQL {
  return expectedVersion === undefined
    ? eq(items.id, itemId)
    : and(eq(items.id, itemId), eq(items.version, expectedVersion))!;
}

/** The 409 body: the item as it is now, so the client can reconcile without another round trip. */
export function staleVersionConflict(item: ItemPayload): ConflictException {
  return new ConflictException({
    statusCode: 409,
    error: 'Conflict',
    code: 'stale_version',
    message: 'Someone else changed this item — reload and try again',
    item,
  });
}
