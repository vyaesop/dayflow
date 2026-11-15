import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import { arrayLength, capabilities, hasArray, strArray, uuidList } from '../helpers';

/** `{fileIds: [...]}` — attachments (rows in `files`). Only emptiness filters; sorts by count. */
export const filesType: ColumnTypeDefinition = {
  id: 'files',
  storage: 'cell',
  capabilities: capabilities(),

  normalizeValue: (raw) => uuidList(raw, 'files', 'fileIds', 'file'),

  filter: {
    kind: () => 'files',
    value: (cell) => strArray(cell?.fileIds),
    sortKey: (value) => (Array.isArray(value) && value.length > 0 ? value.length : null),
  },
  sql: {
    hasIds: (r) => hasArray(r.cell(), 'fileIds'),
    sortKey: (r) => ({ expr: sql`nullif(${arrayLength(sql`(${r.cell()} -> 'fileIds')`)}, 0)::float8`, type: 'number' }),
  },

  display: (cell) => (cell ? `${strArray(cell.fileIds).length} file(s)` : ''),
  formula: { type: () => 'number', value: ({ cell }) => strArray(cell?.fileIds).length },
  transfer: { mapped: true },
};
