import { formulaCellValue, remapFormulaRefs, type FormulaCell } from '../../relations/formula';
import { normalizeFormulaSettings } from '../../relations/settings';
import type { ColumnTypeDefinition, FieldKind } from '../column-type';
import { num, READ_ONLY_CAPS, readOnlyValue, str } from '../helpers';

/**
 * Computed at read time from the item's other cells (modules/relations/formula).
 * Filters by its result type (recorded as `settings.resultType`): number,
 * date, checkbox for booleans, text otherwise — errors count as empty.
 */
export const formulaType: ColumnTypeDefinition = {
  id: 'formula',
  storage: 'computed',
  capabilities: READ_ONLY_CAPS(true),

  defaultSettings: () => ({ formula: '' }),
  normalizeSettings: (input) => normalizeFormulaSettings(input),
  normalizeValue: () => readOnlyValue('formula'),

  filter: {
    kind(column): FieldKind {
      switch ((column.settings as Record<string, unknown> | null)?.resultType) {
        case 'number':
          return 'number';
        case 'date':
          return 'date';
        case 'boolean':
          return 'checkbox';
        default:
          return 'text';
      }
    },
    value(cell, _item, _column, kind) {
      if (!cell || cell.type === 'error') return null;
      switch (kind) {
        case 'number':
          return num(cell.value);
        case 'date':
          return typeof cell.value === 'string' ? cell.value.slice(0, 10) : null;
        case 'checkbox':
          return cell.value === true;
        default:
          return str(cell.display);
      }
    },
  },
  sql: 'in-memory',

  display: (cell) => (cell ? String(cell.display ?? '') : ''),
  formula: {
    type(settings) {
      const t = settings.resultType;
      return t === 'number' || t === 'text' || t === 'boolean' || t === 'date' ? t : 'any';
    },
    value: ({ raw }) => formulaCellValue((raw ?? null) as FormulaCell | null),
  },
  transfer: {
    mapped: false,
    remapSettings(raw, columnIdMap) {
      const s = typeof raw === 'object' && raw !== null ? { ...(raw as Record<string, unknown>) } : {};
      if (typeof s.formula === 'string') s.formula = remapFormulaRefs(s.formula, columnIdMap);
      return s;
    },
  },
};
