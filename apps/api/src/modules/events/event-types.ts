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
  'item.created': { groupId: string; item: ItemPayload };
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

  'account.invitation_created': { invitationId: string; email: string; role: string };
  'account.member_joined': { userId: string; role: string };
  'account.member_role_changed': { userId: string; role: string; previousRole: string };
  'account.member_status_changed': { userId: string; status: string };
  'account.member_removed': { userId: string };

  // Developer platform (tokens, webhooks, import/export) — audit-worthy, no realtime frames.
  'account.api_token_created': { tokenId: string; kind: string; name: string; scopes: string[]; ownerUserId: string };
  'account.api_token_revoked': { tokenId: string; kind: string; name: string; ownerUserId: string };
  'account.webhook_created': { webhookId: string; boardId: string | null; url: string; events: string[] };
  'account.webhook_updated': { webhookId: string; changes: string[] };
  'account.webhook_deleted': { webhookId: string; url: string };
  'account.webhook_disabled': { webhookId: string; url: string; reason: string; consecutiveFailures: number };
  'account.import_started': { importId: string; source: string; fileName: string; boardId: string | null };
  'account.import_finished': { importId: string; boardId: string | null; status: string; createdItems: number; errorCount: number };
  'account.export_requested': { exportId: string; boardId: string; format: string };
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
