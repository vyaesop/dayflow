import { boolean, index, jsonb, pgTable, text, timestamp, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';

/**
 * Cross-board dashboards. `widgets` holds only configuration (see
 * modules/dashboards/widgets.ts); the numbers are computed per viewer from
 * the boards that viewer can see.
 */
export const dashboards = pgTable(
  'dashboards',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    /** Null once the creator is gone; admins then manage it. */
    ownerUserId: uuid('owner_user_id').references(() => users.id, { onDelete: 'set null' }),
    /** Shared with every non-guest member (read-only), or private to the owner. */
    isShared: boolean('is_shared').notNull().default(false),
    widgets: jsonb('widgets').notNull().default([]),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('dashboards_account_idx').on(t.accountId)],
);
