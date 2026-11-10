/**
 * Pure permission rules — no I/O, so they are unit-tested exhaustively and
 * every write path goes through the same decisions (via BoardAccessService /
 * BoardContextService, which only gather the inputs).
 *
 * Vocabulary:
 * - account role: admin | member | viewer | guest (from the access token).
 * - board role: owner | member | viewer — granted directly (`board_members`)
 *   or through a team (`board_team_members`). The *effective* role is the
 *   highest of them, clamped by the account role.
 * - permission mode (per board): what non-owners may change.
 */

export type AccountRole = 'admin' | 'member' | 'viewer' | 'guest';
export type BoardRole = 'owner' | 'member' | 'viewer';
export type BoardType = 'main' | 'shareable' | 'private';
export type PermissionMode = 'edit_everything' | 'edit_content' | 'edit_assigned_rows' | 'view_only';

export const PERMISSION_MODES: readonly PermissionMode[] = ['edit_everything', 'edit_content', 'edit_assigned_rows', 'view_only'];

/**
 * What a write touches:
 * - `structure`: columns, groups, views, board settings/name, automations,
 *   archiving/trashing the board.
 * - `create_item`: adding a top-level item (incl. moving one in from another board).
 * - `edit_item`: changing an existing item — name, cells, position, archive,
 *   subitems, attachments. Under `edit_assigned_rows` it needs `isAssigned`.
 * - `post_update`: writing an update (comment) or reacting — allowed in every
 *   mode, as on monday, for anyone who is not read-only by role.
 * - `precheck`: only the role/mode gate; the caller re-checks each row or
 *   delegates to write paths that do (batch actions, undo).
 */
export type WriteAction = 'structure' | 'create_item' | 'edit_item' | 'post_update' | 'precheck';

/** Machine-readable reasons a write is refused (403 `code`). */
export type DenyCode =
  | 'account_read_only'
  | 'board_viewer'
  | 'board_view_only'
  | 'board_structure_locked'
  | 'board_assigned_rows_only'
  | 'board_owner_required'
  | 'column_edit_restricted'
  | 'column_view_restricted'
  | 'workspace_closed'
  | 'workspace_owner_required'
  | 'team_manager_required'
  | 'admin_required';

export type Decision = { allowed: true } | { allowed: false; code: DenyCode; message: string };

const ALLOW: Decision = { allowed: true };
const deny = (code: DenyCode, message: string): Decision => ({ allowed: false, code, message });

const RANK: Record<BoardRole, number> = { viewer: 1, member: 2, owner: 3 };

/** The highest of several board roles; null when there are none. */
export function maxBoardRole(roles: ReadonlyArray<BoardRole | null | undefined>): BoardRole | null {
  let best: BoardRole | null = null;
  for (const role of roles) {
    if (role && (!best || RANK[role] > RANK[best])) best = role;
  }
  return best;
}

export interface EffectiveRoleInput {
  accountRole: AccountRole;
  boardType: BoardType;
  /** `board_members.role` for the caller, if any. */
  directRole: BoardRole | null;
  /** Roles of every team the caller belongs to that is on the board. */
  teamRoles: BoardRole[];
}

/**
 * The caller's effective role on a board, or null when they have none (the
 * board is then invisible to them unless they are an admin):
 *
 * - account admins are treated as owners;
 * - otherwise the highest explicit role (direct or via a team) wins;
 * - guests only get team roles on shareable boards (guests may never reach
 *   other board types);
 * - an explicit role is clamped to `viewer` for read-only account roles;
 * - with no explicit role, a `main` board gives non-guests an implicit
 *   `member` (`viewer` for account viewers) — an explicit assignment, even a
 *   lower one, overrides that default.
 *
 * Workspace closure is a visibility rule handled by `visibleTo`, not here.
 */
export function effectiveBoardRole(input: EffectiveRoleInput): BoardRole | null {
  if (input.accountRole === 'admin') return 'owner';
  const teamRoles = input.accountRole === 'guest' && input.boardType !== 'shareable' ? [] : input.teamRoles;
  const explicit = maxBoardRole([input.directRole, ...teamRoles]);
  const readOnlyAccount = input.accountRole === 'viewer' || input.accountRole === 'guest';
  if (explicit) return readOnlyAccount ? 'viewer' : explicit;
  if (input.boardType === 'main' && input.accountRole !== 'guest') {
    return readOnlyAccount ? 'viewer' : 'member';
  }
  return null;
}

export interface WriteInput {
  accountRole: AccountRole;
  /** Effective board role (see `effectiveBoardRole`). */
  role: BoardRole | null;
  mode: PermissionMode;
  action: WriteAction;
  /** For `edit_item` under `edit_assigned_rows`: is the caller (or one of their teams) assigned? */
  isAssigned?: boolean;
}

/** Whether a write is allowed, and why not. Owners and admins are never limited by the mode. */
export function decideWrite(input: WriteInput): Decision {
  if (input.accountRole === 'viewer' || input.accountRole === 'guest') {
    return deny('account_read_only', 'Your account role cannot modify boards');
  }
  if (input.accountRole === 'admin' || input.role === 'owner') return ALLOW;
  if (input.role !== 'member') {
    return deny('board_viewer', 'You have view-only access to this board');
  }
  if (input.action === 'post_update') return ALLOW;

  switch (input.mode) {
    case 'view_only':
      return deny('board_view_only', 'This board is view-only: only board owners can edit it');
    case 'edit_content':
      if (input.action === 'structure') {
        return deny('board_structure_locked', 'Only board owners can change this board\'s structure (columns, groups, views and settings)');
      }
      return ALLOW;
    case 'edit_assigned_rows':
      switch (input.action) {
        case 'structure':
          return deny('board_structure_locked', 'Only board owners can change this board\'s structure (columns, groups, views and settings)');
        case 'create_item':
          return deny('board_assigned_rows_only', 'On this board you can only edit items you are assigned to');
        case 'edit_item':
          return input.isAssigned
            ? ALLOW
            : deny('board_assigned_rows_only', 'On this board you can only edit items you are assigned to');
        default:
          return ALLOW;
      }
    case 'edit_everything':
    default:
      return ALLOW;
  }
}

/** Convenience for payloads: what the caller may do on the board, mode applied. */
export function boardCapabilities(accountRole: AccountRole, role: BoardRole | null, mode: PermissionMode) {
  const can = (action: WriteAction, isAssigned?: boolean) =>
    decideWrite({ accountRole, role, mode, action, isAssigned }).allowed;
  return {
    canEditStructure: can('structure'),
    canCreateItems: can('create_item'),
    /** True when at least some items are editable (all of them, or the assigned ones). */
    canEditItems: can('edit_item', true),
    /** False under `edit_assigned_rows` for non-owners: check assignment per row. */
    canEditAllItems: can('edit_item', false),
    canPostUpdates: can('post_update'),
    canManage: accountRole === 'admin' || role === 'owner',
  };
}

/** True when `value` (a People cell) assigns the user directly or through one of their teams. */
export function peopleValueAssigns(value: unknown, userId: string, teamIds: ReadonlyArray<string>): boolean {
  if (typeof value !== 'object' || value === null) return false;
  const v = value as { userIds?: unknown; teamIds?: unknown };
  if (Array.isArray(v.userIds) && v.userIds.includes(userId)) return true;
  if (teamIds.length && Array.isArray(v.teamIds)) return v.teamIds.some((id) => teamIds.includes(id as string));
  return false;
}
