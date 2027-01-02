import { sql } from 'drizzle-orm';
import {
  type AnyPgColumn,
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
import {
  boardPermissionMode,
  boardRole,
  boardType,
  columnScope,
  columnType,
  viewType,
  workspaceKind,
  workspaceRole,
} from './enums';
import { accounts, teams } from './accounts';
import { users } from './auth';
import { tsvector } from './search';

export const workspaces = pgTable(
  'workspaces',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    description: text('description'),
    /** `closed` hides the workspace's main boards from everyone but its members (and admins). */
    kind: workspaceKind('kind').notNull().default('open'),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('workspaces_account_idx').on(t.accountId)],
);

/** Explicit workspace membership; what makes a closed workspace's main boards visible. */
export const workspaceMembers = pgTable(
  'workspace_members',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    workspaceId: uuid('workspace_id')
      .notNull()
      .references(() => workspaces.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    role: workspaceRole('role').notNull().default('member'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex('workspace_members_uq').on(t.workspaceId, t.userId),
    index('workspace_members_user_idx').on(t.userId),
  ],
);

/** Folders organise boards inside a workspace; nested at most one level. */
export const folders = pgTable(
  'folders',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    workspaceId: uuid('workspace_id')
      .notNull()
      .references(() => workspaces.id, { onDelete: 'cascade' }),
    /** Set on a sub-folder; a sub-folder cannot have sub-folders of its own. */
    parentFolderId: uuid('parent_folder_id').references((): AnyPgColumn => folders.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    color: text('color').notNull().default('grey'),
    position: doublePrecision('position').notNull(),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('folders_workspace_idx').on(t.workspaceId), index('folders_parent_idx').on(t.parentFolderId)],
);

export const boards = pgTable(
  'boards',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    workspaceId: uuid('workspace_id')
      .notNull()
      .references(() => workspaces.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    description: text('description'),
    type: boardType('type').notNull().default('main'),
    /** Optional folder inside the board's workspace; null = workspace root. */
    folderId: uuid('folder_id').references(() => folders.id, { onDelete: 'set null' }),
    /** What non-owner members may change (see `boardPermissionMode`). */
    permissionMode: boardPermissionMode('permission_mode').notNull().default('edit_everything'),
    /**
     * The People column that decides "assigned" under `edit_assigned_rows`.
     * Null (or a deleted column) falls back to any People column of the row's
     * level. Not a foreign key: columns already cascade from boards.
     */
    assignedColumnId: uuid('assigned_column_id'),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    /** Archive keeps the board indefinitely; trash is purged 30 days after `trashedAt`. */
    archivedAt: timestamp('archived_at', { withTimezone: true }),
    trashedAt: timestamp('trashed_at', { withTimezone: true }),
    /** Last per-board domain event sequence number (see `domain_events.seq`). */
    eventSeq: bigint('event_seq', { mode: 'number' }).notNull().default(0),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
    /** Name (weight A) and description (weight B), maintained by Postgres for full-text search. */
    searchVector: tsvector('search_vector').generatedAlwaysAs(
      sql`setweight(to_tsvector('dayflow_search'::regconfig, coalesce("name", '')), 'A') || setweight(to_tsvector('dayflow_search'::regconfig, coalesce("description", '')), 'B')`,
    ),
  },
  (t) => [
    index('boards_workspace_idx').on(t.workspaceId),
    index('boards_account_idx').on(t.accountId),
    index('boards_folder_idx').on(t.folderId),
    index('boards_search_idx').using('gin', t.searchVector),
    // Trigram index: fuzzy matching and the legacy `ILIKE '%q%'` search.
    index('boards_name_trgm_idx').using('gin', t.name.op('gin_trgm_ops')),
  ],
);

export const boardMembers = pgTable(
  'board_members',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    role: boardRole('role').notNull().default('member'),
    /** Following a board surfaces its items in My Work "Following". */
    following: boolean('following').notNull().default(false),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('board_members_uq').on(t.boardId, t.userId), index('board_members_user_idx').on(t.userId)],
);

/** A team on a board: every team member gets (at least) this board role. */
export const boardTeamMembers = pgTable(
  'board_team_members',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    teamId: uuid('team_id')
      .notNull()
      .references(() => teams.id, { onDelete: 'cascade' }),
    role: boardRole('role').notNull().default('member'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('board_team_members_uq').on(t.boardId, t.teamId), index('board_team_members_team_idx').on(t.teamId)],
);

export const boardFavorites = pgTable(
  'board_favorites',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('board_favorites_uq').on(t.boardId, t.userId)],
);

