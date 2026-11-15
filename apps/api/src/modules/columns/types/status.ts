import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import {
  asRecord,
  asString,
  capabilities,
  containsProbe,
  isEmpty,
  labelOf,
  labelsOf,
  normalizeLabels,
  positionSortKey,
  settingIds,
  settingsList,
} from '../helpers';

export const statusType: ColumnTypeDefinition = {
  id: 'status',
  storage: 'cell',
  capabilities: capabilities({ groupable: true }),

  defaultSettings: () => ({
    labels: [
      { id: 'working', label: 'Working on it', color: 'amber', isDone: false },
      { id: 'done', label: 'Done', color: 'green', isDone: true },
      { id: 'stuck', label: 'Stuck', color: 'red', isDone: false },
    ],
  }),
  normalizeSettings: (input) => ({ labels: normalizeLabels(input.labels) }),
  normalizeValue(raw, settings) {
    const value = asRecord(raw, 'status');
    if (isEmpty(value.labelId)) return null;
    const labelId = asString(value.labelId, 'labelId', 80);
    const labels = settings.labels ?? [];
    if (!labels.some((l) => l.id === labelId)) {
      throw new BadRequestException(`Unknown status label "${labelId}" for this column`);
    }
    return { labelId };
  },

  filter: {
    kind: () => 'choice',
    value: (cell) => (typeof cell?.labelId === 'string' ? [cell.labelId] : []),
    // Unknown labels sort after every known label but before empty cells.
    sortKey: (value, column) => positionSortKey(value, labelsOf(column)),
  },
  sql: {
    hasIds: (r) => sql`(jsonb_typeof(${r.cell()} -> 'labelId') = 'string')`,
    idProbes: (r, id) => [containsProbe(r.cell(), { labelId: id })],
    sortKey(r) {
      const ids = settingIds(r.column, 'labels');
      const v = r.cell();
      return {
        expr: sql`(case when jsonb_typeof(${v} -> 'labelId') = 'string' then coalesce(array_position(${sql.param(ids)}::text[], ${v} ->> 'labelId') - 1, ${ids.length})::float8 end)`,
        type: 'number',
      };
    },
  },

  display: (cell, column) => {
    if (!cell) return '';
    const labels = (column.settings as { labels?: Array<{ id: string; label: string }> } | null)?.labels ?? [];
    return labels.find((l) => l.id === cell.labelId)?.label ?? '';
  },
  formula: { type: () => 'text', value: ({ cell, settings }) => labelOf(settings, 'labels', cell?.labelId) },
  mirror: { kind: 'status' },

  transfer: {
    mapped: true,
    /** Labels are matched by text; an unmatched label clears the cell. */
    remapValue(value, sourceSettings, targetSettings) {
      const sourceLabel = settingsList(sourceSettings, 'labels').find((l) => l.id === value.labelId);
      if (!sourceLabel) return null;
      const target = settingsList(targetSettings, 'labels').find(
        (l) => l.label.trim().toLowerCase() === sourceLabel.label.trim().toLowerCase(),
      );
      return target ? { labelId: target.id } : null;
    },
  },
};
