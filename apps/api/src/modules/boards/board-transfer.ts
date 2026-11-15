import { columnTypes } from '../columns/registry';

/**
 * Pure helpers for moving an item between boards: which source columns land
 * on which target columns, and how a cell value is translated across two
 * columns' settings. Kept free of I/O so the rules are unit-testable.
 */

export interface TransferColumn {
  id: string;
  type: string;
  scope: string;
  title: string;
  settings: unknown;
}

export interface ColumnMapping {
  sourceColumnId: string;
  sourceTitle: string;
  sourceType: string;
  targetColumnId: string | null;
  targetTitle: string | null;
}

export interface TransferPlan {
  mapping: ColumnMapping[];
  dropped: Array<{ columnId: string; title: string; type: string }>;
}

/**
 * Read-only and computed columns carry no stored values, so they never need
 * mapping (`transfer.mapped` on their type definition). Connect boards and
 * time tracking keep their data in other tables (links, time entries) but
 * map like stored columns — see relations/relations-transfer.ts.
 */
function isUnmapped(type: string): boolean {
  return columnTypes.find(type)?.transfer.mapped === false;
}

/**
 * Pairs source columns with target columns of the same scope and type whose
 * titles match case-insensitively. Each target column is used at most once;
 * ties resolve in source order.
 */
export function planColumnMapping(source: TransferColumn[], target: TransferColumn[]): TransferPlan {
  const used = new Set<string>();
  const mapping: ColumnMapping[] = [];
  const dropped: TransferPlan['dropped'] = [];

  for (const column of source) {
    if (isUnmapped(column.type)) continue;
    const match = target.find(
      (t) =>
        !used.has(t.id) &&
        t.scope === column.scope &&
        t.type === column.type &&
        t.title.trim().toLowerCase() === column.title.trim().toLowerCase(),
    );
    if (match) used.add(match.id);
    mapping.push({
      sourceColumnId: column.id,
      sourceTitle: column.title,
      sourceType: column.type,
      targetColumnId: match?.id ?? null,
      targetTitle: match?.title ?? null,
    });
    if (!match) dropped.push({ columnId: column.id, title: column.title, type: column.type });
  }
  return { mapping, dropped };
}

/**
 * Translates a stored cell value so it is valid on the target column.
 * Status labels and dropdown/tags options are matched by text; anything that
 * cannot be matched is dropped (null when nothing survives). Other types copy
 * verbatim.
 */
export function remapCellValue(
  type: string,
  value: Record<string, unknown> | null,
  sourceSettings: unknown,
  targetSettings: unknown,
): Record<string, unknown> | null {
  if (!value) return null;
  const remap = columnTypes.find(type)?.transfer.remapValue;
  return remap ? remap(value, sourceSettings, targetSettings) : value;
}
