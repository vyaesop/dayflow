import { and, eq, inArray, ne, or, sql } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { columns, itemLinks, items, timeEntries } from '../../db/schema';
import { remapFormulaRefs } from './formula';

/**
 * What happens to links, link-backed and computed columns when items move
 * or are duplicated. Decisions (documented in docs/api/relations.md):
 *
 * Move to another board
 * - Typed links (blocks, relates_to, duplicates, clones, parent) are between
 *   items, so they survive unchanged. Same-board `blocks` links become
 *   cross-board ones: still links, no longer in a Dependency column.
 * - Connect links the item owns follow the column mapping (same title and
 *   type) when the target column connects the linked item's board;
 *   otherwise they are dropped like any unmapped cell. Links other items
 *   hold to the moving item stay.
 * - Time entries move to the mapped Time tracking column, or are dropped.
 * - Mirror/formula/progress/dependency hold no data: they recompute.
 *
 * Duplicate an item
 * - Its connect cells are copied (the copy links the same items).
 * - Typed links, dependencies and time entries are not copied: they describe
 *   the original's own work.
 *
 * Duplicate a board (with items)
 * - Column settings are remapped to the copy's column ids (formulas, mirror,
 *   progress, dependency); a connect column that pointed at the board itself
 *   points at the copy; two-way pairings are not copied.
 * - Links between two copied items are copied between the copies; connect
 *   links to other boards are copied one-way. Time entries are not copied.
 */

function settingsOf(raw: unknown): Record<string, unknown> {
  return typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : {};
}

/** Settings of a duplicated column, with column (and self-board) ids remapped. */
export function remapRelationSettings(
  type: string,
  raw: unknown,
  columnIdMap: Map<string, string>,
  boardIdMap: Map<string, string>,
): unknown {
  const s = settingsOf(raw);
  const col = (id: unknown) => (typeof id === 'string' ? (columnIdMap.get(id) ?? id) : id);
  switch (type) {
    case 'formula':
      if (typeof s.formula === 'string') s.formula = remapFormulaRefs(s.formula, columnIdMap);
      return s;
    case 'dependency':
      if (s.dateColumnId) s.dateColumnId = col(s.dateColumnId);
      return s;
    case 'progress':
      if (Array.isArray(s.columns)) {
        s.columns = (s.columns as Array<{ columnId: string; weight: number }>).map((c) => ({ ...c, columnId: col(c.columnId) as string }));
      }
      return s;
    case 'mirror': {
      if (s.connectColumnId) s.connectColumnId = col(s.connectColumnId);
      const targets = settingsOf(s.targets);
      const next: Record<string, unknown> = {};
      for (const [boardId, columnId] of Object.entries(targets)) {
        const mappedBoard = boardIdMap.get(boardId);
        next[mappedBoard ?? boardId] = mappedBoard ? col(columnId) : columnId;
      }
      s.targets = next;
      return s;
    }
    case 'connect_boards':
      if (Array.isArray(s.boardIds)) s.boardIds = (s.boardIds as string[]).map((id) => boardIdMap.get(id) ?? id);
      delete s.pairedColumnId;
      delete s.twoWay;
      return s;
    default:
      return raw;
  }
}

/** Move to board: re-homes the moving items' connect links and time entries through the column mapping. */
export async function moveItemRelations(
  exec: Executor,
  movingIds: string[],
  mapping: Array<{ sourceColumnId: string; targetColumnId: string | null }>,
  sourceCols: Array<{ id: string; type: string }>,
  targetCols: Array<{ id: string; type: string; settings: unknown }>,
): Promise<void> {
  if (movingIds.length === 0) return;
  const mapped = new Map(mapping.map((m) => [m.sourceColumnId, m.targetColumnId] as const));
  const targetById = new Map(targetCols.map((c) => [c.id, c] as const));

  const connectIds = sourceCols.filter((c) => c.type === 'connect_boards').map((c) => c.id);
  if (connectIds.length) {
    const links = await exec
      .select({ id: itemLinks.id, columnId: itemLinks.columnId, targetItemId: itemLinks.targetItemId })
      .from(itemLinks)
      .where(and(inArray(itemLinks.sourceItemId, movingIds), inArray(itemLinks.columnId, connectIds)));
    if (links.length) {
      const targets = await exec
        .select({ id: items.id, boardId: items.boardId })
        .from(items)
        .where(inArray(items.id, [...new Set(links.map((l) => l.targetItemId))]));
      const boardOf = new Map(targets.map((t) => [t.id, t.boardId] as const));
      for (const link of links) {
        const targetColumnId = link.columnId ? mapped.get(link.columnId) : null;
        const targetColumn = targetColumnId ? targetById.get(targetColumnId) : undefined;
        const boardIds = (settingsOf(targetColumn?.settings).boardIds as string[] | undefined) ?? [];
        const keep = targetColumn && boardIds.includes(boardOf.get(link.targetItemId) ?? '');
        if (keep) await exec.update(itemLinks).set({ columnId: targetColumn.id }).where(eq(itemLinks.id, link.id));
        else await exec.delete(itemLinks).where(eq(itemLinks.id, link.id));
      }
    }
  }

  for (const column of sourceCols.filter((c) => c.type === 'time_tracking')) {
    const target = mapped.get(column.id);
    const where = and(inArray(timeEntries.itemId, movingIds), eq(timeEntries.columnId, column.id));
    if (target && targetById.get(target)?.type === 'time_tracking') {
      await exec.update(timeEntries).set({ columnId: target }).where(where);
    } else {
      await exec.delete(timeEntries).where(where);
    }
  }
}

