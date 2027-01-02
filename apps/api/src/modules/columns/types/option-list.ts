import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import {
  asRecord,
  asStringArray,
  capabilities,
  containsProbe,
  hasArray,
  labelOf,
  normalizeOptions,
  optionsOf,
  positionSortKey,
  settingIds,
  settingsList,
  strArray,
} from '../helpers';

/** Shared shape of dropdown and tags: `{optionIds: [...]}` against `settings.options`. */
export function optionList(id: 'dropdown' | 'tags', groupable: boolean): ColumnTypeDefinition {
  return {
    id,
    storage: 'cell',
    capabilities: capabilities({ groupable }),

    defaultSettings: () => ({ options: [] }),
    normalizeSettings: (input) => ({ options: normalizeOptions(input.options) }),
    normalizeValue(raw, settings) {
      const value = asRecord(raw, id);
      const optionIds = asStringArray(value.optionIds ?? [], 'optionIds');
      const options = settings.options ?? [];
      for (const optionId of optionIds) {
        if (!options.some((o) => o.id === optionId)) {
          throw new BadRequestException(`Unknown option "${optionId}" for this column`);
        }
      }
      const unique = [...new Set(optionIds)];
      return unique.length ? { optionIds: unique } : null;
    },

    filter: {
      kind: () => 'choice',
      value: (cell) => strArray(cell?.optionIds),
      sortKey: (value, column) => positionSortKey(value, optionsOf(column)),
    },
    sql: {
      hasIds: (r) => hasArray(r.cell(), 'optionIds'),
      idProbes: (r, optionId) => [containsProbe(r.cell(), { optionIds: [optionId] })],
      sortKey(r) {
        const ids = settingIds(r.column, 'options');
        const v = r.cell();
        return {
          expr: sql`(case when ${hasArray(v, 'optionIds')} then coalesce(array_position(${sql.param(ids)}::text[], ${v} -> 'optionIds' ->> 0) - 1, ${ids.length})::float8 end)`,
          type: 'number',
        };
      },
    },

    display: (cell, column) => {
      if (!cell) return '';
      const options = optionsOf(column);
      return strArray(cell.optionIds)
        .map((optionId) => options.find((o) => o.id === optionId)?.label ?? optionId)
        .join('; ');
    },
    formula: {
      type: () => 'text',
      value: ({ cell, settings }) =>
        strArray(cell?.optionIds)
          .map((optionId) => labelOf(settings, 'options', optionId))
          .filter((l): l is string => !!l)
          .join(', '),
    },
    mirror: {
      kind: 'text',
      text(cell, settings) {
        const options = settingsList(settings, 'options');
        const labels = strArray(cell.optionIds)
          .map((optionId) => options.find((o) => o.id === optionId)?.label)
          .filter((l): l is string => !!l);
        return labels.length ? labels.join(', ') : null;
      },
    },

    transfer: {
      mapped: true,
      /** Options are matched by text; unmatched ones are dropped. */
      remapValue(value, sourceSettings, targetSettings) {
        const sourceOptions = settingsList(sourceSettings, 'options');
        const targetOptions = settingsList(targetSettings, 'options');
        const ids = Array.isArray(value.optionIds) ? (value.optionIds as string[]) : [];
        const mapped = ids
          .map((optionId) => sourceOptions.find((o) => o.id === optionId))
          .filter((o): o is { id: string; label: string } => !!o)
          .map((o) => targetOptions.find((t) => t.label.trim().toLowerCase() === o.label.trim().toLowerCase()))
          .filter((o): o is { id: string; label: string } => !!o)
          .map((o) => o.id);
        const unique = [...new Set(mapped)];
        return unique.length ? { optionIds: unique } : null;
      },
    },
  };
}
