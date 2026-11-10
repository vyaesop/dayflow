import { ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, eq, exists, inArray, or, sql, type SQL } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import {
  boardMembers,
  boards,
  boardTeamMembers,
  columns,
  columnValues,
  folders,
  items,
  teamMembers,
  teams,
  workspaceMembers,
  workspaces,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { rowsOf } from '../events/jobs.service';
import { hiddenColumnIdsFor, redactItem, stripHiddenValues, type ColumnViewer } from './column-permissions';
import {
  boardCapabilities,
  decideWrite,
  effectiveBoardRole,
  peopleValueAssigns,
  type BoardRole,
  type BoardType,
  type DenyCode,
  type PermissionMode,
  type WriteAction,
} from './permissions';

/** Everything the permission rules need about one caller on one board. */
export interface BoardAccessProfile {
  boardId: string;
  workspaceId: string;
  type: BoardType;
  mode: PermissionMode;
  assignedColumnId: string | null;
  directRole: BoardRole | null;
  teamRoles: BoardRole[];
  /** Effective role (admins count as owners); null = no role (not visible unless admin). */
  role: BoardRole | null;
  /** Every team of the caller in this account (not only the board's). */
  teamIds: string[];
  /** Board owner (direct or via a team) or account admin. */
  isManager: boolean;
}

export interface WorkspaceAccess {
  id: string;
  kind: 'open' | 'closed';
  /** Effective role: owners include admins and the workspace creator. */
  role: 'owner' | 'member' | null;
  isOwner: boolean;
  isMember: boolean;
  canSee: boolean;
  canAddBoards: boolean;
}

/** Per-board hidden column sets for one caller, with helpers to strip payloads. */
export interface ColumnRedactor {
  hidden(boardId: string): ReadonlySet<string>;
  values<T>(boardId: string, values: Record<string, T>): Record<string, T>;
  item<T extends { values: Record<string, unknown>; subitems?: unknown[] }>(boardId: string, item: T): T;
}

const EMPTY: ReadonlySet<string> = new Set();

/** 403 with a machine-readable `code` the client can explain. */
export function forbidden(code: DenyCode, message: string): ForbiddenException {
  return new ForbiddenException({ statusCode: 403, error: 'Forbidden', code, message });
}

/**
 * Board-level access control — the single source of truth every read and
 * write path calls (directly or through BoardContextService):
 *
 * Visibility (`visibleTo`):
 * - account admins see every board in the account;
 * - `main` boards are visible to every non-guest account member, unless the
 *   board's workspace is `closed` — then only to workspace members (and the
 *   workspace's creator);
 * - `private` and `shareable` boards are visible to their board members —
 *   direct (`board_members`) or through a team (`board_team_members`);
 * - guests only ever see boards they were added to, and through a team only
 *   `shareable` ones.
 *
 * Writing: the caller's effective board role (highest of direct and team
 * roles, see `effectiveBoardRole`) and the board's permission mode decide
 * (see `decideWrite`). Column permissions add per-column edit/view rules.
 *
 * Account tenancy (`boards.accountId = auth.accountId`) is enforced by every
 * query already; restricted boards answer 404 (not 403) so their existence
 * is not leaked. Refused writes on visible boards answer 403 with a `code`.
 */
@Injectable()
export class BoardAccessService {
  constructor(@Inject(DRIZZLE) private readonly db: Database) {}

  /**
   * WHERE fragment for queries that join `boards`, restricting rows to boards
   * the caller can see. Returns undefined for admins — drizzle's `and()`
   * skips undefined conditions. Only references `boards.id`, `boards.type`
   * and `boards.workspace_id` of the outer query.
   */
  visibleTo(auth: AuthContext): SQL | undefined {
    if (auth.role === 'admin') return undefined;
    const direct = exists(
      this.db
        .select({ one: sql`1` })
        .from(boardMembers)
        .where(and(eq(boardMembers.boardId, boards.id), eq(boardMembers.userId, auth.userId))),
    );
    const viaTeam = exists(
      this.db
        .select({ one: sql`1` })
        .from(boardTeamMembers)
        .innerJoin(teamMembers, eq(teamMembers.teamId, boardTeamMembers.teamId))
        .where(and(eq(boardTeamMembers.boardId, boards.id), eq(teamMembers.userId, auth.userId))),
    );
    // Guests never get account-wide visibility — explicit (shareable) boards only.
    if (auth.role === 'guest') return or(direct, and(eq(boards.type, 'shareable'), viaTeam));

    const workspaceAdmits = exists(
      this.db
        .select({ one: sql`1` })
        .from(workspaces)
        .where(
          and(
            eq(workspaces.id, boards.workspaceId),
            or(
              eq(workspaces.kind, 'open'),
              eq(workspaces.createdByUserId, auth.userId),
              exists(
                this.db
                  .select({ one: sql`1` })
                  .from(workspaceMembers)
                  .where(and(eq(workspaceMembers.workspaceId, workspaces.id), eq(workspaceMembers.userId, auth.userId))),
              ),
            ),
          ),
        ),
    );
    return or(and(eq(boards.type, 'main'), workspaceAdmits), direct, viaTeam);
  }

  /** Throws NotFound when the board is outside the account or hidden from the caller. */
  async assertVisible(auth: AuthContext, boardId: string): Promise<void> {
    const [row] = await this.db
      .select({ id: boards.id })
      .from(boards)
      .where(and(eq(boards.id, boardId), eq(boards.accountId, auth.accountId), this.visibleTo(auth)))
      .limit(1);
    if (!row) throw new NotFoundException('Board not found');
  }

  /** The caller's team ids in their current account. */
  async teamIdsOf(auth: Pick<AuthContext, 'userId' | 'accountId'>, exec: Executor = this.db): Promise<string[]> {
    const rows = await exec
      .select({ id: teamMembers.teamId })
      .from(teamMembers)
      .innerJoin(teams, eq(teams.id, teamMembers.teamId))
      .where(and(eq(teamMembers.userId, auth.userId), eq(teams.accountId, auth.accountId)));
    return rows.map((r) => r.id);
  }

  /**
   * One round trip for everything the rules need about the caller on a board.
   * Does not check visibility — callers establish that first. NotFound when
   * the board is not in the caller's account.
   */
  async profile(auth: AuthContext, boardId: string, exec: Executor = this.db): Promise<BoardAccessProfile> {
    const res = await exec.execute(sql`
      select b.id, b.workspace_id, b.type, b.permission_mode, b.assigned_column_id,
        (select bm.role from ${boardMembers} bm where bm.board_id = b.id and bm.user_id = ${auth.userId}) as direct_role,
        coalesce((
          select array_agg(btm.role::text)
          from ${boardTeamMembers} btm
          join ${teamMembers} tm on tm.team_id = btm.team_id
          where btm.board_id = b.id and tm.user_id = ${auth.userId}
        ), '{}') as team_roles,
        coalesce((
          select array_agg(tm.team_id::text)
          from ${teamMembers} tm
          join ${teams} t on t.id = tm.team_id
          where tm.user_id = ${auth.userId} and t.account_id = ${auth.accountId}
        ), '{}') as team_ids
      from ${boards} b
      where b.id = ${boardId} and b.account_id = ${auth.accountId}`);
    const row = rowsOf(res)[0];
    if (!row) throw new NotFoundException('Board not found');
    const type = row.type as BoardType;
    const directRole = (row.direct_role as BoardRole | null) ?? null;
    const teamRoles = pgArray(row.team_roles) as BoardRole[];
    const role = effectiveBoardRole({ accountRole: auth.role, boardType: type, directRole, teamRoles });
    return {
      boardId,
      workspaceId: String(row.workspace_id),
      type,
      mode: row.permission_mode as PermissionMode,
      assignedColumnId: (row.assigned_column_id as string | null) ?? null,
      directRole,
      teamRoles,
      role,
      teamIds: pgArray(row.team_ids),
      isManager: auth.role === 'admin' || role === 'owner',
    };
  }

  /** What the caller may do on the board (for payloads), with the profile it came from. */
  async capabilities(auth: AuthContext, boardId: string) {
    const profile = await this.profile(auth, boardId);
    return { profile, ...boardCapabilities(auth.role, profile.role, profile.mode) };
  }

  /**
   * Throws 403 (with a `code`) unless the caller may perform `action` on the
   * board. For `edit_item`, pass the item: under `edit_assigned_rows` it must
   * be assigned to the caller or one of their teams (a subitem also counts
   * when its parent is). Assumes visibility was already established.
   */
  async assertWrite(
    auth: AuthContext,
    boardId: string,
    action: WriteAction,
    options?: { itemId?: string; profile?: BoardAccessProfile },
  ): Promise<BoardAccessProfile> {
    const profile = options?.profile ?? (await this.profile(auth, boardId));
    let isAssigned: boolean | undefined;
    if (action === 'edit_item' && profile.mode === 'edit_assigned_rows' && !profile.isManager && options?.itemId) {
      isAssigned = (await this.assignedItemIds(auth, profile, [options.itemId])).has(options.itemId);
    }
    const decision = decideWrite({ accountRole: auth.role, role: profile.role, mode: profile.mode, action, isAssigned });
    if (!decision.allowed) throw forbidden(decision.code, decision.message);
    return profile;
  }

  /** `edit_item` for many rows at once (batch actions): every row must be editable. */
  async assertItemsEditable(auth: AuthContext, boardId: string, itemIds: string[], profile?: BoardAccessProfile): Promise<void> {
    const p = profile ?? (await this.profile(auth, boardId));
    let assigned = new Set<string>();
    if (p.mode === 'edit_assigned_rows' && !p.isManager) assigned = await this.assignedItemIds(auth, p, itemIds);
    for (const itemId of itemIds.length ? itemIds : ['']) {
      const decision = decideWrite({
        accountRole: auth.role,
        role: p.role,
        mode: p.mode,
        action: 'edit_item',
        isAssigned: assigned.has(itemId),
      });
      if (!decision.allowed) throw forbidden(decision.code, decision.message);
    }
  }

  /**
   * Legacy gate kept for callers that predate permission modes: treated as a
   * structure change, so it fails closed under restrictive modes. Prefer
   * `assertWrite` with the precise action.
   */
  async assertBoardEditable(auth: AuthContext, boardId: string): Promise<void> {
    await this.assertWrite(auth, boardId, 'structure');
  }

  /**
   * Managing a board — its members, teams, type, permission mode and column
   * permissions — takes a board owner (direct or via a team) or an account
   * admin. Assumes visibility was already established.
   */
  async assertCanManage(auth: AuthContext, boardId: string): Promise<void> {
    if (auth.role === 'admin') return;
    const profile = await this.profile(auth, boardId);
    if (!profile.isManager) throw forbidden('board_owner_required', 'Only board owners can do this');
  }

  async isManager(auth: AuthContext, boardId: string): Promise<boolean> {
    if (auth.role === 'admin') return true;
    return (await this.profile(auth, boardId)).isManager;
  }

  /** Of `itemIds`, the ones assigned to the caller (directly or via a team) under the board's assignment rule. */
  async assignedItemIds(auth: AuthContext, profile: BoardAccessProfile, itemIds: string[]): Promise<Set<string>> {
    if (itemIds.length === 0) return new Set();
    const rows = await this.db
      .select({ id: items.id, parentItemId: items.parentItemId })
      .from(items)
      .where(and(inArray(items.id, itemIds), eq(items.boardId, profile.boardId)));
    const candidates = [...new Set(rows.flatMap((r) => (r.parentItemId ? [r.id, r.parentItemId] : [r.id])))];
    if (candidates.length === 0) return new Set();

    const cells = await this.db
      .select({ itemId: columnValues.itemId, columnId: columns.id, scope: columns.scope, value: columnValues.value })
      .from(columnValues)
      .innerJoin(columns, eq(columns.id, columnValues.columnId))
      .where(and(inArray(columnValues.itemId, candidates), eq(columns.type, 'people'), eq(columns.boardId, profile.boardId)));
    const chosen = profile.assignedColumnId
      ? cells.find((c) => c.columnId === profile.assignedColumnId)?.scope ??
        (await this.columnScope(profile.boardId, profile.assignedColumnId))
      : null;

    const assignedSelf = new Set<string>();
    for (const cell of cells) {
      // The chosen column decides for its own level; the other level (or a
      // board without a valid choice) falls back to any People column.
      const deciding = !chosen || cell.scope !== chosen || cell.columnId === profile.assignedColumnId;
      if (deciding && peopleValueAssigns(cell.value, auth.userId, profile.teamIds)) assignedSelf.add(cell.itemId);
    }
    const out = new Set<string>();
    for (const row of rows) {
      if (assignedSelf.has(row.id) || (row.parentItemId && assignedSelf.has(row.parentItemId))) out.add(row.id);
    }
    return out;
  }

  private async columnScope(boardId: string, columnId: string): Promise<string | null> {
    const [row] = await this.db
      .select({ scope: columns.scope, type: columns.type })
      .from(columns)
      .where(and(eq(columns.id, columnId), eq(columns.boardId, boardId)))
      .limit(1);
    return row?.type === 'people' ? row.scope : null;
  }

  // --------------------------------------------------------------- workspaces

  /**
   * The caller's standing in a workspace of their account (NotFound outside
   * it). Owners: account admins, workspace owners and the workspace's
   * creator. `canSee` = open, or a member/owner of a closed one.
   */
  async workspaceAccess(auth: AuthContext, workspaceId: string): Promise<WorkspaceAccess> {
    const [row] = await this.db
      .select({
        id: workspaces.id,
        kind: workspaces.kind,
        createdByUserId: workspaces.createdByUserId,
        role: workspaceMembers.role,
      })
      .from(workspaces)
      .leftJoin(
        workspaceMembers,
        and(eq(workspaceMembers.workspaceId, workspaces.id), eq(workspaceMembers.userId, auth.userId)),
      )
      .where(and(eq(workspaces.id, workspaceId), eq(workspaces.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Workspace not found');
    const isOwner =
      auth.role === 'admin' ||
      (auth.role === 'member' && (row.role === 'owner' || row.createdByUserId === auth.userId));
    const isMember = isOwner || row.role !== null;
    const isGuest = auth.role === 'guest';
    return {
      id: row.id,
      kind: row.kind,
      role: isOwner ? 'owner' : row.role ?? null,
      isOwner,
      isMember,
      canSee: !isGuest && (row.kind === 'open' || isMember),
      canAddBoards: (auth.role === 'admin' || auth.role === 'member') && (row.kind === 'open' || isMember),
    };
  }

  /** Creating or moving boards (and folders) into a workspace. */
  async assertCanAddBoards(auth: AuthContext, workspaceId: string): Promise<WorkspaceAccess> {
    const access = await this.workspaceAccess(auth, workspaceId);
    if (!access.canAddBoards) {
      // Workspaces of your own account are not secret (only their boards
      // are), so a closed one answers 403 with a reason rather than 404.
      throw access.kind === 'closed' && auth.role === 'member'
        ? forbidden('workspace_closed', 'Only members of this closed workspace can add boards to it')
        : forbidden('account_read_only', 'Your account role cannot create boards');
    }
    return access;
  }

  /** Workspace settings and membership: workspace owners and account admins. */
  async assertWorkspaceOwner(auth: AuthContext, workspaceId: string): Promise<WorkspaceAccess> {
    const access = await this.workspaceAccess(auth, workspaceId);
    if (!access.canSee) throw new NotFoundException('Workspace not found');
    if (!access.isOwner) throw forbidden('workspace_owner_required', 'Only workspace owners can do this');
    return access;
  }

  /** Validates that a folder belongs to the workspace (NotFound otherwise); returns its id. */
  async folderInWorkspace(auth: AuthContext, folderId: string, workspaceId: string): Promise<string> {
    const [row] = await this.db
      .select({ id: folders.id })
      .from(folders)
      .where(and(eq(folders.id, folderId), eq(folders.workspaceId, workspaceId), eq(folders.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Folder not found in that workspace');
    return row.id;
  }

  // ------------------------------------------------------------- column rules

  /** The caller as column rules see them on one board. */
  async columnViewer(auth: AuthContext, boardId: string, profile?: BoardAccessProfile): Promise<ColumnViewer> {
    const p = profile ?? (await this.profile(auth, boardId));
    return { userId: auth.userId, teamIds: p.teamIds, isManager: p.isManager };
  }

  /** Ids of the board's columns whose cells the caller may not see. */
  async hiddenColumnIds(auth: AuthContext, boardId: string, profile?: BoardAccessProfile): Promise<Set<string>> {
    const restricted = await this.db
      .select({ id: columns.id, permissions: columns.permissions })
      .from(columns)
      .where(and(eq(columns.boardId, boardId), sql`${columns.permissions} is not null`));
    if (restricted.length === 0 || auth.role === 'admin') return new Set();
    return hiddenColumnIdsFor(restricted, await this.columnViewer(auth, boardId, profile));
  }

  /**
   * THE read-side helper: hidden column sets for many boards in two queries,
   * plus functions that strip values/items. Every read path that returns
   * cell values (board payload, item card, exports, paged items, cross-board
   * queries, search snippets, activity, realtime, webhooks) must use it.
   */
  async redactorFor(auth: AuthContext, boardIds: string[]): Promise<ColumnRedactor> {
    const byBoard = new Map<string, Set<string>>();
    const ids = [...new Set(boardIds)];
    if (ids.length && auth.role !== 'admin') {
      const restricted = await this.db
        .select({ id: columns.id, boardId: columns.boardId, permissions: columns.permissions })
        .from(columns)
        .where(and(inArray(columns.boardId, ids), sql`${columns.permissions} is not null`));
      if (restricted.length) {
        const boardsWithRules = [...new Set(restricted.map((r) => r.boardId))];
        const [teamIds, managed] = await Promise.all([this.teamIdsOf(auth), this.managedBoards(auth, boardsWithRules)]);
        for (const boardId of boardsWithRules) {
          const viewer: ColumnViewer = { userId: auth.userId, teamIds, isManager: managed.has(boardId) };
          const hidden = hiddenColumnIdsFor(restricted.filter((r) => r.boardId === boardId), viewer);
          if (hidden.size) byBoard.set(boardId, hidden);
        }
      }
    }
    const hidden = (boardId: string) => byBoard.get(boardId) ?? EMPTY;
    return {
      hidden,
      values: (boardId, values) => stripHiddenValues(values, hidden(boardId)),
      item: (boardId, item) => redactItem(item as never, hidden(boardId)) as typeof item,
    };
  }

  /**
   * Column ids, across every board the caller can see, whose cells they may
   * not see — for SQL read paths spanning boards (cross-board query, search):
   * bind as `not (column_id = any($hidden::uuid[]))`.
   */
  async hiddenColumnIdsInAccount(auth: AuthContext): Promise<string[]> {
    if (auth.role === 'admin') return [];
    const rows = await this.db
      .selectDistinct({ boardId: columns.boardId })
      .from(columns)
      .innerJoin(boards, eq(boards.id, columns.boardId))
      .where(and(sql`${columns.permissions} is not null`, eq(boards.accountId, auth.accountId), this.visibleTo(auth)));
    if (rows.length === 0) return [];
    const redactor = await this.redactorFor(auth, rows.map((r) => r.boardId));
    return rows.flatMap((r) => [...redactor.hidden(r.boardId)]);
  }

  /** Of `boardIds`, those the caller owns (directly or via a team). */
  private async managedBoards(auth: AuthContext, boardIds: string[]): Promise<Set<string>> {
    if (auth.role === 'admin') return new Set(boardIds);
    const [direct, viaTeam] = await Promise.all([
      this.db
        .select({ boardId: boardMembers.boardId })
        .from(boardMembers)
        .where(and(inArray(boardMembers.boardId, boardIds), eq(boardMembers.userId, auth.userId), eq(boardMembers.role, 'owner'))),
      auth.role === 'member'
        ? this.db
            .select({ boardId: boardTeamMembers.boardId })
            .from(boardTeamMembers)
            .innerJoin(teamMembers, eq(teamMembers.teamId, boardTeamMembers.teamId))
            .where(
              and(
                inArray(boardTeamMembers.boardId, boardIds),
                eq(teamMembers.userId, auth.userId),
                eq(boardTeamMembers.role, 'owner'),
              ),
            )
        : Promise.resolve([] as Array<{ boardId: string }>),
    ]);
    // Viewers/guests are clamped to `viewer`, so never managers.
    if (auth.role !== 'member') return new Set();
    return new Set([...direct, ...viaTeam].map((r) => r.boardId));
  }
}

/** node-postgres parses `text[]`; the Neon driver may hand back the literal. */
function pgArray(value: unknown): string[] {
  if (Array.isArray(value)) return value.map(String);
  if (typeof value === 'string' && value.startsWith('{')) {
    const inner = value.slice(1, -1);
    return inner ? inner.split(',').map((s) => s.replace(/^"|"$/g, '')) : [];
  }
  return [];
}