export const recentVisits = pgTable(
  'recent_visits',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    visitedAt: timestamp('visited_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('recent_visits_uq').on(t.boardId, t.userId), index('recent_visits_user_idx').on(t.userId)],
);

export const groups = pgTable(
  'groups',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    title: text('title').notNull(),
    /** Token key from the muted group palette: blue | purple | green | pink | amber | red | teal | indigo */
    color: text('color').notNull().default('blue'),
    /** Fractional index for drag-reorder without renumbering. */
    position: doublePrecision('position').notNull(),
    collapsed: boolean('collapsed').notNull().default(false),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('groups_board_idx').on(t.boardId)],
);

export const items = pgTable(
  'items',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    groupId: uuid('group_id')
      .notNull()
      .references(() => groups.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    position: doublePrecision('position').notNull(),
    /** Set on subitems; they share their parent's board and group. One level only. */
    parentItemId: uuid('parent_item_id').references((): AnyPgColumn => items.id, { onDelete: 'cascade' }),
    /** Stable per-board sequence number, shown by the Item ID column. */
    serial: integer('serial').notNull(),
    /** Optimistic-concurrency counter, bumped by every write to the item or its cells. */
    version: integer('version').notNull().default(1),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    updatedByUserId: uuid('updated_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    /** Archive keeps the item indefinitely; trash is purged 30 days after `trashedAt`. */
    archivedAt: timestamp('archived_at', { withTimezone: true }),
    trashedAt: timestamp('trashed_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
    searchVector: tsvector('search_vector').generatedAlwaysAs(sql`to_tsvector('dayflow_search'::regconfig, "name")`),
  },
  (t) => [
    index('items_board_idx').on(t.boardId),
    index('items_group_idx').on(t.groupId),
    index('items_parent_idx').on(t.parentItemId),
    uniqueIndex('items_board_serial_uq').on(t.boardId, t.serial),
    // The paged board read walks one group at a time in position order; only
    // live top-level rows are ever paged, so the index skips everything else.
    index('items_live_group_position_idx')
      .on(t.boardId, t.groupId, t.position, t.id)
      .where(sql`"parent_item_id" is null and "archived_at" is null and "trashed_at" is null`),
    index('items_search_idx').using('gin', t.searchVector),
    index('items_name_trgm_idx').using('gin', t.name.op('gin_trgm_ops')),
  ],
);

export const columns = pgTable(
  'columns',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    type: columnType('type').notNull(),
    /** Item-level columns vs. the board's subitem column set. */
    scope: columnScope('scope').notNull().default('items'),
    title: text('title').notNull(),
    /** Type-specific configuration, e.g. status labels [{id,label,color,isDone}] for status columns. */
    settings: jsonb('settings').notNull().default({}),
    position: doublePrecision('position').notNull(),
    width: doublePrecision('width'),
    /**
     * Column permissions, `{ edit?: {userIds, teamIds}, view?: {userIds, teamIds} }`
     * (see access/column-permissions.ts). Null = unrestricted. Board owners and
     * account admins are always allowed.
     */
    permissions: jsonb('permissions'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('columns_board_idx').on(t.boardId)],
);

export const columnValues = pgTable(
  'column_values',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    itemId: uuid('item_id')
      .notNull()
      .references(() => items.id, { onDelete: 'cascade' }),
    columnId: uuid('column_id')
      .notNull()
      .references(() => columns.id, { onDelete: 'cascade' }),
    /** Shape is owned by the column-type registry, e.g. {labelId} for status, {userIds:[]} for people, {date,time?} for date. */
    value: jsonb('value'),
    updatedByUserId: uuid('updated_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex('column_values_uq').on(t.itemId, t.columnId),
    index('column_values_column_idx').on(t.columnId),
    // Containment (`value @> '{"labelId":"…"}'`, `{"userIds":["…"]}`,
    // `{"optionIds":["…"]}`) answers status, people, dropdown and tag filters
    // and the cross-board assignee query from one index.
    index('column_values_value_gin_idx').using('gin', t.value.op('jsonb_path_ops')),
    // Date range filters and date sorts. COLLATE "C" because the query layer
    // compares ISO dates bytewise, like the in-memory engine does.
    index('column_values_date_idx').on(t.columnId, sql`(("value" ->> 'date') collate "C")`),
    // Text and long-text cells, for search. Partial: only cells that hold text.
    index('column_values_text_search_idx')
      .using('gin', sql`to_tsvector('dayflow_search'::regconfig, ("value" ->> 'text'))`)
      .where(sql`"value" ? 'text'`),
  ],
);

export const boardViews = pgTable(
  'board_views',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    boardId: uuid('board_id')
      .notNull()
      .references(() => boards.id, { onDelete: 'cascade' }),
    type: viewType('type').notNull(),
    name: text('name').notNull(),
    /** View configuration: filters, sort, kanban lane column, dashboard widgets, ... */
    config: jsonb('config').notNull().default({}),
    isDefault: boolean('is_default').notNull().default(false),
    position: doublePrecision('position').notNull(),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('board_views_board_idx').on(t.boardId)],
);