/** Duplicate item: the copy links the same items in every connect column of the board. */
export async function copyItemConnections(
  exec: Executor,
  accountId: string,
  userId: string,
  boardId: string,
  fromItemId: string,
  toItemId: string,
): Promise<void> {
  const connectCols = await exec
    .select({ id: columns.id, settings: columns.settings })
    .from(columns)
    .where(and(eq(columns.boardId, boardId), eq(columns.type, 'connect_boards')));
  if (connectCols.length === 0) return;
  const pairedOf = new Map<string, string>();
  for (const c of connectCols) {
    const paired = settingsOf(c.settings).pairedColumnId;
    if (typeof paired === 'string') pairedOf.set(paired, c.id);
  }
  const links = await exec
    .select()
    .from(itemLinks)
    .where(
      or(
        and(eq(itemLinks.sourceItemId, fromItemId), inArray(itemLinks.columnId, connectCols.map((c) => c.id))),
        pairedOf.size ? and(eq(itemLinks.targetItemId, fromItemId), inArray(itemLinks.columnId, [...pairedOf.keys()])) : undefined,
      ),
    );
  const rows = links.map((l) => {
    const own = l.sourceItemId === fromItemId;
    return {
      accountId,
      kind: 'connect' as const,
      sourceItemId: toItemId,
      targetItemId: own ? l.targetItemId : l.sourceItemId,
      columnId: own ? l.columnId : pairedOf.get(l.columnId!)!,
      createdByUserId: userId,
    };
  });
  if (rows.length) await exec.insert(itemLinks).values(rows).onConflictDoNothing();
}

/** Duplicate board: copies links held by copied items, remapping both ends and connect columns. */
export async function copyBoardLinks(
  exec: Executor,
  accountId: string,
  userId: string,
  itemIdMap: Map<string, string>,
  columnIdMap: Map<string, string>,
): Promise<void> {
  const sourceIds = [...itemIdMap.keys()];
  if (sourceIds.length === 0) return;
  const links = await exec
    .select()
    .from(itemLinks)
    .where(and(sql`${itemLinks.sourceItemId} = any(${sql.param(sourceIds)}::uuid[])`, ne(itemLinks.kind, 'connect')));
  const connectLinks = columnIdMap.size
    ? await exec
        .select()
        .from(itemLinks)
        .where(and(sql`${itemLinks.sourceItemId} = any(${sql.param(sourceIds)}::uuid[])`, inArray(itemLinks.columnId, [...columnIdMap.keys()])))
    : [];
  const rows = [
    // Typed links only when both ends were copied (a copy has no business blocking the originals).
    ...links
      .filter((l) => itemIdMap.has(l.targetItemId))
      .map((l) => ({
        accountId,
        kind: l.kind,
        sourceItemId: itemIdMap.get(l.sourceItemId)!,
        targetItemId: itemIdMap.get(l.targetItemId)!,
        columnId: null,
        createdByUserId: userId,
      })),
    ...connectLinks.map((l) => ({
      accountId,
      kind: 'connect' as const,
      sourceItemId: itemIdMap.get(l.sourceItemId)!,
      targetItemId: itemIdMap.get(l.targetItemId) ?? l.targetItemId,
      columnId: columnIdMap.get(l.columnId!)!,
      createdByUserId: userId,
    })),
  ];
  if (rows.length) await exec.insert(itemLinks).values(rows).onConflictDoNothing();
}
