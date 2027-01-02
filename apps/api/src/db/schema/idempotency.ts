import { index, integer, jsonb, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';

/**
 * Idempotency keys (`Idempotency-Key` request header, see
 * docs/architecture/offline.md). One row per (account, user, key): the hash
 * of the request it was first used with and, once that request finished, the
 * response to replay. A row without `status_code` is a request still in
 * flight. Rows expire after 24 hours (`idempotency.purge` job).
 */
export const idempotencyKeys = pgTable(
  'idempotency_keys',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    key: text('key').notNull(),
    /** `METHOD path` the key was first used on (for diagnostics; part of the hash). */
    route: text('route').notNull(),
    /** sha256 over method, path, query and body (or uploaded file bytes). */
    requestHash: text('request_hash').notNull(),
    /** Null while the first request is still running. */
    statusCode: integer('status_code'),
    responseBody: jsonb('response_body'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
  },
  (t) => [
    uniqueIndex('idempotency_keys_account_user_key_uq').on(t.accountId, t.userId, t.key),
    index('idempotency_keys_expires_idx').on(t.expiresAt),
  ],
);
