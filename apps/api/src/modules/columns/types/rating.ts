import { BadRequestException } from '@nestjs/common';
import type { ColumnSettings, ColumnTypeDefinition } from '../column-type';
import { asRecord, capabilities, isEmpty, jsonNumber, num, ratingMax } from '../helpers';

/** Max stars of a rating column for move-to-board (accepts non-integers, floored). */
function ratingMaxOf(settings: unknown): number {
  const max = (settings as Record<string, unknown> | null | undefined)?.max;
  return typeof max === 'number' && max >= 1 && max <= 10 ? Math.floor(max) : 5;
}

/** `{rating}`, a whole number 1..`settings.max` (default 5). */
export const ratingType: ColumnTypeDefinition = {
  id: 'rating',
  storage: 'cell',
  capabilities: capabilities(),

  normalizeSettings(input) {
    const out: ColumnSettings = {};
    if (!isEmpty(input.max)) out.max = ratingMax({ max: input.max as number });
    return out;
  },
  normalizeValue(raw, settings) {
    const value = asRecord(raw, 'rating');
    if (isEmpty(value.rating)) return null;
    const rating = value.rating;
    const max = ratingMax(settings);
    if (typeof rating !== 'number' || !Number.isInteger(rating) || rating < 1 || rating > max) {
      throw new BadRequestException(`rating must be a whole number between 1 and ${max}`);
    }
    return { rating };
  },

  filter: { kind: () => 'number', value: (cell) => num(cell?.rating) },
  sql: { number: (r) => jsonNumber(r.cell(), 'rating') },

  display: (cell, column) => {
    if (!cell) return '';
    const max = num((column.settings as { max?: unknown } | null)?.max) ?? 5;
    return typeof cell.rating === 'number' ? `${cell.rating}/${max}` : '';
  },
  exportNumber: (cell) => (typeof cell?.rating === 'number' ? cell.rating : null),
  formula: { type: () => 'number', value: ({ cell }) => (typeof cell?.rating === 'number' ? cell.rating : null) },
  mirror: { kind: 'number', number: (cell) => (typeof cell?.rating === 'number' ? cell.rating : null) },
  transfer: {
    mapped: true,
    /** Clamped to the target's star count. */
    remapValue(value, _sourceSettings, targetSettings) {
      const max = ratingMaxOf(targetSettings);
      const rating = typeof value.rating === 'number' ? Math.min(value.rating, max) : null;
      return rating && rating >= 1 ? { rating } : null;
    },
  },
};
