import { index, jsonb, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';

/**
 * Solution packs installed in an account (see docs/api/solution-packs.md).
 * One row per (account, pack id): the installed version and the mapping of
 * the pack's symbolic keys to the rows the install created, which is what an
 * upgrade uses to tell "already there" from "new in this version".
 */
export const installedPacks = pgTable(
  'installed_packs',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    packId: text('pack_id').notNull(),
    name: text('name').notNull(),
    version: text('version').notNull(),
    /** The installed version's manifest, as shipped. */
    manifest: jsonb('manifest').notNull(),
    /** `{ workspaces, folders, teams, boards, columns, groups, views, automations }`, each `{ <key>: <id> }`. */
    mapping: jsonb('mapping').notNull().default({}),
    installedByUserId: uuid('installed_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    installedAt: timestamp('installed_at', { withTimezone: true }).notNull().defaultNow(),
    upgradedByUserId: uuid('upgraded_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    upgradedAt: timestamp('upgraded_at', { withTimezone: true }),
  },
  (t) => [uniqueIndex('installed_packs_account_pack_uq').on(t.accountId, t.packId), index('installed_packs_account_idx').on(t.accountId)],
);
