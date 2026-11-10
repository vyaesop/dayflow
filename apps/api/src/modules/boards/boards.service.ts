import { Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, count, eq, isNull } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import {
  boardFavorites,
  boardMembers,
  boards,
  boardTeamMembers,
  boardViews,
  columns,
  columnValues,
  items,
  recentVisits,
  teams,
  updates,
  userProfiles,
  workspaces,
  groups,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import { canEditColumn, hiddenColumnIdsFor, type ColumnViewer } from '../access/column-permissions';
import { itemFields } from './item-loader';
import { presentColumn, presentGroup, presentItem, type ColumnPayload, type GroupPayload } from './presenters';
import { RelationsService } from '../relations/relations.service';

export interface ViewPayload {
  id: string;
  boardId: string;
  type: string;
  name: string;
  isDefault: boolean;
  position: number;
  config: Record<string, unknown>;
  createdByUserId: string | null;
  createdAt: string;
  updatedAt: string;
}

export interface BoardPayload {
  id: string;
  name: string;
  description: string | null;
  type: string;
  workspace: { id: string; name: string };
  isFavorite: boolean;
  columns: ColumnPayload[];
  groups: GroupPayload[];
  members: Array<{ userId: string; fullName: string; avatarUrl: string | null; role: string }>;
  /** Teams on the board, each granting its members (at least) `role`. */
  teams: Array<{ teamId: string; name: string; color: string; avatarUrl: string | null; role: string }>;
  views: ViewPayload[];
  folderId: string | null;
  /** What non-owner members may change: edit_everything | edit_content | edit_assigned_rows | view_only. */
  permissionMode: string;
  /** People column deciding "assigned" under edit_assigned_rows (null = any People column). */
  assignedColumnId: string | null;
  me: {
    userId: string;
    /** Effective board role (highest of direct and team roles; admins = owner). */
    role: string | null;
    /** Can edit items at all (under edit_assigned_rows: the assigned ones). */
    canEdit: boolean;
    canManage: boolean;
    canEditStructure: boolean;
    canCreateItems: boolean;
    /** False under edit_assigned_rows for non-owners: an item is editable when assigned to you or one of `teamIds`. */
    canEditAllItems: boolean;
    canPostUpdates: boolean;
    /** Your teams, to evaluate team assignment client-side. */
    teamIds: string[];
  };
  /** Live top-level items on the board, whether or not they are included. */
  itemCount: number;
  /** Live top-level items per group id. */
  groupItemCounts: Record<string, number>;
  /**
   * False when the groups were returned without their items (`items=none`,
   * or `items=auto` over the threshold); page them with
   * `GET /boards/:id/items` instead.
   */
  itemsIncluded: boolean;
  /**
   * The board's event sequence, read before the rest of the snapshot: the
   * payload reflects every event up to `seq` (and possibly a few after).
   * Subscribe to realtime with `sinceSeq: seq` to receive everything after
   * it; re-applying an event the snapshot already contains is harmless.
   */
  seq: number;
}

/**
 * How much of the board `getBoard` returns:
 * - `all` (default, the original payload): every item with values and subitems.
 * - `none`: structure only — columns, groups (empty), views, members, counts.
 * - `auto`: `all` when the board has at most `maxItems` items, else `none`.
 *   Lets a client load small boards in one round trip and switch to paging
 *   for large ones without knowing the size up front.
 */
export interface GetBoardOptions {
  items?: 'all' | 'none' | 'auto';
  maxItems?: number;
}

export const DEFAULT_AUTO_MAX_ITEMS = 1000;

export function presentView(view: typeof boardViews.$inferSelect): ViewPayload {
  return {
    id: view.id,
    boardId: view.boardId,
    type: view.type,
    name: view.name,
    isDefault: view.isDefault,
    position: view.position,
    config: (view.config ?? {}) as Record<string, unknown>,
    createdByUserId: view.createdByUserId,
    createdAt: view.createdAt.toISOString(),
    updatedAt: view.updatedAt.toISOString(),
  };
}

@Injectable()
export class BoardsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
    private readonly ctx: BoardContextService,
    private readonly relations: RelationsService,
  ) {}

  async getBoard(auth: AuthContext, boardId: string, options: GetBoardOptions = {}): Promise<BoardPayload> {
    const [board] = await this.db
      .select({
        id: boards.id,
        name: boards.name,
        description: boards.description,
        type: boards.type,
        workspaceId: boards.workspaceId,
        workspaceName: workspaces.name,
        folderId: boards.folderId,
        permissionMode: boards.permissionMode,
        assignedColumnId: boards.assignedColumnId,
        seq: boards.eventSeq,
      })
      .from(boards)
      .innerJoin(workspaces, eq(boards.workspaceId, workspaces.id))
      .where(and(eq(boards.id, boardId), eq(boards.accountId, auth.accountId), boardIsLive(), this.boardAccess.visibleTo(auth)))
      .limit(1);
    if (!board) throw new NotFoundException('Board not found');

    const groupCounts = await this.db
      .select({ groupId: items.groupId, n: count() })
      .from(items)
      .where(and(eq(items.boardId, boardId), isNull(items.parentItemId), itemIsLive()))
      .groupBy(items.groupId);
    const groupItemCounts = Object.fromEntries(groupCounts.map((g) => [g.groupId, Number(g.n)]));
    const itemCount = groupCounts.reduce((sum, g) => sum + Number(g.n), 0);
    const mode = options.items ?? 'all';
    const includeItems = mode === 'all' || (mode === 'auto' && itemCount <= (options.maxItems ?? DEFAULT_AUTO_MAX_ITEMS));

    const [cols, groupRows, itemRows, memberRows, favorite, viewRows, access, teamRows] = await Promise.all([
      this.db.select().from(columns).where(eq(columns.boardId, boardId)).orderBy(asc(columns.position)),
      this.db.select().from(groups).where(eq(groups.boardId, boardId)).orderBy(asc(groups.position)),
      includeItems
        ? this.db
            .select(itemFields)
            .from(items)
            .where(and(eq(items.boardId, boardId), itemIsLive()))
            .orderBy(asc(items.position))
        : Promise.resolve([]),
      this.db
        .select({
          userId: boardMembers.userId,
          fullName: userProfiles.fullName,
          avatarUrl: userProfiles.avatarUrl,
          role: boardMembers.role,
        })
        .from(boardMembers)
        .innerJoin(userProfiles, eq(boardMembers.userId, userProfiles.userId))
        .where(eq(boardMembers.boardId, boardId)),
      this.db
        .select({ id: boardFavorites.id })
        .from(boardFavorites)
        .where(and(eq(boardFavorites.boardId, boardId), eq(boardFavorites.userId, auth.userId)))
        .limit(1),
      this.db.select().from(boardViews).where(eq(boardViews.boardId, boardId)).orderBy(asc(boardViews.position)),
      this.boardAccess.capabilities(auth, boardId),
      this.db
        .select({
          teamId: boardTeamMembers.teamId,
          name: teams.name,
          color: teams.color,
          avatarUrl: teams.avatarUrl,
          role: boardTeamMembers.role,
        })
        .from(boardTeamMembers)
        .innerJoin(teams, eq(teams.id, boardTeamMembers.teamId))
        .where(eq(boardTeamMembers.boardId, boardId))
        .orderBy(asc(teams.name)),
    ]);
    // Column view permissions: hidden columns are left out and their cells stripped.
    const hidden = access.profile.isManager
      ? new Set<string>()
      : hiddenColumnIdsFor(cols, { userId: auth.userId, teamIds: access.profile.teamIds, isManager: false });
    const viewer: ColumnViewer = { userId: auth.userId, teamIds: access.profile.teamIds, isManager: access.profile.isManager };

    // Joined rather than `inArray(itemIds)`: one bind parameter per item
    // broke boards past 65,535 items (the Postgres protocol limit).
    const liveOnBoard = and(eq(items.boardId, boardId), itemIsLive());
    const [valueRows, updateCounts] = await Promise.all([
      itemRows.length
        ? this.db
            .select({ itemId: columnValues.itemId, columnId: columnValues.columnId, value: columnValues.value })
            .from(columnValues)
            .innerJoin(items, eq(columnValues.itemId, items.id))
            .where(liveOnBoard)
        : Promise.resolve([]),
      itemRows.length
        ? this.db
            .select({ itemId: updates.itemId, n: count() })
            .from(updates)
            .innerJoin(items, eq(updates.itemId, items.id))
            .where(liveOnBoard)
            .groupBy(updates.itemId)
        : Promise.resolve([] as Array<{ itemId: string | null; n: number }>),
    ]);

    const valuesByItem = new Map<string, Record<string, unknown>>();
    for (const v of valueRows) {
      if (hidden.has(v.columnId)) continue;
      const bag = valuesByItem.get(v.itemId) ?? {};
      bag[v.columnId] = v.value;
      valuesByItem.set(v.itemId, bag);
    }
    const updatesByItem = new Map<string, number>();
    for (const u of updateCounts) if (u.itemId) updatesByItem.set(u.itemId, Number(u.n));

    // Link-backed and computed columns (connect, dependency, mirror, formula,
    // progress, time tracking) and child roll-ups, in a few batched queries.
    const computed = await this.relations.computeForItems(
      this.db,
      auth,
      itemRows,
      new Map([[boardId, cols.filter((c) => !hidden.has(c.id))]]),
      valuesByItem,
    );
    for (const [itemId, extra] of computed.values) valuesByItem.set(itemId, { ...(valuesByItem.get(itemId) ?? {}), ...extra });

    // Subitems nest under their parent; an orphaned subitem (parent archived
    // separately) is simply not shown.
    const subitemsByParent = new Map<string, typeof itemRows>();
    for (const row of itemRows) {
      if (!row.parentItemId) continue;
      const list = subitemsByParent.get(row.parentItemId) ?? [];
      list.push(row);
      subitemsByParent.set(row.parentItemId, list);
    }
    const withRollup = (payload: ReturnType<typeof presentItem>) => {
      const progress = computed.childProgress.get(payload.id);
      if (progress) payload.childProgress = progress;
      return payload;
    };
    const present = (row: (typeof itemRows)[number]) =>
      withRollup(
        presentItem(
          row,
          valuesByItem.get(row.id) ?? {},
          updatesByItem.get(row.id) ?? 0,
          (subitemsByParent.get(row.id) ?? []).map((s) =>
            withRollup(presentItem(s, valuesByItem.get(s.id) ?? {}, updatesByItem.get(s.id) ?? 0)),
          ),
        ),
      );

    return {
      id: board.id,
      name: board.name,
      description: board.description,
      type: board.type,
      workspace: { id: board.workspaceId, name: board.workspaceName },
      isFavorite: favorite.length > 0,
      columns: cols
        .filter((c) => !hidden.has(c.id))
        .map((c) => ({ ...presentColumn(c), canEdit: access.canEditItems && canEditColumn(c.permissions, viewer) })),
      groups: groupRows.map((g) =>
        presentGroup(
          g,
          itemRows.filter((i) => i.groupId === g.id && !i.parentItemId).map(present),
        ),
      ),
      members: memberRows,
      teams: teamRows,
      views: viewRows.map(presentView),
      folderId: board.folderId,
      permissionMode: board.permissionMode,
      assignedColumnId: board.assignedColumnId,
      me: {
        userId: auth.userId,
        role: access.profile.role,
        canEdit: access.canEditItems,
        canManage: access.canManage,
        canEditStructure: access.canEditStructure,
        canCreateItems: access.canCreateItems,
        canEditAllItems: access.canEditAllItems,
        canPostUpdates: access.canPostUpdates,
        teamIds: access.profile.teamIds,
      },
      itemCount,
      groupItemCounts,
      itemsIncluded: includeItems,
      seq: Number(board.seq),
    };
  }

  async visit(auth: AuthContext, boardId: string): Promise<void> {
    await this.ctx.visibleBoard(auth, boardId);
    await this.db
      .insert(recentVisits)
      .values({ boardId, userId: auth.userId })
      .onConflictDoUpdate({ target: [recentVisits.boardId, recentVisits.userId], set: { visitedAt: new Date() } });
  }

  async toggleFavorite(auth: AuthContext, boardId: string): Promise<{ isFavorite: boolean }> {
    await this.ctx.visibleBoard(auth, boardId);
    const [existing] = await this.db
      .select({ id: boardFavorites.id })
      .from(boardFavorites)
      .where(and(eq(boardFavorites.boardId, boardId), eq(boardFavorites.userId, auth.userId)))
      .limit(1);
    if (existing) {
      await this.db.delete(boardFavorites).where(eq(boardFavorites.id, existing.id));
      return { isFavorite: false };
    }
    await this.db.insert(boardFavorites).values({ boardId, userId: auth.userId });
    return { isFavorite: true };
  }

  /** Names of the account's teams by id — for rendering team assignments (CSV export). */
  async teamNames(auth: AuthContext): Promise<Record<string, string>> {
    const rows = await this.db
      .select({ id: teams.id, name: teams.name })
      .from(teams)
      .where(eq(teams.accountId, auth.accountId));
    return Object.fromEntries(rows.map((t) => [t.id, t.name]));
  }
}
