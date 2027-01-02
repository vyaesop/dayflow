import { sql } from 'drizzle-orm';
import { items } from '../../../db/schema';
import { floatingFromInstant } from '../../relations/formula/values';
import type { ColumnTypeDefinition, QueryItem } from '../column-type';
import { localDayOf, num, READ_ONLY_CAPS, readOnlyValue } from '../helpers';

/**
 * Read-only columns rendered from the item row (no stored cell):
 * item id, creation log, last updated, auto number.
 */

function itemTimestamp(id: 'creation_log' | 'last_updated', field: 'createdAt' | 'updatedAt'): ColumnTypeDefinition {
  const column = field === 'createdAt' ? items.createdAt : items.updatedAt;
  return {
    id,
    storage: 'item',
    capabilities: READ_ONLY_CAPS(true),
    normalizeValue: () => readOnlyValue(id),
    // Compares on the timestamp reduced to the local calendar day, like every other date.
    filter: { kind: () => 'date', value: (_cell, item) => localDayOf(item[field]) },
    sql: { date: (r) => r.localDay(sql`${column}`) },
    display: (_cell, _column, item) => localDayOf(item[field]) ?? '',
    formula: {
      type: () => 'date',
      value: ({ item }) => (item[field] ? floatingFromInstant(new Date(item[field] as string)) : null),
    },
    transfer: { mapped: false },
  };
}

export const creationLogType = itemTimestamp('creation_log', 'createdAt');
export const lastUpdatedType = itemTimestamp('last_updated', 'updatedAt');

export const itemIdType: ColumnTypeDefinition = {
  id: 'item_id',
  storage: 'item',
  capabilities: READ_ONLY_CAPS(true),
  normalizeValue: () => readOnlyValue('item_id'),
  filter: { kind: () => 'number', value: (_cell, item: QueryItem) => num(item.serial) },
  sql: { number: () => sql`(${items.serial})::float8` },
  display: (_cell, _column, item) => (typeof item.serial === 'number' ? `#${item.serial}` : ''),
  formula: { type: () => 'number', value: ({ item }) => item.serial ?? null },
  transfer: { mapped: false },
};

/**
 * Positional: `applyView` stamps `item.autoNumber` (1-based board order
 * before filtering); the SQL path computes it as a window over the board.
 */
export const autoNumberType: ColumnTypeDefinition = {
  id: 'auto_number',
  storage: 'item',
  capabilities: READ_ONLY_CAPS(true),
  normalizeValue: () => readOnlyValue('auto_number'),
  filter: { kind: () => 'number', value: (_cell, item) => num(item.autoNumber) },
  sql: { number: (r) => sql`(${r.autoNumber()})::float8` },
  display: () => '',
  formula: { type: () => 'number', value: ({ item }) => item.autoNumber ?? null },
  transfer: { mapped: false },
};
