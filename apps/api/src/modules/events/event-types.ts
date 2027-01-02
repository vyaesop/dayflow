import type { ColumnPayload, GroupPayload, ItemPayload } from '../boards/presenters';

/**
 * Every domain event the API records, mapped to its payload shape.
 *
 * Board-scoped events (everything except `account.*`) get a gapless per-board
 * `seq` and are pushed to realtime subscribers as
 * `{ type, boardId, seq, eventId, actorUserId, ...payload }` — so the names
 * and fields of the original realtime frames (`item.created`,
 * `cell.changed`, …) are kept, and new fields are only ever added.
 *
 * Adding an event: add it here, record it with `EventsService.record()` in
 * the same transaction as the change, and (if clients should react) handle
 * it in the mobile `BoardController`. Unknown types are ignored by clients.
 */
export interface DomainEventPayloads {
  /** `source` is set when the item already existed (restored from archive/trash, moved in from another board). */
  'item.created': { groupId: string; item: ItemPayload; source?: 'restored' | 'moved_to_board' };
  'item.updated': {
    itemId: string;
    patch: { name?: string; updatedAt?: string; updatedByUserId?: string; version?: number };
  };
  'item.moved': { itemId: string; groupId: string; fromGroupId: string };
  'item.deleted': { itemId: string; reason: 'archived' | 'trashed' | 'deleted' | 'moved_to_board' };
  'cell.changed': {
    itemId: string;
    columnId: string;
    columnType: string;
    value: Record<string, unknown> | null;
    previous: Record<string, unknown> | null;
    /** The item's version after this write. */
    version: number;
  };

  /**
   * An approval column action (modules/approvals). Recorded with the
   * `cell.changed` of the same write; automations trigger on it
   * (`approval_approved`, `approval_rejected`, `approval_step_reached`).
   * Steps are 0-based.
   */
  'approval.changed': {
    itemId: string;
    columnId: string;
    action: 'submit' | 'resubmit' | 'approve' | 'reject' | 'withdraw' | 'reassign';
    state: string;
    step: number | null;
    round: number;
    previousState: string;
    previousStep: number | null;
    /** The step that started with this action. */
    stepReached: number | null;
    /** The outcome of a round this action closed. */
    outcome: 'approved' | 'rejected' | 'withdrawn' | null;
    decision?: { userId: string; decision: 'approved' | 'rejected'; comment?: string };
  };

  /**
   * Item links (see modules/relations). Recorded on the source item's board
   * and, when different, on the target item's board too.
   */
  'item.link_added': { linkId: string; kind: string; sourceItemId: string; targetItemId: string; columnId: string | null };
  'item.link_removed': { linkId: string; kind: string; sourceItemId: string; targetItemId: string; columnId: string | null };
  /**
   * Computed values (formula, mirror, progress) of these items may have
   * changed; refetch them with `GET /boards/:id/computed?itemIds=…`.
   */
  'item.computed_changed': { itemIds: string[] };

  'group.created': { group: GroupPayload };
  'group.updated': { groupId: string; patch: { title?: string; color?: string; collapsed?: boolean } };
  'group.deleted': { groupId: string };

  'column.created': { column: ColumnPayload };
  'column.updated': { columnId: string; patch: { title?: string; settings?: unknown; width?: number } };
  'column.deleted': { columnId: string };
  'column.moved': { columnId: string };

  'views.changed': { viewId: string; change: 'created' | 'updated' | 'moved' | 'duplicated' | 'deleted' };

  'board.created': { name: string; workspaceId: string; duplicatedFrom?: string };
  /** Free-form patch: renames/type changes, `membersChanged`, `batch`, `groupMoved`, `subitemColumns`. */
  'board.updated': { patch: Record<string, unknown> };
  'board.archived': { name: string };
  'board.trashed': { name: string };
  'board.restored': { name: string };
  'board.deleted': { name: string };

  'update.created': {
    updateId: string;
    itemId: string | null;
    parentId: string | null;
    authorUserId: string;
    snippet: string;
    mentionedUserIds: string[];
  };
  'update.edited': { updateId: string; itemId: string | null };
  'update.deleted': { updateId: string; itemId: string | null };

  'file.added': { fileId: string; itemId: string | null; updateId: string | null; columnId: string | null; fileName: string };
  'file.removed': { fileId: string; itemId: string | null; updateId: string | null; columnId: string | null };
  /** A new version of a file was uploaded (docs/api/file-versions.md). */
  'file.version_added': FileVersionEventPayload;
  /** An older version was restored — as a new version `versionNumber`, copied from `restoredFromVersionNumber`. */
  'file.version_restored': FileVersionEventPayload & { restoredFromVersionNumber: number };

