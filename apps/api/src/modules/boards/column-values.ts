import { BadRequestException } from '@nestjs/common';
import type { ColumnSettings } from '../columns/column-type';
import { asString, isEmpty } from '../columns/helpers';
import { ALL_COLUMN_TYPES, columnTypes, type ColumnType } from '../columns/registry';

/**
 * Cell values and column settings, delegated to the column type registry
 * (modules/columns): each type owns the shape of its cell value.
 *
 * Values arrive as untrusted JSON, so every type normalises to a canonical shape
 * and rejects anything else. `null` always means "clear the cell" and is stored
 * as SQL NULL rather than an empty object, so readers can rely on a missing
 * value being absent rather than a differently-shaped empty.
 */

export type { ColumnSettings, DropdownOption, StatusLabel } from '../columns/column-type';
export { ratingMax } from '../columns/helpers';
export { ALL_COLUMN_TYPES, type ColumnType };

/** Columns whose cells can never be written (item metadata and computed columns). */
export const READ_ONLY_COLUMN_TYPES: ReadonlySet<string> = new Set(columnTypes.ids((d) => !d.capabilities.editable));

export function isReadOnlyColumnType(type: string): boolean {
  return columnTypes.isReadOnly(type);
}

/**
 * Validates and canonicalises a cell value for `columnType`.
 * Returns `null` to clear the cell.
 */
export function normalizeColumnValue(
  columnType: string,
  settings: ColumnSettings,
  raw: unknown,
): Record<string, unknown> | null {
  if (isEmpty(raw)) return null;
  const def = columnTypes.find(columnType);
  if (!def) throw new BadRequestException(`Column type "${columnType}" cannot be edited yet`);
  return def.normalizeValue(raw, settings);
}

/**
 * Validates and canonicalises `columns.settings` for a column type. Unknown
 * keys are dropped so stored settings never carry client junk.
 */
export function normalizeColumnSettings(columnType: string, raw: Record<string, unknown> | undefined): ColumnSettings {
  const input = raw ?? {};
  const out: ColumnSettings = { ...(columnTypes.find(columnType)?.normalizeSettings?.(input) ?? {}) };

  if (!isEmpty(input.summary)) {
    const summary = input.summary;
    if (!['sum', 'avg', 'min', 'max', 'count', 'none'].includes(summary as string)) {
      throw new BadRequestException('summary must be one of sum, avg, min, max, count, none');
    }
    out.summary = summary as ColumnSettings['summary'];
  }
  if (!isEmpty(input.description)) {
    const description = asString(input.description, 'description', 500).trim();
    if (description) out.description = description;
  }
  return out;
}

/** The user ids a value assigns, for notification fan-out. */
export function assignedUserIds(columnType: string, value: Record<string, unknown> | null): string[] {
  if (columnType !== 'people' || !value) return [];
  const ids = value.userIds;
  return Array.isArray(ids) ? ids.filter((id): id is string => typeof id === 'string') : [];
}

/** The team ids a People value assigns (`teamIds`), for notification fan-out and access checks. */
export function assignedTeamIds(columnType: string, value: Record<string, unknown> | null): string[] {
  if (columnType !== 'people' || !value) return [];
  const ids = value.teamIds;
  return Array.isArray(ids) ? ids.filter((id): id is string => typeof id === 'string') : [];
}

/** Default settings for a newly created column. */
export function defaultSettingsFor(columnType: string): ColumnSettings {
  return columnTypes.find(columnType)?.defaultSettings?.() ?? {};
}
