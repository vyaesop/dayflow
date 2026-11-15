import { BadRequestException } from '@nestjs/common';
import type { ColumnSettings, ColumnTypeDefinition } from '../column-type';
import { asRecord, asString, capabilities, isEmpty, jsonNumber, num } from '../helpers';

/** `{number}`, finite. Settings: display `unit`, `unitPosition`, `decimals`. */
export const numberType: ColumnTypeDefinition = {
  id: 'number',
  storage: 'cell',
  capabilities: capabilities(),

  normalizeSettings(input) {
    const out: ColumnSettings = {};
    if (!isEmpty(input.unit)) out.unit = asString(input.unit, 'unit', 12);
    if (input.unitPosition === 'prefix' || input.unitPosition === 'suffix') out.unitPosition = input.unitPosition;
    if (!isEmpty(input.decimals)) {
      const decimals = input.decimals;
      if (typeof decimals !== 'number' || !Number.isInteger(decimals) || decimals < 0 || decimals > 6) {
        throw new BadRequestException('decimals must be a whole number between 0 and 6');
      }
      out.decimals = decimals;
    }
    return out;
  },
  normalizeValue(raw) {
    const value = asRecord(raw, 'number');
    if (isEmpty(value.number)) return null;
    const n = value.number;
    if (typeof n !== 'number' || !Number.isFinite(n)) {
      throw new BadRequestException('number must be a finite number');
    }
    return { number: n };
  },

  filter: { kind: () => 'number', value: (cell) => num(cell?.number) },
  sql: { number: (r) => jsonNumber(r.cell(), 'number') },

  display: (cell) => (!cell || cell.number === undefined || cell.number === null ? '' : String(cell.number)),
  exportNumber: (cell) => (typeof cell?.number === 'number' ? cell.number : null),
  formula: { type: () => 'number', value: ({ cell }) => (typeof cell?.number === 'number' ? cell.number : null) },
  mirror: { kind: 'number', number: (cell) => (typeof cell?.number === 'number' ? cell.number : null) },
  transfer: { mapped: true },
};
