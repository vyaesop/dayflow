import { normalizeProgressSettings } from '../../relations/settings';
import type { ColumnTypeDefinition } from '../column-type';
import { num, READ_ONLY_CAPS, readOnlyValue } from '../helpers';

/** Weighted share of done status labels (settings: `columns: [{columnId, weight}]`); `{percent}` at read time. */
export const progressType: ColumnTypeDefinition = {
  id: 'progress',
  storage: 'computed',
  capabilities: READ_ONLY_CAPS(true),

  defaultSettings: () => ({ columns: [] }),
  normalizeSettings: (input) => normalizeProgressSettings(input),
  normalizeValue: () => readOnlyValue('progress'),

  filter: { kind: () => 'number', value: (cell) => num(cell?.percent) },
  sql: 'in-memory',

  display: (cell) => (typeof cell?.percent === 'number' ? `${cell.percent}%` : ''),
  formula: { type: () => 'number', value: ({ cell }) => (typeof cell?.percent === 'number' ? cell.percent : null) },
  transfer: {
    mapped: false,
    remapSettings(raw, columnIdMap) {
      const s = typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : {};
      if (Array.isArray(s.columns)) {
        s.columns = (s.columns as Array<{ columnId: string; weight: number }>).map((c) => ({
          ...c,
          columnId: typeof c.columnId === 'string' ? (columnIdMap.get(c.columnId) ?? c.columnId) : c.columnId,
        }));
      }
      return s;
    },
  },
};
