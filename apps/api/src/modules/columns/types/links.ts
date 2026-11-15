import { BadRequestException } from '@nestjs/common';
import { MAX_LINKS_PER_CELL } from '../../relations/settings';
import type { CellValue, ColumnTypeDefinition } from '../column-type';
import { asRecord, asStringArray, capabilities, num, str, UUID } from '../helpers';

/**
 * Shared shape of the link-backed types (connect boards, dependency). Writes
 * are `{itemIds}` and land in `item_links`, not `column_values`; reads carry
 * `{items: [{id, name, …}], restrictedCount}` computed by modules/relations.
 * They filter by the linked items' names (`relation` kind): restricted links
 * count towards "not empty" but never match a name.
 */

function normalizeItemIds(type: string, raw: unknown): CellValue | null {
  const value = asRecord(raw, type);
  const itemIds = asStringArray(value.itemIds ?? [], 'itemIds');
  for (const id of itemIds) {
    if (!UUID.test(id)) throw new BadRequestException(`"${id}" is not a valid item id`);
  }
  const unique = [...new Set(itemIds.map((id) => id.toLowerCase()))];
  if (unique.length > MAX_LINKS_PER_CELL) {
    throw new BadRequestException(`A cell may link at most ${MAX_LINKS_PER_CELL} items`);
  }
  return unique.length ? { itemIds: unique } : null;
}

function names(cell: CellValue | null): Array<{ name?: unknown }> {
  return Array.isArray(cell?.items) ? (cell.items as Array<{ name?: unknown }>) : [];
}

export function linkBacked(
  id: 'connect_boards' | 'dependency',
  rest: Pick<ColumnTypeDefinition, 'defaultSettings' | 'normalizeSettings' | 'transfer'>,
): ColumnTypeDefinition {
  return {
    id,
    storage: 'links',
    capabilities: capabilities(),
    ...rest,
    normalizeValue: (raw) => normalizeItemIds(id, raw),
    filter: {
      kind: () => 'relation',
      value: (cell) => {
        const restricted = num(cell?.restrictedCount) ?? 0;
        return [...names(cell).map((i) => str(i.name) ?? ''), ...Array<string>(restricted).fill('')];
      },
    },
    sql: 'in-memory',
    display: (cell) => {
      if (!cell) return '';
      const out = names(cell).map((i) => String(i.name ?? ''));
      const restricted = num(cell.restrictedCount) ?? 0;
      if (restricted) out.push(`${restricted} restricted`);
      return out.join('; ');
    },
    formula: {
      type: () => 'text',
      value: ({ cell }) => (names(cell) as Array<{ name: string }>).map((i) => i.name).join(', '),
    },
  };
}
