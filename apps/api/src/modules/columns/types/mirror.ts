import { parseIsoDate } from '../../relations/formula/values';
import { normalizeMirrorSettings } from '../../relations/settings';
import type { ColumnTypeDefinition, FieldKind } from '../column-type';
import { num, READ_ONLY_CAPS, readOnlyValue, str, strArray } from '../helpers';

/**
 * One column of the items linked through a connect-boards column, reduced to
 * a single cell (modules/relations/mirror.ts). Filters by its aggregated
 * value (`settings.resultKind`): number, date range start, people, or the
 * display text for status/text.
 */
export const mirrorType: ColumnTypeDefinition = {
  id: 'mirror',
  storage: 'computed',
  capabilities: READ_ONLY_CAPS(true),

  defaultSettings: () => ({ targets: {} }),
  normalizeSettings: (input) => normalizeMirrorSettings(input),
  normalizeValue: () => readOnlyValue('mirror'),

  filter: {
    kind(column): FieldKind {
      switch ((column.settings as Record<string, unknown> | null)?.resultKind) {
        case 'number':
          return 'number';
        case 'date':
          return 'date';
        case 'people':
          return 'people';
        default:
          return 'text';
      }
    },
    value(cell, _item, _column, kind) {
      if (!cell) return null;
      switch (kind) {
        case 'number':
          return num(cell.number);
        case 'date':
          return str(cell.from);
        case 'people':
          return strArray(cell.userIds);
        default:
          return str(cell.display);
      }
    },
  },
  sql: 'in-memory',

  display: (cell) => (cell ? String(cell.display ?? '') : ''),
  formula: {
    type(settings) {
      const k = settings.resultKind;
      return k === 'number' ? 'number' : k === 'date' ? 'date' : 'text';
    },
    value({ cell }) {
      if (!cell) return null;
      if (cell.kind === 'number') return typeof cell.number === 'number' ? cell.number : null;
      if (cell.kind === 'date') return typeof cell.from === 'string' ? parseIsoDate(cell.from) : null;
      return typeof cell.display === 'string' ? cell.display : null;
    },
  },
  transfer: {
    mapped: false,
    remapSettings(raw, columnIdMap, boardIdMap) {
      const s = typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : {};
      const col = (id: unknown) => (typeof id === 'string' ? (columnIdMap.get(id) ?? id) : id);
      if (s.connectColumnId) s.connectColumnId = col(s.connectColumnId);
      const targets = typeof s.targets === 'object' && s.targets !== null ? { ...(s.targets as Record<string, unknown>) } : {};
      const next: Record<string, unknown> = {};
      for (const [boardId, columnId] of Object.entries(targets)) {
        const mappedBoard = boardIdMap.get(boardId);
        next[mappedBoard ?? boardId] = mappedBoard ? col(columnId) : columnId;
      }
      s.targets = next;
      return s;
    },
  },
};