  'automation.changed': {
    automationId: string;
    change: 'created' | 'updated' | 'deleted' | 'enabled' | 'disabled';
    enabled: boolean;
    disabledReason?: string | null;
  };

  'account.invitation_created': { invitationId: string; email: string; role: string };
  'account.member_joined': { userId: string; role: string };
  'account.member_role_changed': { userId: string; role: string; previousRole: string };
  'account.member_status_changed': { userId: string; status: string };
  'account.member_removed': { userId: string };

  'account.team_created': { teamId: string; name: string };
  'account.team_updated': { teamId: string; patch: { name?: string; description?: string | null; color?: string; avatarUrl?: string | null } };
  'account.team_deleted': { teamId: string; name: string };
  'account.team_members_changed': { teamId: string; userId: string; role: string | null; change: 'added' | 'role_changed' | 'removed' };

  'account.workspace_changed': {
    workspaceId: string;
    change: 'created' | 'updated' | 'deleted' | 'members_changed' | 'folders_changed' | 'board_moved';
    boardId?: string;
  };
  // Developer platform (tokens, webhooks, import/export) — audit-worthy, no realtime frames.
  'account.api_token_created': { tokenId: string; kind: string; name: string; scopes: string[]; ownerUserId: string };
  'account.api_token_revoked': { tokenId: string; kind: string; name: string; ownerUserId: string };
  'account.webhook_created': { webhookId: string; boardId: string | null; url: string; events: string[] };
  'account.webhook_updated': { webhookId: string; changes: string[] };
  'account.webhook_deleted': { webhookId: string; url: string };
  'account.webhook_disabled': { webhookId: string; url: string; reason: string; consecutiveFailures: number };
  'account.import_started': { importId: string; source: string; fileName: string; boardId: string | null };
  'account.import_finished': { importId: string; boardId: string | null; status: string; createdItems: number; errorCount: number };
  'account.pack_installed': { packId: string; version: string; mode: 'install' | 'upgrade'; created: Record<string, number> };
  'account.export_requested': { exportId: string; boardId: string; format: string };
}

export interface FileVersionEventPayload {
  fileId: string;
  versionId: string;
  versionNumber: number;
  itemId: string | null;
  updateId: string | null;
  columnId: string | null;
  fileName: string;
  sizeBytes: number;
  changeNote: string | null;
}

export type DomainEventType = keyof DomainEventPayloads;

/** A committed event as stored in `domain_events`. */
export interface DomainEvent<T extends DomainEventType = DomainEventType> {
  id: number;
  accountId: string;
  boardId: string | null;
  itemId: string | null;
  seq: number | null;
  type: T;
  payload: DomainEventPayloads[T];
  actorUserId: string | null;
  originClientId: string | null;
  createdAt: Date;
}

/** Who caused an event. An `AuthContext` satisfies this directly. */
export interface EventActor {
  accountId: string;
  userId: string | null;
  clientId?: string;
  /**
   * Set when an automation performs the write (the user is then the rule's
   * creator). `record()` stamps it on the event payload as `via` — and on the
   * activity rows the same transaction wrote — so clients can label the change
   * and automations can carry the causation depth for loop protection.
   */
  via?: AutomationVia | FormVia;
}

/** Attribution of a write made by a public form submission (system actor, no user). */
export interface FormVia {
  formId: string;
}

/** Attribution of a write made by an automation rule. */
export interface AutomationVia {
  automationId: string;
  /** How many automation hops led to this write (1 = directly caused by a person or schedule). */
  depth: number;
}

/** What a write path hands to `EventsService.record()`. */
export interface EventInput<T extends DomainEventType = DomainEventType> {
  type: T;
  /** Required for board-scoped events — it is what assigns the `seq`. */
  boardId?: string | null;
  itemId?: string | null;
  payload: DomainEventPayloads[T];
}

/** Narrowing helper for handlers subscribed to several types. */
export function isEventOf<T extends DomainEventType>(event: DomainEvent, type: T): event is DomainEvent<T> {
  return event.type === type;
}

/** The realtime frame for a board event — the stored payload plus envelope fields. */
export function realtimeFrame(event: DomainEvent): Record<string, unknown> {
  return {
    ...(event.payload as Record<string, unknown>),
    type: event.type,
    boardId: event.boardId,
    seq: event.seq,
    eventId: event.id,
    actorUserId: event.actorUserId,
  };
}
