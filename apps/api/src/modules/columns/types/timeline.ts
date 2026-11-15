import { BadRequestException } from '@nestjs/common';
import { parseIsoDate } from '../../relations/formula/values';
import type { ColumnTypeDefinition } from '../column-type';
import { asRecord, asString, capabilities, isEmpty, ISO_DATE, jsonText, str } from '../helpers';

/** `{from, to}` days; filters and sorts on the start. Formulas read `#start`/`#end`. */
export const timelineType: ColumnTypeDefinition = {
  id: 'timeline',
  storage: 'cell',
  capabilities: capabilities({ schedulable: true }),

  normalizeValue(raw) {
    const value = asRecord(raw, 'timeline');
    if (isEmpty(value.from) && isEmpty(value.to)) return null;
    const from = asString(value.from, 'from', 10);
    const to = asString(value.to, 'to', 10);
    if (!ISO_DATE.test(from) || !ISO_DATE.test(to)) {
      throw new BadRequestException('timeline from/to must be formatted YYYY-MM-DD');
    }
    if (from > to) throw new BadRequestException('timeline from must not be after to');
    return { from, to };
  },

  filter: { kind: () => 'date', value: (cell) => str(cell?.from) },
  sql: { date: (r) => jsonText(r.cell(), 'from') },

  display: (cell) => (cell?.from && cell.to ? `${cell.from} → ${cell.to}` : ''),
  formula: {
    type: (_settings, part) => (part ? 'date' : 'text'),
    value: ({ cell, part }) => {
      if (typeof cell?.from !== 'string' || typeof cell?.to !== 'string') return null;
      if (part === 'start') return parseIsoDate(cell.from);
      if (part === 'end') return parseIsoDate(cell.to);
      return `${cell.from} - ${cell.to}`;
    },
  },
  mirror: {
    kind: 'date',
    span: (cell) => (typeof cell.from === 'string' && typeof cell.to === 'string' ? { from: cell.from, to: cell.to } : null),
  },
  transfer: { mapped: true },
};
