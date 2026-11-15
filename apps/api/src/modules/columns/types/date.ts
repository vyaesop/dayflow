import { BadRequestException } from '@nestjs/common';
import { dateFromParts } from '../../relations/formula/values';
import type { ColumnTypeDefinition } from '../column-type';
import { asRecord, asString, capabilities, HH_MM, isEmpty, ISO_DATE, isRealDate, jsonText, str } from '../helpers';

/** `{date: 'YYYY-MM-DD', time?: 'HH:mm'}`; filters and sorts on the day. */
export const dateType: ColumnTypeDefinition = {
  id: 'date',
  storage: 'cell',
  capabilities: capabilities({ schedulable: true }),

  normalizeValue(raw) {
    const value = asRecord(raw, 'date');
    if (isEmpty(value.date)) return null;
    const date = asString(value.date, 'date', 10);
    if (!ISO_DATE.test(date)) throw new BadRequestException('date must be formatted YYYY-MM-DD');
    if (!isRealDate(date)) throw new BadRequestException(`"${date}" is not a real date`);
    if (isEmpty(value.time)) return { date };
    const time = asString(value.time, 'time', 5);
    if (!HH_MM.test(time)) throw new BadRequestException('time must be formatted HH:mm');
    return { date, time };
  },

  filter: { kind: () => 'date', value: (cell) => str(cell?.date) },
  sql: { date: (r) => jsonText(r.cell(), 'date') },

  display: (cell) => (cell ? [cell.date, cell.time].filter(Boolean).join(' ') : ''),
  formula: {
    type: () => 'date',
    value: ({ cell }) =>
      typeof cell?.date === 'string' ? dateFromParts(cell.date, typeof cell.time === 'string' ? cell.time : null) : null,
  },
  mirror: {
    kind: 'date',
    span: (cell) => (typeof cell.date === 'string' ? { from: cell.date, to: cell.date } : null),
  },
  transfer: { mapped: true },
};
