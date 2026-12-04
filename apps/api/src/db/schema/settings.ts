import { jsonb, pgTable, timestamp, uuid } from 'drizzle-orm/pg-core';
import { users } from './auth';
import { accounts } from './accounts';

/**
 * Per-organisation (account) configuration: branding, terminology overrides,
 * locale defaults and feature flags. One row per account, created on first
 * save; a missing row means "all defaults". Each section is a JSON document
 * validated by `modules/settings/settings.schema.ts` — unknown keys never
 * reach the table.
 */
export const accountSettings = pgTable('account_settings', {
  accountId: uuid('account_id')
    .primaryKey()
    .references(() => accounts.id, { onDelete: 'cascade' }),
  /** { displayName, logoUrl, primaryColor, accentColor, loginMessage } — all nullable. */
  branding: jsonb('branding').notNull().default({}),
  /** { <locale>: { <noun>: { singular?, plural? } } } — only the overrides. */
  terminology: jsonb('terminology').notNull().default({}),
  /** { defaultLanguage, timezone, calendar, weekStart, dateFormat, numberFormat, currency } — only the set keys. */
  locale: jsonb('locale').notNull().default({}),
  /** { <feature>: boolean } — a missing key means enabled. */
  features: jsonb('features').notNull().default({}),
  /** { tileUrl, tileAttribution, maxZoom, wmsUrl, wmsLayers } — only the set keys (docs/api/maps.md). */
  maps: jsonb('maps').notNull().default({}),
  updatedByUserId: uuid('updated_by_user_id').references(() => users.id, { onDelete: 'set null' }),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});
