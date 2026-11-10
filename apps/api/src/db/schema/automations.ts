import { sql } from 'drizzle-orm';
import { bigint, boolean, index, integer, jsonb, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';
import { boards } from './work';

/**
 * Board automations: "When <trigger>, if <conditions>, then <actions>".
 *
 * `trigger`, `conditions` and `actions` are JSON validated by
 * `modules/automations/automation-config.ts` against the board's columns,
 * labels and groups on every save, and again before every run (a rule whose
 * references disappeared is disabled with a `disabled_reason`). Actions run
 * with the authority of `created_by_user_id`.
 */
export const automationRules = pgTable(
  'automation_rules',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    /** Denormalised `trigger.type`, so event dispatch only loads rules that can match. */
    triggerType: text('trigger_type').notNull(),
    /** `{ type, config }` — see `TriggerSpec`. */
    trigger: jsonb('trigger').notNull(),
    /** Saved-view filter shape `{ conjunction, rules }`, or null for "always". */
    conditions: jsonb('conditions'),
    /** Ordered `ActionSpec[]`. */
    actions: jsonb('actions').notNull().default([]),
    /** IANA zone for date-arrives and recurring triggers (accounts have no timezone setting yet). */
    timezone: text('timezone').notNull().default('UTC'),
    /** The recipe this rule was instantiated from, if any (for the UI's sentence rendering). */
    recipeKey: text('recipe_key'),
    enabled: boolean('enabled').notNull().default(true),
    /** Why the system turned the rule off: `invalid_config`, `creator_lost_access`, `board_inactive`. */
    disabledReason: text('disabled_reason'),
    disabledMessage: text('disabled_message'),
    /** The rule's authority: actions run as this user (re-checked before every run). */
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    updatedByUserId: uuid('updated_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    lastRunAt: timestamp('last_run_at', { withTimezone: true }),
    lastRunStatus: text('last_run_status'),
    runCount: integer('run_count').notNull().default(0),
    successCount: integer('success_count').notNull().default(0),
    failureCount: integer('failure_count').notNull().default(0),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('automation_rules_board_idx').on(t.boardId, t.triggerType),
    index('automation_rules_account_idx').on(t.accountId),
  ],
);

/**
 * One row per (rule, triggering occurrence). The unique `(rule_id,
 * trigger_key)` is what makes runs idempotent: `trigger_key` is
 * `event:<domain event id>` for event triggers, `date:<itemId>:<fireAt>` for
 * date-arrives and `schedule:<slot>` for recurring rules, so a retried or
 * duplicated job finds the existing run instead of acting twice.
 *
 * Trimmed to the newest runs per rule (older than a day beyond the cap).
 */
export const automationRuns = pgTable(
  'automation_runs',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    ruleId: uuid('rule_id')
      .notNull()
      .references(() => automationRules.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    triggerKey: text('trigger_key').notNull(),
    /** The domain event that triggered the run (event triggers only). */
    eventId: bigint('event_id', { mode: 'number' }),
    /** The item the run acted on; no FK — the log outlives deleted items. */
    itemId: uuid('item_id'),
    /** running | succeeded | failed | skipped | stopped */
    status: text('status').notNull(),
    /** For skipped/stopped: `condition`, `loop`, `rate_limited`, `creator_lost_access`, `invalid_config`, `item_gone`… */
    reason: text('reason'),
    error: text('error'),
    /** Causation depth of the triggering event (0 = caused by a person or a schedule). */
    depth: integer('depth').notNull().default(0),
    /** Number of actions finished, so a retried job resumes instead of repeating them. */
    actionsDone: integer('actions_done').notNull().default(0),
    /** Per-action outcomes `{ type, ok, error?, itemId? }`. */
    results: jsonb('results').notNull().default([]),
    startedAt: timestamp('started_at', { withTimezone: true }).notNull().defaultNow(),
    finishedAt: timestamp('finished_at', { withTimezone: true }),
  },
  (t) => [
    uniqueIndex('automation_runs_rule_key_uq').on(t.ruleId, t.triggerKey),
    index('automation_runs_rule_idx').on(t.ruleId, t.startedAt),
    index('automation_runs_board_recent_idx')
      .on(t.boardId, t.startedAt)
      .where(sql`${t.status} in ('running', 'succeeded', 'failed')`),
  ],
);
