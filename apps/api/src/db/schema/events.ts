import { sql } from 'drizzle-orm';
import { bigint, bigserial, index, integer, jsonb, pgEnum, pgTable, primaryKey, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';

/**
 * Transactional outbox. Every mutation writes its domain events in the same
 * transaction as the change itself, so an event exists if and only if the
 * change committed. Realtime fan-out, notification emails, automations and
 * webhooks all read from here (directly or through jobs) instead of being
 * called inline by the write path.
 *
 * `board_id`, `item_id` and `actor_user_id` deliberately carry no foreign
 * keys: the log must outlive what it describes (a `board.deleted` event is
 * recorded right before the board row disappears). Rows are purged by the
 * `maintenance.purge_events` recurring job.
 */
export const domainEvents = pgTable(
  'domain_events',
  {
    /** Global, monotonically assigned id (not commit-ordered — use `seq` per board). */
    id: bigserial('id', { mode: 'number' }).primaryKey(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id'),
    itemId: uuid('item_id'),
    /**
     * Gapless per-board sequence (from `boards.event_seq`), assigned under the
     * board row lock so seq N is always committed before seq N+1 is handed
     * out. Null for account-level events.
     */
    seq: bigint('seq', { mode: 'number' }),
    type: text('type').notNull(),
    payload: jsonb('payload').notNull().default({}),
    actorUserId: uuid('actor_user_id'),
    /** The `X-Client-Id` of the connection that caused the change, so realtime can skip only that one. */
    originClientId: text('origin_client_id'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex('domain_events_board_seq_uq').on(t.boardId, t.seq),
    index('domain_events_account_idx').on(t.accountId, t.createdAt),
    index('domain_events_created_idx').on(t.createdAt),
  ],
);

export const jobStatus = pgEnum('job_status', ['pending', 'running', 'done', 'dead']);

/**
 * Postgres-backed job queue. Workers claim due rows with
 * `FOR UPDATE SKIP LOCKED`, so any number of processes can drain it without
 * double-processing. Failed attempts are rescheduled with exponential
 * backoff; a job that exhausts `max_attempts` is parked as `dead`
 * (dead-letter) with its last error for inspection.
 */
export const jobs = pgTable(
  'jobs',
  {
    id: bigserial('id', { mode: 'number' }).primaryKey(),
    queue: text('queue').notNull(),
    payload: jsonb('payload').notNull().default({}),
    status: jobStatus('status').notNull().default('pending'),
    runAt: timestamp('run_at', { withTimezone: true }).notNull().defaultNow(),
    attempts: integer('attempts').notNull().default(0),
    maxAttempts: integer('max_attempts').notNull().default(5),
    /** Base delay of the exponential backoff, in milliseconds. */
    backoffMs: integer('backoff_ms').notNull().default(5_000),
    lockedBy: text('locked_by'),
    lockedUntil: timestamp('locked_until', { withTimezone: true }),
    lastError: text('last_error'),
    /** Optional idempotency key: a second enqueue with the same key is a no-op. */
    dedupeKey: text('dedupe_key'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
    completedAt: timestamp('completed_at', { withTimezone: true }),
  },
  (t) => [
    index('jobs_due_idx').on(t.status, t.runAt),
    uniqueIndex('jobs_dedupe_uq').on(t.dedupeKey).where(sql`${t.dedupeKey} is not null`),
  ],
);

/**
 * Who is looking at which board right now, one row per (connection, board).
 * Shared through the database so every API instance sees viewers connected
 * to its peers; rows are refreshed by the gateway heartbeat and ignored once
 * `last_seen_at` is stale (a crashed instance cannot clean up after itself).
 */
export const boardPresence = pgTable(
  'board_presence',
  {
    connectionId: text('connection_id').notNull(),
    boardId: uuid('board_id').notNull(),
    userId: uuid('user_id').notNull(),
    instanceId: text('instance_id').notNull(),
    lastSeenAt: timestamp('last_seen_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [primaryKey({ columns: [t.connectionId, t.boardId] }), index('board_presence_board_idx').on(t.boardId, t.lastSeenAt)],
);
