import type { DomainEvent, DomainEventType } from '../events/event-types';
import type { TriggerSpec, TriggerType } from './automation-config';

/**
 * Pure decisions of the automation engine: which events a trigger reacts
 * to, loop protection and the per-board rate limit.
 */

/**
 * Events produced by automations carry `via.depth`: 1 for a write made by a
 * rule that a person (or the clock) triggered, 2 for a write made by a rule
 * that reacted to that, and so on. A rule that would react to an event of
 * this depth is stopped and logs a `stopped / loop` run instead.
 */
export const MAX_CAUSATION_DEPTH = 3;

/** Default ceiling of automation runs per board per minute (`AUTOMATIONS_MAX_RUNS_PER_MINUTE`). */
export const DEFAULT_MAX_RUNS_PER_MINUTE = 120;

/** Which domain events can fire each event-driven trigger type. */
export const EVENT_TRIGGERS: Partial<Record<DomainEventType, TriggerType[]>> = {
  'item.created': ['item_created', 'subitem_created'],
  'cell.changed': ['column_changed', 'status_changed', 'person_assigned'],
  'item.moved': ['item_moved_to_group'],
  'item.deleted': ['item_archived'],
  'update.created': ['update_posted'],
  'file.version_added': ['file_version_added'],
  'file.version_restored': ['file_version_added'],
  'approval.changed': ['approval_approved', 'approval_rejected', 'approval_step_reached'],
};

/** Causation depth of an event: how many automation hops produced it (0 = a person). */
export function causationDepth(event: Pick<DomainEvent, 'payload'>): number {
  const via = (event.payload as { via?: { depth?: unknown } } | null)?.via;
  const depth = via?.depth;
  return typeof depth === 'number' && Number.isInteger(depth) && depth >= 0 ? depth : 0;
}

/** True when a rule reacting to an event of `depth` must stop instead of acting. */
export function isLoop(depth: number, max = MAX_CAUSATION_DEPTH): boolean {
  return depth >= max;
}

/** Whether another run fits the per-board budget, given the runs already started this minute. */
export function withinRateLimit(runsLastMinute: number, max: number): boolean {
  return runsLastMinute < max;
}

function asRecord(v: unknown): Record<string, unknown> | null {
  return typeof v === 'object' && v !== null && !Array.isArray(v) ? (v as Record<string, unknown>) : null;
}

function ids(v: unknown, key: string): string[] {
  const list = asRecord(v)?.[key];
  return Array.isArray(list) ? list.filter((x): x is string => typeof x === 'string') : [];
}

function canonical(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(canonical).join(',')}]`;
  const r = asRecord(v);
  if (r) {
    return `{${Object.keys(r)
      .sort()
      .map((k) => `${JSON.stringify(k)}:${canonical(r[k])}`)
      .join(',')}}`;
  }
  return JSON.stringify(v ?? null);
}

export function sameCell(a: unknown, b: unknown): boolean {
  return canonical(a ?? null) === canonical(b ?? null);
}

/**
 * "Changes to <expected>": status compares the label, multi-value columns
 * (people, tags, dropdown) match when the cell now includes every expected
 * id, everything else compares the canonical value. `null` = was cleared.
 */
export function cellMatches(columnType: string, actual: unknown, expected: unknown): boolean {
  if (expected === null) return actual === null || actual === undefined;
  if (actual === null || actual === undefined) return false;
  switch (columnType) {
    case 'status':
      return asRecord(actual)?.labelId === asRecord(expected)?.labelId;
    case 'people':
    case 'vote': {
      const have = ids(actual, 'userIds');
      return ids(expected, 'userIds').every((id) => have.includes(id));
    }
    case 'tags':
    case 'dropdown': {
      const have = ids(actual, 'optionIds');
      return ids(expected, 'optionIds').every((id) => have.includes(id));
    }
    default:
      return sameCell(actual, expected);
  }
}

/** People newly present in a people cell. */
export function addedUserIds(previous: unknown, next: unknown): string[] {
  const was = new Set(ids(previous, 'userIds'));
  return ids(next, 'userIds').filter((id) => !was.has(id));
}

/** The item a triggering event is about (updates name it in the payload). */
export function eventItemId(event: Pick<DomainEvent, 'type' | 'itemId' | 'payload'>): string | null {
  if (event.type === 'update.created') return ((event.payload as { itemId?: string | null }).itemId ?? null) || null;
  return event.itemId;
}

/**
 * Whether `event` fires `trigger`. Pure and cheap: the dispatcher calls it
 * for every candidate rule, and the run job calls it again against the rule
 * as it stands when the job runs.
 */
export function matchesTrigger(trigger: TriggerSpec, event: Pick<DomainEvent, 'type' | 'itemId' | 'payload'>): boolean {
  const p = event.payload as unknown as Record<string, unknown>;
  switch (trigger.type) {
    case 'item_created':
    case 'subitem_created': {
      if (event.type !== 'item.created' || p.source) return false;
      const item = asRecord(p.item);
      const isSub = typeof item?.parentItemId === 'string';
      return trigger.type === 'subitem_created' ? isSub : !isSub;
    }
    case 'column_changed': {
      if (event.type !== 'cell.changed' || p.columnId !== trigger.config.columnId) return false;
      if (sameCell(p.value, p.previous)) return false;
      if (!('value' in trigger.config)) return true;
      return cellMatches(String(p.columnType), p.value, trigger.config.value) && !cellMatches(String(p.columnType), p.previous, trigger.config.value);
    }
    case 'status_changed': {
      if (event.type !== 'cell.changed' || p.columnId !== trigger.config.columnId) return false;
      const from = asRecord(p.previous)?.labelId ?? null;
      const to = asRecord(p.value)?.labelId ?? null;
      if (from === to) return false;
      if (trigger.config.fromLabelId && from !== trigger.config.fromLabelId) return false;
      if (trigger.config.toLabelId && to !== trigger.config.toLabelId) return false;
      return true;
    }
    case 'person_assigned': {
      if (event.type !== 'cell.changed' || p.columnId !== trigger.config.columnId) return false;
      const added = addedUserIds(p.previous, p.value);
      return trigger.config.userId ? added.includes(trigger.config.userId) : added.length > 0;
    }
    case 'item_moved_to_group':
      if (event.type !== 'item.moved' || p.groupId === p.fromGroupId) return false;
      return !trigger.config.groupId || p.groupId === trigger.config.groupId;
    case 'update_posted':
      return event.type === 'update.created' && typeof p.itemId === 'string';
    case 'item_archived':
      return event.type === 'item.deleted' && p.reason === 'archived';
    case 'file_version_added':
      if (event.type !== 'file.version_added' && event.type !== 'file.version_restored') return false;
      if (typeof p.itemId !== 'string') return false;
      return !trigger.config.columnId || p.columnId === trigger.config.columnId;
    case 'approval_approved':
    case 'approval_rejected':
      if (event.type !== 'approval.changed' || p.columnId !== trigger.config.columnId) return false;
      return p.outcome === (trigger.type === 'approval_approved' ? 'approved' : 'rejected');
    case 'approval_step_reached':
      if (event.type !== 'approval.changed' || p.columnId !== trigger.config.columnId) return false;
      if (typeof p.stepReached !== 'number') return false;
      return trigger.config.step === undefined || p.stepReached === trigger.config.step;
    default:
      // date_arrives and recurring are driven by the clock, never by an event.
      return false;
  }
}
