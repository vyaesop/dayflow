import { sql } from 'drizzle-orm';
import { index, pgEnum, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';
import { columns, items } from './work';

/**
 * How two items relate. Directional kinds are stored once, from the side
 * named by the kind, and shown from both sides:
 *
 * | kind        | source …           | target …              |
 * |-------------|--------------------|-----------------------|
 * | blocks      | blocks             | is blocked by         |
 * | relates_to  | relates to         | relates to            |
 * | duplicates  | duplicates         | is duplicated by      |
 * | clones      | clones             | is cloned by          |
 * | parent      | is parent of       | is child of           |
 * | connect     | links (column_id)  | is linked from        |
 *
 * `connect` rows back the Connect boards column: `column_id` is the connect
 * column on the source item's board.
 */
export const itemLinkKind = pgEnum('item_link_kind', ['blocks', 'relates_to', 'duplicates', 'clones', 'parent', 'connect']);

export const itemLinks = pgTable(
  'item_links',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    kind: itemLinkKind('kind').notNull(),
    sourceItemId: uuid('source_item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    targetItemId: uuid('target_item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    /** Set for `connect` links only: the connect-boards column on the source item's board. */
    columnId: uuid('column_id').references(() => columns.id, { onDelete: 'cascade' }),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('item_links_source_idx').on(t.sourceItemId, t.kind),
    index('item_links_target_idx').on(t.targetItemId, t.kind),
    index('item_links_column_idx').on(t.columnId),
    uniqueIndex('item_links_typed_uq')
      .on(t.kind, t.sourceItemId, t.targetItemId)
      .where(sql`${t.columnId} is null`),
    uniqueIndex('item_links_connect_uq')
      .on(t.columnId, t.sourceItemId, t.targetItemId)
      .where(sql`${t.columnId} is not null`),
    // An item has at most one parent.
    uniqueIndex('item_links_one_parent_uq')
      .on(t.targetItemId)
      .where(sql`${t.kind} = 'parent'`),
  ],
);

/**
 * Time tracking entries. A running timer has no `endedAt`; each user has at
 * most one running timer per item and column. Timestamps are written by the
 * server (timers) or validated by it (manual entries).
 */
export const timeEntries = pgTable(
  'time_entries',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    itemId: uuid('item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    columnId: uuid('column_id')
      .notNull()
      .references(() => columns.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    startedAt: timestamp('started_at', { withTimezone: true }).notNull(),
    endedAt: timestamp('ended_at', { withTimezone: true }),
    note: text('note'),
    /** `timer` (start/stop) or `manual`. */
    source: text('source').notNull().default('timer'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('time_entries_item_column_idx').on(t.itemId, t.columnId),
    index('time_entries_user_idx').on(t.userId),
    uniqueIndex('time_entries_one_running_uq')
      .on(t.itemId, t.columnId, t.userId)
      .where(sql`${t.endedAt} is null`),
  ],
);
