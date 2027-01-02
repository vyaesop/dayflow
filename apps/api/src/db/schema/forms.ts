import { boolean, doublePrecision, index, integer, jsonb, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';
import { boards, boardViews } from './work';

/**
 * Public forms (docs/api/forms.md): one row per `form` board view. The
 * share token is the capability in `/f/<token>`; rotating it replaces the
 * row's token. The per-form submission bucket lives on the row (like API
 * tokens); per-IP buckets are in `rate_limit_buckets`.
 */
export const boardForms = pgTable(
  'board_forms',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    viewId: uuid('view_id')
      .notNull()
      .references(() => boardViews.id, { onDelete: 'cascade' }),
    /** 32 random bytes, base64url (256 bits). */
    token: text('token').notNull(),
    /** { title, description, questions[], groupId, thankYouMessage, showLogo, allowFiles, maxUploadMb } — see forms.schema.ts. */
    config: jsonb('config').notNull().default({}),
    isOpen: boolean('is_open').notNull().default(true),
    closesAt: timestamp('closes_at', { withTimezone: true }),
    requireSignIn: boolean('require_sign_in').notNull().default(false),
    submissionCount: integer('submission_count').notNull().default(0),
    lastSubmittedAt: timestamp('last_submitted_at', { withTimezone: true }),
    /** Per-form token bucket; null until the first submission. */
    bucketTokens: doublePrecision('bucket_tokens'),
    bucketRefilledAt: timestamp('bucket_refilled_at', { withTimezone: true }),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex('board_forms_token_idx').on(t.token),
    uniqueIndex('board_forms_view_idx').on(t.viewId),
    index('board_forms_account_idx').on(t.accountId),
  ],
);

/**
 * Generic Postgres token buckets for unauthenticated endpoints (public form
 * submissions per IP). Not tenant data: the key is an opaque string such as
 * `form-ip:<formId>:<sha256(ip)>` — no raw IP is stored. Rows idle for a day
 * are deleted opportunistically.
 */
export const rateLimitBuckets = pgTable(
  'rate_limit_buckets',
  {
    key: text('key').primaryKey(),
    tokens: doublePrecision('tokens').notNull(),
    refilledAt: timestamp('refilled_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('rate_limit_buckets_refilled_idx').on(t.refilledAt)],
);
