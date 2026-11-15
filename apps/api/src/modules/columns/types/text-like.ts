import type { CellValue, ColumnSettings, ColumnTypeDefinition } from '../column-type';
import { capabilities, jsonText, str } from '../helpers';

/**
 * Shared shape of the single-string types (text, long text, email, phone,
 * link, location): the value lives at one jsonb key, filters as `text`, sorts
 * case-insensitively, mirrors and formula-references as text.
 */
export function textLike(spec: {
  id: string;
  key: string;
  normalizeValue(raw: unknown, settings: ColumnSettings): CellValue | null;
  searchKey?: 'text';
}): ColumnTypeDefinition {
  const { id, key } = spec;
  const read = (cell: CellValue | null) => str(cell?.[key]);
  return {
    id,
    storage: 'cell',
    capabilities: capabilities(),
    normalizeValue: spec.normalizeValue,
    filter: {
      kind: () => 'text',
      value: (cell) => read(cell),
    },
    sql: { text: (r) => jsonText(r.cell(), key) },
    display: (cell) => (cell ? String(cell[key] ?? '') : ''),
    searchKey: spec.searchKey,
    formula: { type: () => 'text', value: ({ cell }) => read(cell) },
    mirror: { kind: 'text', text: (cell) => read(cell) },
    transfer: { mapped: true },
  };
}
