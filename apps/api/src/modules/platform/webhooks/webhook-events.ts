import type { DomainEvent } from '../../events/event-types';

/**
 * Public webhook event types and how domain events map onto them. The
 * public names are a stable contract (see docs/api/webhooks.md); domain
 * events may evolve underneath. One domain event can produce several
 * webhook events (a status cell change is both `cell.changed` and
 * `status.changed`).
 */
export const WEBHOOK_EVENT_TYPES = [
  'item.created',
  'subitem.created',
  'item.renamed',
  'item.moved',
  'item.archived',
  'item.deleted',
  'item.restored',
  'item.moved_to_board',
  'cell.changed',
  'status.changed',
  'update.created',
  'update.edited',
  'update.deleted',
  'group.created',
  'group.updated',
  'group.deleted',
  'column.created',
  'column.updated',
  'column.deleted',
  'board.updated',
  'board.archived',
  'board.deleted',
  'board.restored',
  'file.added',
  'file.removed',
  'file.version_added',
  'file.version_restored',
  'member.joined',
  'member.removed',
] as const;

export type WebhookEventType = (typeof WEBHOOK_EVENT_TYPES)[number];

/** Account-level events, only delivered to account-scoped webhooks. */
export const ACCOUNT_EVENT_TYPES: ReadonlySet<WebhookEventType> = new Set(['member.joined', 'member.removed']);

export function isWebhookEventType(value: string): value is WebhookEventType {
  return value === '*' || (WEBHOOK_EVENT_TYPES as readonly string[]).includes(value);
}

export interface MappedEvent {
  type: WebhookEventType;
  data: Record<string, unknown>;
}

/** The public webhook events a domain event produces (possibly none). */
export function mapDomainEvent(event: DomainEvent): MappedEvent[] {
  const p = event.payload as Record<string, unknown>;
  switch (event.type) {
    case 'item.created': {
      const item = (p.item ?? {}) as Record<string, unknown>;
      return [{ type: item.parentItemId ? 'subitem.created' : 'item.created', data: { groupId: p.groupId, item } }];
    }
    case 'item.updated': {
      const patch = (p.patch ?? {}) as Record<string, unknown>;
      return typeof patch.name === 'string' ? [{ type: 'item.renamed', data: { itemId: p.itemId, name: patch.name } }] : [];
    }
    case 'item.moved':
      return [{ type: 'item.moved', data: { itemId: p.itemId, groupId: p.groupId, fromGroupId: p.fromGroupId } }];
    case 'item.deleted': {
      const reason = p.reason as string;
      const type: WebhookEventType =
        reason === 'archived' ? 'item.archived' : reason === 'moved_to_board' ? 'item.moved_to_board' : 'item.deleted';
      return [{ type, data: { itemId: p.itemId, reason } }];
    }
    case 'cell.changed': {
      if (p.redacted) return []; // a column the webhook's creator cannot see
      const data = {
        itemId: p.itemId,
        columnId: p.columnId,
        columnType: p.columnType,
        value: p.value,
        previousValue: p.previous,
      };
      const out: MappedEvent[] = [{ type: 'cell.changed', data }];
      if (p.columnType === 'status') {
        out.push({
          type: 'status.changed',
          data: {
            ...data,
            labelId: (p.value as { labelId?: string } | null)?.labelId ?? null,
            previousLabelId: (p.previous as { labelId?: string } | null)?.labelId ?? null,
          },
        });
      }
      return out;
    }
    case 'update.created':
      return [
        {
          type: 'update.created',
          data: { updateId: p.updateId, itemId: p.itemId, parentId: p.parentId, authorUserId: p.authorUserId, snippet: p.snippet },
        },
      ];
    case 'update.edited':
      return [{ type: 'update.edited', data: { updateId: p.updateId, itemId: p.itemId } }];
    case 'update.deleted':
      return [{ type: 'update.deleted', data: { updateId: p.updateId, itemId: p.itemId } }];
    case 'group.created':
      return [{ type: 'group.created', data: { group: stripItems(p.group) } }];
    case 'group.updated':
      return [{ type: 'group.updated', data: { groupId: p.groupId, patch: p.patch } }];
    case 'group.deleted':
      return [{ type: 'group.deleted', data: { groupId: p.groupId } }];
    case 'column.created':
      return [{ type: 'column.created', data: { column: p.column } }];
    case 'column.updated':
      if (p.redacted) return [];
      return [{ type: 'column.updated', data: { columnId: p.columnId, patch: p.patch } }];
    case 'column.deleted':
      return [{ type: 'column.deleted', data: { columnId: p.columnId } }];
    case 'board.updated':
      return [{ type: 'board.updated', data: { patch: p.patch } }];
    case 'board.archived':
      return [{ type: 'board.archived', data: { name: p.name } }];
    case 'board.trashed':
    case 'board.deleted':
      return [{ type: 'board.deleted', data: { name: p.name, permanent: event.type === 'board.deleted' } }];
    case 'board.restored':
      return [{ type: 'board.restored', data: { name: p.name } }];
    case 'file.added':
      return [{ type: 'file.added', data: { ...p } }];
    case 'file.removed':
      return [{ type: 'file.removed', data: { ...p } }];
    case 'file.version_added':
      return [{ type: 'file.version_added', data: { ...p } }];
    case 'file.version_restored':
      return [{ type: 'file.version_restored', data: { ...p } }];
    case 'account.member_joined':
      return [{ type: 'member.joined', data: { userId: p.userId, role: p.role } }];
    case 'account.member_removed':
      return [{ type: 'member.removed', data: { userId: p.userId } }];
    default:
      return [];
  }
}

function stripItems(group: unknown): unknown {
  if (typeof group !== 'object' || group === null) return group;
  const rest = { ...(group as Record<string, unknown>) };
  delete rest.items;
  return rest;
}

/** True when a webhook subscribed to `subscribed` wants `type`. */
export function wantsEvent(subscribed: readonly string[], type: WebhookEventType): boolean {
  return subscribed.includes('*') || subscribed.includes(type);
}

/** The JSON body delivered for one event. */
export function webhookBody(input: {
  id: string;
  type: string;
  webhookId: string;
  accountId: string;
  boardId: string | null;
  itemId: string | null;
  actorUserId: string | null;
  occurredAt: Date;
  data: unknown;
}): string {
  return JSON.stringify({
    id: input.id,
    type: input.type,
    occurredAt: input.occurredAt.toISOString(),
    webhookId: input.webhookId,
    accountId: input.accountId,
    boardId: input.boardId,
    itemId: input.itemId,
    actorUserId: input.actorUserId,
    data: input.data,
  });
}
