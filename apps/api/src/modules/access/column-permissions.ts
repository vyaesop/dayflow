import { BadRequestException } from '@nestjs/common';

/**
 * Column permissions: who may edit a column's cells, and optionally who may
 * see them at all. Stored on `columns.permissions`:
 *
 * ```json
 * { "edit": { "userIds": [...], "teamIds": [...] },   // null/absent = every editor
 *   "view": { "userIds": [...], "teamIds": [...] } }  // null/absent = everyone who sees the board
 * ```
 *
 * Board owners and account admins are always allowed (they could change the
 * restriction anyway). Someone who cannot view a column cannot edit it.
 *
 * Read paths strip view-restricted cells with `stripHiddenValues` /
 * `redactItem` / `redactEventPayload` — everything that returns cell values
 * must go through them (see docs/api/teams-permissions.md for the list).
 */

export interface PermissionTarget {
  userIds: string[];
  teamIds: string[];
}

export interface ColumnPermissions {
  edit: PermissionTarget | null;
  view: PermissionTarget | null;
}

/** Who is asking, reduced to what column rules need. */
export interface ColumnViewer {
  userId: string;
  teamIds: ReadonlyArray<string>;
  /** Board owner (direct or via a team) or account admin. */
  isManager: boolean;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_TARGETS = 500;

function targetFrom(raw: unknown, field: string): PermissionTarget | null {
  if (raw === null || raw === undefined) return null;
  if (typeof raw !== 'object' || Array.isArray(raw)) throw new BadRequestException(`${field} must be an object or null`);
  const r = raw as Record<string, unknown>;
  for (const key of Object.keys(r)) {
    if (key !== 'userIds' && key !== 'teamIds') throw new BadRequestException(`${field}.${key} is not a known field`);
  }
  const ids = (value: unknown, name: string): string[] => {
    if (value === undefined || value === null) return [];
    if (!Array.isArray(value)) throw new BadRequestException(`${field}.${name} must be an array`);
    if (value.length > MAX_TARGETS) throw new BadRequestException(`${field}.${name} may hold at most ${MAX_TARGETS} ids`);
    for (const id of value) {
      if (typeof id !== 'string' || !UUID.test(id)) throw new BadRequestException(`${field}.${name} must contain ids`);
    }
    return [...new Set((value as string[]).map((id) => id.toLowerCase()))];
  };
  return { userIds: ids(r.userIds, 'userIds'), teamIds: ids(r.teamIds, 'teamIds') };
}

/** Validates client input (strict: unknown keys are rejected). Returns null for "no restrictions". */
export function normalizeColumnPermissions(raw: unknown): ColumnPermissions | null {
  if (raw === null || raw === undefined) return null;
  if (typeof raw !== 'object' || Array.isArray(raw)) throw new BadRequestException('permissions must be an object or null');
  const r = raw as Record<string, unknown>;
  for (const key of Object.keys(r)) {
    if (key !== 'edit' && key !== 'view') throw new BadRequestException(`permissions.${key} is not a known field`);
  }
  const edit = targetFrom(r.edit, 'permissions.edit');
  const view = targetFrom(r.view, 'permissions.view');
  return edit || view ? { edit, view } : null;
}

/** Reads the stored jsonb leniently (never throws on old/odd rows). */
export function parseColumnPermissions(stored: unknown): ColumnPermissions | null {
  try {
    return normalizeColumnPermissions(stored);
  } catch {
    // A malformed stored value fails closed: only managers may view/edit.
    return { edit: { userIds: [], teamIds: [] }, view: { userIds: [], teamIds: [] } };
  }
}

function inTarget(target: PermissionTarget, viewer: ColumnViewer): boolean {
  return target.userIds.includes(viewer.userId) || target.teamIds.some((id) => viewer.teamIds.includes(id));
}

export function canViewColumn(stored: unknown, viewer: ColumnViewer): boolean {
  if (viewer.isManager) return true;
  const perms = parseColumnPermissions(stored);
  return !perms?.view || inTarget(perms.view, viewer);
}

export function canEditColumn(stored: unknown, viewer: ColumnViewer): boolean {
  if (viewer.isManager) return true;
  if (!canViewColumn(stored, viewer)) return false;
  const perms = parseColumnPermissions(stored);
  return !perms?.edit || inTarget(perms.edit, viewer);
}

/** Ids of the columns whose cells `viewer` may not see. */
export function hiddenColumnIdsFor(
  columns: ReadonlyArray<{ id: string; permissions: unknown }>,
  viewer: ColumnViewer,
): Set<string> {
  const hidden = new Set<string>();
  if (viewer.isManager) return hidden;
  for (const column of columns) {
    if (column.permissions != null && !canViewColumn(column.permissions, viewer)) hidden.add(column.id);
  }
  return hidden;
}

/** A copy of a `{columnId: value}` bag without hidden columns (same object when nothing is hidden). */
export function stripHiddenValues<T>(values: Record<string, T>, hidden: ReadonlySet<string>): Record<string, T> {
  if (hidden.size === 0) return values;
  let changed = false;
  const out: Record<string, T> = {};
  for (const [columnId, value] of Object.entries(values)) {
    if (hidden.has(columnId)) changed = true;
    else out[columnId] = value;
  }
  return changed ? out : values;
}

interface ItemLike {
  values: Record<string, unknown>;
  subitems?: ItemLike[];
}

/** An item payload (with its subitems) stripped of hidden cells. */
export function redactItem<T extends ItemLike>(item: T, hidden: ReadonlySet<string>): T {
  if (hidden.size === 0) return item;
  return {
    ...item,
    values: stripHiddenValues(item.values, hidden),
    ...(item.subitems ? { subitems: item.subitems.map((s) => redactItem(s, hidden)) } : {}),
  };
}

/**
 * A domain event payload as `viewer` may see it. Events are never dropped (that
 * would open a gap in the board's `seq`); cells of hidden columns are blanked
 * and flagged `redacted: true` instead.
 */
export function redactEventPayload(type: string, payload: unknown, hidden: ReadonlySet<string>): unknown {
  if (hidden.size === 0 || typeof payload !== 'object' || payload === null) return payload;
  const p = payload as Record<string, unknown>;
  switch (type) {
    case 'cell.changed':
      return typeof p.columnId === 'string' && hidden.has(p.columnId)
        ? { ...p, value: null, previous: null, redacted: true }
        : payload;
    case 'item.created':
      return p.item && typeof p.item === 'object' ? { ...p, item: redactItem(p.item as ItemLike, hidden) } : payload;
    case 'column.updated':
      return typeof p.columnId === 'string' && hidden.has(p.columnId) ? { ...p, patch: {}, redacted: true } : payload;
    case 'file.added':
    case 'file.version_added':
    case 'file.version_restored':
      // A document in a hidden Files column: keep only identifiers.
      return typeof p.columnId === 'string' && hidden.has(p.columnId)
        ? { fileId: p.fileId, itemId: p.itemId, columnId: p.columnId, redacted: true }
        : payload;
    default:
      return payload;
  }
}

/** An activity-log payload with the before/after of hidden cells removed. */
export function redactActivityPayload(payload: unknown, hidden: ReadonlySet<string>): unknown {
  if (hidden.size === 0 || typeof payload !== 'object' || payload === null) return payload;
  const p = payload as Record<string, unknown>;
  if (typeof p.columnId !== 'string' || !hidden.has(p.columnId)) return payload;
  // Keep only identifiers; titles and values of a hidden column are not shown.
  const out: Record<string, unknown> = { columnId: p.columnId, redacted: true };
  if (typeof p.entryId === 'string') out.entryId = p.entryId;
  if (typeof p.event === 'string') out.event = p.event;
  return out;
}
