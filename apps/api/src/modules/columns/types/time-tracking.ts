import { BadRequestException } from '@nestjs/common';
import type { ColumnTypeDefinition } from '../column-type';
import { capabilities, formatDuration, num } from '../helpers';

/**
 * Time entries per item (`time_entries`); `{totalSeconds, running…}` at read
 * time. Written through the timer and time-entry endpoints, never as a cell;
 * entries follow an item moved to a board with a matching column.
 */
export const timeTrackingType: ColumnTypeDefinition = {
  id: 'time_tracking',
  storage: 'computed',
  capabilities: capabilities({ editable: false }),

  defaultSettings: () => ({}),
  normalizeSettings: () => ({}),
  normalizeValue() {
    throw new BadRequestException('Time tracking is written through the timer and time-entry endpoints');
  },

  filter: { kind: () => 'number', value: (cell) => num(cell?.totalSeconds) },
  sql: 'in-memory',

  display: (cell) => (typeof cell?.totalSeconds === 'number' ? formatDuration(cell.totalSeconds) : ''),
  formula: {
    type: () => 'number',
    // Hours, like monday.
    value: ({ cell }) => (typeof cell?.totalSeconds === 'number' ? Math.round((cell.totalSeconds / 3600) * 1e6) / 1e6 : null),
  },
  transfer: { mapped: true },
};
