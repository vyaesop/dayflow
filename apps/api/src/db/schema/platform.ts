import { sql } from 'drizzle-orm';
import {
  bigint,
  boolean,
  doublePrecision,
  index,
  integer,
  jsonb,
  pgTable,
  text,
  timestamp,
  uniqueIndex,
  uuid,
} from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';
import { boards } from './work';

/**
 * Developer platform: API tokens (with their rate-limit bucket), webhooks and
 * their delivery log, and board import/export runs. See
 * `apps/api/src/modules/platform` and `docs/api/platform.md`.
 */

/**
 * Personal access tokens (`dfp_…`, act as their user) and account admin
 * tokens (`dfa_…`, created by an admin, act as that admin). Only the
 * SHA-256 of the secret is stored; the secret is shown once at creation.
 *
 * The token bucket used for per-token rate limiting lives on the same row
 * (`bucket_tokens`, `bucket_refilled_at`), so authenticating and charging a
 * request is a single UPDATE … RETURNING.
 */
export const apiTokens = pgTable(
  'api_tokens',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    /** The user the token acts as (the creator, for account tokens). */
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    /** `personal` (dfp_) or `account` (dfa_). */
    kind: text('kind').notNull(),
    name: text('name').notNull(),
    tokenHash: text('token_hash').notNull(),
    /** `dfp_` / `dfa_` — for display next to `last_four`. */
    prefix: text('prefix').notNull(),
    lastFour: text('last_four').notNull(),
    scopes: text('scopes').array().notNull().default(sql`'{}'::text[]`),
    expiresAt: timestamp('expires_at', { withTimezone: true }),
    revokedAt: timestamp('revoked_at', { withTimezone: true }),
    revokedByUserId: uuid('revoked_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    lastUsedAt: timestamp('last_used_at', { withTimezone: true }),
    lastUsedIp: text('last_used_ip'),
    /** Optional per-token limits, only ever lower than the platform defaults. */
    rateLimitPerMinute: integer('rate_limit_per_minute'),
    rateLimitBurst: integer('rate_limit_burst'),
    /** Token-bucket state; null until the first request. */
    bucketTokens: doublePrecision('bucket_tokens'),
    bucketRefilledAt: timestamp('bucket_refilled_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex('api_tokens_hash_uq').on(t.tokenHash),
    index('api_tokens_account_idx').on(t.accountId, t.kind),
    index('api_tokens_user_idx').on(t.userId),
  ],
);

/**
 * Webhook endpoints. Account-scoped (`board_id` null) or board-scoped. The
 * signing secret is stored encrypted (AES-256-GCM) because signing needs the
 * plaintext; it is shown once at creation and on rotation.
 */
export const webhooks = pgTable(
  'webhooks',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id').references(() => boards.id, { onDelete: 'cascade' }),
    createdByUserId: uuid('created_by_user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    url: text('url').notNull(),
    description: text('description'),
    /** Public webhook event types, e.g. `item.created`, `status.changed`; `*` = all. */
    events: text('events').array().notNull().default(sql`'{}'::text[]`),
    secretCiphertext: text('secret_ciphertext').notNull(),
    enabled: boolean('enabled').notNull().default(true),
    /** Why it was disabled: `manual`, `failures`, `creator_inactive`. */
    disabledReason: text('disabled_reason'),
    disabledAt: timestamp('disabled_at', { withTimezone: true }),
    consecutiveFailures: integer('consecutive_failures').notNull().default(0),
    lastSuccessAt: timestamp('last_success_at', { withTimezone: true }),
    lastFailureAt: timestamp('last_failure_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('webhooks_account_idx').on(t.accountId, t.enabled), index('webhooks_board_idx').on(t.boardId)],
);

/**
 * One row per (webhook, event, event type) delivery, updated by each attempt.
 * `attempt_log` keeps the last few attempts for the delivery log UI.
 */
export const webhookDeliveries = pgTable(
  'webhook_deliveries',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    webhookId: uuid('webhook_id')
      .notNull()
      .references(() => webhooks.id, { onDelete: 'cascade' }),
    /** `domain_events.id`; null for test events. */
    eventId: bigint('event_id', { mode: 'number' }),
    eventType: text('event_type').notNull(),
    /** The exact JSON body that is signed and sent. */
    body: text('body').notNull(),
    /** pending | succeeded | failed | skipped */
    status: text('status').notNull().default('pending'),
    attempts: integer('attempts').notNull().default(0),
    lastStatusCode: integer('last_status_code'),
    lastLatencyMs: integer('last_latency_ms'),
    /** First 2 KB of the receiver's last response body. */
    lastResponse: text('last_response'),
    lastError: text('last_error'),
    attemptLog: jsonb('attempt_log').notNull().default([]),
    redeliveryOf: uuid('redelivery_of'),
    isTest: boolean('is_test').notNull().default(false),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    completedAt: timestamp('completed_at', { withTimezone: true }),
  },
  (t) => [
    index('webhook_deliveries_webhook_idx').on(t.webhookId, t.createdAt),
    uniqueIndex('webhook_deliveries_event_uq')
      .on(t.webhookId, t.eventId, t.eventType)
      .where(sql`${t.eventId} is not null and ${t.redeliveryOf} is null`),
  ],
);

/**
 * A CSV / Excel / Jira / monday import: the uploaded file (in the storage
 * driver), its preview, the confirmed mapping, and the run's progress and
 * row-level errors.
 */
export const boardImports = pgTable(
  'board_imports',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    /** csv | xlsx | jira | monday */
    source: text('source').notNull(),
    fileName: text('file_name').notNull(),
    storageKey: text('storage_key').notNull(),
    sizeBytes: integer('size_bytes').notNull(),
    /** uploaded | queued | running | completed | failed */
    status: text('status').notNull().default('uploaded'),
    preview: jsonb('preview').notNull().default({}),
    mapping: jsonb('mapping'),
    boardId: uuid('board_id').references(() => boards.id, { onDelete: 'set null' }),
    totalRows: integer('total_rows'),
    processedRows: integer('processed_rows').notNull().default(0),
    createdItems: integer('created_items').notNull().default(0),
    createdSubitems: integer('created_subitems').notNull().default(0),
    errorCount: integer('error_count').notNull().default(0),
    /** First 500 row-level errors: [{ row, column?, message }]. */
    errors: jsonb('errors').notNull().default([]),
    failureReason: text('failure_reason'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    startedAt: timestamp('started_at', { withTimezone: true }),
    completedAt: timestamp('completed_at', { withTimezone: true }),
  },
  (t) => [index('board_imports_account_idx').on(t.accountId, t.createdAt)],
);

/** An asynchronous board export; the produced file lives in the storage driver. */
export const boardExports = pgTable(
  'board_exports',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    viewId: uuid('view_id'),
    format: text('format').notNull().default('xlsx'),
    includeUpdates: boolean('include_updates').notNull().default(false),
    /** queued | running | completed | failed */
    status: text('status').notNull().default('queued'),
    fileName: text('file_name'),
    storageKey: text('storage_key'),
    sizeBytes: integer('size_bytes'),
    itemCount: integer('item_count'),
    failureReason: text('failure_reason'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    completedAt: timestamp('completed_at', { withTimezone: true }),
    /** Produced files are deleted by the cleanup job after this. */
    expiresAt: timestamp('expires_at', { withTimezone: true }),
  },
  (t) => [index('board_exports_account_idx').on(t.accountId, t.createdAt)],
);

/**
 * A board duplication too big to run inside the request (more than
 * BOARD_DUPLICATE_SYNC_MAX_ITEMS items): copied by the `boards.duplicate`
 * job. `boardId` is the copy's id, reserved up front: the board row is
 * written in the job's single transaction, so it does not exist (is hidden)
 * until the copy committed, and a failed run leaves nothing behind.
 */
export const boardDuplications = pgTable(
  'board_duplications',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    sourceBoardId: uuid('source_board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id').notNull(),
    workspaceId: uuid('workspace_id').notNull(),
    name: text('name').notNull(),
    /** structure | items | items_and_updates */
    mode: text('mode').notNull(),
    /** queued | running | completed | failed */
    status: text('status').notNull().default('queued'),
    /** What the running copy is doing: structure | items | values | updates | finishing. */
    phase: text('phase'),
    totalItems: integer('total_items').notNull().default(0),
    copiedItems: integer('copied_items').notNull().default(0),
    attempts: integer('attempts').notNull().default(0),
    failureReason: text('failure_reason'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    startedAt: timestamp('started_at', { withTimezone: true }),
    completedAt: timestamp('completed_at', { withTimezone: true }),
  },
  (t) => [index('board_duplications_account_idx').on(t.accountId, t.createdAt)],
);
