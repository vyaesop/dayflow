import { and, asc, count, getTableColumns } from 'drizzle-orm';
import type { Database } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { anyOf } from '../../db/sql-helpers';
import { columnValues, items, updates } from '../../db/schema';
import { presentItem, type ItemPayload, type ItemRecord } from './presenters';

/**
 * Every `items` column except the generated `search_vector`, which only the
 * search index needs; selecting it would ship a tsvector per row for nothing.
 */
export const itemFields = (() => {
  const all = getTableColumns(items);
  const out: Partial<typeof all> = {};
  for (const [key, column] of Object.entries(all) as Array<[keyof typeof all, (typeof all)[keyof typeof all]]>) {
    if (key !== 'searchVector') (out as Record<string, unknown>)[key] = column;
  }
  return out as Omit<typeof all, 'searchVector'>;
})();

/**
 * Presents a page of top-level item rows the way the full board payload does:
 * values, update counts and live subitems (with their own values) nested
 * under each parent. Three queries whatever the page size, each binding its
 * id list as a single array parameter.
 */
export async function loadItemPayloads(db: Database, rows: ItemRecord[]): Promise<ItemPayload[]> {
  if (rows.length === 0) return [];
  const parentIds = rows.map((r) => r.id);
  const subRows = await db
    .select(itemFields)
    .from(items)
    .where(and(anyOf(items.parentItemId, parentIds), itemIsLive()))
    .orderBy(asc(items.position), asc(items.id));

  const allIds = [...parentIds, ...subRows.map((s) => s.id)];
  const [valueRows, updateCounts] = await Promise.all([
    db
      .select({ itemId: columnValues.itemId, columnId: columnValues.columnId, value: columnValues.value })
      .from(columnValues)
      .where(anyOf(columnValues.itemId, allIds)),
    db
      .select({ itemId: updates.itemId, n: count() })
      .from(updates)
      .where(anyOf(updates.itemId, allIds))
      .groupBy(updates.itemId),
  ]);

  const valuesByItem = new Map<string, Record<string, unknown>>();
  for (const v of valueRows) {
    const bag = valuesByItem.get(v.itemId) ?? {};
    bag[v.columnId] = v.value;
    valuesByItem.set(v.itemId, bag);
  }
  const updatesByItem = new Map<string, number>();
  for (const u of updateCounts) if (u.itemId) updatesByItem.set(u.itemId, Number(u.n));
  const subsByParent = new Map<string, ItemRecord[]>();
  for (const s of subRows) {
    const list = subsByParent.get(s.parentItemId!) ?? [];
    list.push(s);
    subsByParent.set(s.parentItemId!, list);
  }

  const present = (row: ItemRecord, subitems: ItemPayload[] = []) =>
    presentItem(row, valuesByItem.get(row.id) ?? {}, updatesByItem.get(row.id) ?? 0, subitems);
  return rows.map((row) => present(row, (subsByParent.get(row.id) ?? []).map((s) => present(s))));
}
