import { pgEnum } from 'drizzle-orm/pg-core';

export const accountRole = pgEnum('account_role', ['admin', 'member', 'viewer', 'guest']);
export const memberStatus = pgEnum('member_status', ['active', 'pending', 'deactivated']);
export const boardType = pgEnum('board_type', ['main', 'shareable', 'private']);
export const boardRole = pgEnum('board_role', ['owner', 'member', 'viewer']);
/**
 * What non-owner members may change on a board (monday's board permissions).
 * Board owners and account admins are never restricted by it.
 */
export const boardPermissionMode = pgEnum('board_permission_mode', [
  'edit_everything',
  'edit_content',
  'edit_assigned_rows',
  'view_only',
]);
/** A team owner manages the team's membership and profile; members just belong. */
export const teamRole = pgEnum('team_role', ['owner', 'member']);
/** Open workspaces are visible to every account member; closed ones only to their members. */
export const workspaceKind = pgEnum('workspace_kind', ['open', 'closed']);
export const workspaceRole = pgEnum('workspace_role', ['owner', 'member']);
export const viewType = pgEnum('view_type', ['table', 'list', 'kanban', 'calendar', 'dashboard', 'map', 'form', 'timeline', 'workload']);
export const columnType = pgEnum('column_type', [
  'status',
  'people',
  'date',
  'text',
  'number',
  'tags',
  'dropdown',
  'checkbox',
  'timeline',
  'vote',
  'location',
  'link',
  'long_text',
  'email',
  'phone',
  'files',
  'rating',
  // Read-only columns rendered from item metadata.
  'item_id',
  'creation_log',
  'last_updated',
  'auto_number',
  // Agile: the item's sprint ({sprintId}) and item type ({typeId}).
  'sprint',
  'item_type',
  // Relations and computed columns (see modules/relations).
  'dependency',
  'connect_boards',
  'mirror',
  'formula',
  'time_tracking',
  'progress',
  // Approval chains (modules/approvals) and money (docs/api/currency.md).
  'approval',
  'currency',
  // Geography: a GeoJSON geometry + label (docs/api/maps.md).
  'geo',
]);
/** Which item level a column belongs to: the board's items or their subitems. */
export const columnScope = pgEnum('column_scope', ['items', 'subitems']);
export const otpPurpose = pgEnum('otp_purpose', ['signup', 'login']);
export const notificationType = pgEnum('notification_type', [
  'mention',
  'assigned',
  'update_on_subscribed',
  'reply',
  'board_invite',
  'account_invite',
  // Sent by an automation's notify action.
  'automation',
  // Developer platform: a webhook was turned off after repeated delivery failures.
  'webhook_disabled',
  // Approval columns: a request to approve, a reminder, or the outcome (`payload.kind`).
  'approval',
  // A background board duplication finished (`payload.kind`: completed | failed).
  'board_duplicated',
]);
export const activityEvent = pgEnum('activity_event', [
  'item_created',
  'item_renamed',
  'item_moved',
  'item_duplicated',
  'item_archived',
  'item_deleted',
  'column_value_changed',
  'group_created',
  'group_renamed',
  'group_deleted',
  'column_created',
  'column_renamed',
  'column_deleted',
  'board_created',
  'board_renamed',
  'member_added',
  'member_removed',
  'item_trashed',
  'item_restored',
  'item_moved_to_board',
  'board_archived',
  'board_trashed',
  'board_restored',
  'column_moved',
  'activity_undone',
  'file_version_added',
  'file_version_restored',
  // Approval column actions (submit, approve, reject, …); never undoable.
  'approval_action',
]);
export const useFor = pgEnum('use_for', ['work', 'personal', 'school']);
