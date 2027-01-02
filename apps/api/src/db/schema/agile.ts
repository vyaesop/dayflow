import { sql } from 'drizzle-orm';
import {
  bigserial,
  boolean,
  date,
  doublePrecision,
  index,
  jsonb,
  pgEnum,
  pgTable,
  primaryKey,
  text,
  timestamp,
  uniqueIndex,
  uuid,
} from 'drizzle-orm/pg-core';
import { users } from './auth';
import { boards, columns, items } from './work';

/**
 * Jira-style agile features layered on boards: status workflows, item types,
 * sprints with a ranked backlog, releases (fix versions), and the status
 * history the reports are computed from. See `docs/api/agile.md`.
 */

/**
 * Board-level agile configuration, one row per board that has any of it.
 * Column pointers are nulled when the column is deleted, which switches the
 * corresponding feature off rather than failing every write.
 */
export const boardAgileSettings = pgTable('board_agile_settings', {
  boardId: uuid('board_id')
    .primaryKey()
    .references(() => boards.id, { onDelete: 'cascade' }),
  /** Scrum mode: sprints + backlog. Kanban boards leave this off. */
  sprintsEnabled: boolean('sprints_enabled').notNull().default(false),
  /** The `sprint` column that holds each item's sprint (backlog = empty). */
  sprintColumnId: uuid('sprint_column_id').references(() => columns.id, { onDelete: 'set null' }),
  /** A Number column used as the estimate (story points). */
  estimateColumnId: uuid('estimate_column_id').references(() => columns.id, { onDelete: 'set null' }),
  /** The `item_type` column. */
  itemTypeColumnId: uuid('item_type_column_id').references(() => columns.id, { onDelete: 'set null' }),
  /** The status column reports and "done" are measured on; defaults to the first status column. */
  statusColumnId: uuid('status_column_id').references(() => columns.id, { onDelete: 'set null' }),
  /** [{id, name, icon, color, requiredColumnIds}] — see `item-types.ts`. */
  itemTypes: jsonb('item_types').notNull().default([]),
  /** Type given to new items when the create request names none. */
  defaultItemTypeId: text('default_item_type_id'),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

/** Optional workflow per status column (allowed transitions + conditions). See `workflow.ts`. */
export const statusWorkflows = pgTable(
  'status_workflows',
  {
    columnId: uuid('column_id')
      .primaryKey()
      .references(() => columns.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    config: jsonb('config').notNull().default({}),
    updatedByUserId: uuid('updated_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('status_workflows_board_idx').on(t.boardId)],
);

export const sprintState = pgEnum('sprint_state', ['planned', 'active', 'closed']);

export const sprints = pgTable(
  'sprints',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    goal: text('goal'),
    startDate: date('start_date', { mode: 'string' }),
    endDate: date('end_date', { mode: 'string' }),
    state: sprintState('state').notNull().default('planned'),
    /** Planned capacity in estimate units (story points). */
    capacityPoints: doublePrecision('capacity_points'),
    /** Orders planned sprints in the backlog. */
    position: doublePrecision('position').notNull(),
    startedAt: timestamp('started_at', { withTimezone: true }),
    completedAt: timestamp('completed_at', { withTimezone: true }),
    /** Snapshot taken at start: {count, points, itemIds}. */
    committed: jsonb('committed'),
    /** Report cache written when the sprint closes (committed vs completed, burndown series). */
    report: jsonb('report'),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('sprints_board_idx').on(t.boardId, t.position),
    // At most one active sprint per board.
    uniqueIndex('sprints_one_active_uq').on(t.boardId).where(sql`${t.state} = 'active'`),
  ],
);

/**
 * Scope of an active sprint over time: the committed snapshot at start, then
 * every add/remove and estimate change while it runs. Burndown/burnup replay
 * these against the status history.
 */
export const sprintScopeChanges = pgTable(
  'sprint_scope_changes',
  {
    id: bigserial('id', { mode: 'number' }).primaryKey(),
    sprintId: uuid('sprint_id')
      .notNull()
      .references(() => sprints.id, { onDelete: 'cascade' }),
    itemId: uuid('item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    /** committed | added | removed | estimate */
    kind: text('kind').notNull(),
    /** The item's estimate after this change (null = unestimated). */
    points: doublePrecision('points'),
    previousPoints: doublePrecision('previous_points'),
    actorUserId: uuid('actor_user_id').references(() => users.id, { onDelete: 'set null' }),
    at: timestamp('at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('sprint_scope_changes_sprint_idx').on(t.sprintId, t.at)],
);

/** Backlog rank: board-wide, fractional, independent of group position. */
export const itemRanks = pgTable(
  'item_ranks',
  {
    itemId: uuid('item_id')
      .primaryKey()
      .references(() => items.id, { onDelete: 'cascade' }),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    rank: doublePrecision('rank').notNull(),
  },
  (t) => [index('item_ranks_board_idx').on(t.boardId, t.rank)],
);

/** Releases / versions per board. */
export const releases = pgTable(
  'releases',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    description: text('description'),
    startDate: date('start_date', { mode: 'string' }),
    releaseDate: date('release_date', { mode: 'string' }),
    released: boolean('released').notNull().default(false),
    releasedAt: timestamp('released_at', { withTimezone: true }),
    position: doublePrecision('position').notNull(),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('releases_board_name_uq').on(t.boardId, t.name), index('releases_board_idx').on(t.boardId)],
);

/** An item's fix versions (many-to-many). */
export const itemFixVersions = pgTable(
  'item_fix_versions',
  {
    itemId: uuid('item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    releaseId: uuid('release_id')
      .notNull()
      .references(() => releases.id, { onDelete: 'cascade' }),
    addedAt: timestamp('added_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [primaryKey({ columns: [t.itemId, t.releaseId] }), index('item_fix_versions_release_idx').on(t.releaseId)],
);

/**
 * Every status change, written in the same transaction as the status write
 * (see `AgileHooksService.onCellWritten`). Reports read this instead of
 * `domain_events`, which is purged after 30 days. `activity_log_id` makes the
 * backfill from the activity log idempotent.
 */
export const itemStatusHistory = pgTable(
  'item_status_history',
  {
    id: bigserial('id', { mode: 'number' }).primaryKey(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    itemId: uuid('item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    columnId: uuid('column_id')
      .notNull()
      .references(() => columns.id, { onDelete: 'cascade' }),
    fromLabelId: text('from_label_id'),
    toLabelId: text('to_label_id'),
    actorUserId: uuid('actor_user_id').references(() => users.id, { onDelete: 'set null' }),
    /** write | create | move | backfill */
    source: text('source').notNull().default('write'),
    activityLogId: uuid('activity_log_id'),
    changedAt: timestamp('changed_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('item_status_history_item_idx').on(t.itemId, t.columnId, t.changedAt),
    index('item_status_history_board_idx').on(t.boardId, t.columnId, t.changedAt),
    uniqueIndex('item_status_history_activity_uq').on(t.activityLogId).where(sql`${t.activityLogId} is not null`),
  ],
);

/** Kept for typing the `kind` column without a pg enum. */
export type SprintScopeKind = 'committed' | 'added' | 'removed' | 'estimate';
export const SPRINT_SCOPE_KINDS: readonly SprintScopeKind[] = ['committed', 'added', 'removed', 'estimate'];
export type StatusHistorySource = 'write' | 'create' | 'move' | 'backfill';
