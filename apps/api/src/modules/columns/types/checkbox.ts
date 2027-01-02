import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import { asRecord, bool, capabilities, isEmpty } from '../helpers';

/** `{checked: true}`; unchecked is stored as no cell. Unchecked is a value, not a gap, when sorting. */
export const checkboxType: ColumnTypeDefinition = {
  id: 'checkbox',
  storage: 'cell',
  capabilities: capabilities(),

  normalizeValue(raw) {
    const value = asRecord(raw, 'checkbox');
    if (isEmpty(value.checked)) return null;
    if (typeof value.checked !== 'boolean') throw new BadRequestException('checked must be a boolean');
    // An unchecked box is the default, so store nothing.
    return value.checked ? { checked: true } : null;
  },

  filter: {
    kind: () => 'checkbox',
    value: (cell) => cell?.checked === true,
    // Checked first on asc, last on desc.
    sortKey: (value) => (value === true ? 0 : 1),
  },
  sql: {
    checked: (r) => sql`${r.cell()} -> 'checked' = 'true'::jsonb`,
    sortKey: (r) => ({
      expr: sql`(case when ${bool(sql`${r.cell()} -> 'checked' = 'true'::jsonb`)} then 0 else 1 end)::float8`,
      type: 'number',
    }),
  },

  display: (cell) => (cell?.checked === true ? 'Yes' : ''),
  formula: { type: () => 'boolean', value: ({ cell }) => cell?.checked === true },
  mirror: { kind: 'number', number: (cell) => (cell?.checked === true ? 1 : 0) },
  transfer: { mapped: true },
};
