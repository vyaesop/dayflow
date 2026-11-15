import { BadRequestException } from '@nestjs/common';
import type { ColumnTypeDefinition } from '../column-type';
import { asRecord, asString, capabilities, isEmpty, UUID } from '../helpers';

/**
 * Agile columns. Only the shape is checked here; that the sprint/type exists
 * on the board is checked by AgileHooksService in the write's transaction
 * (it needs the database). Neither is filterable or sortable in views (the
 * agile endpoints have their own backlog/sprint queries).
 */

const NOT_IN_VIEWS = capabilities({ filterable: false, sortable: false });

/** `{sprintId}` — the item's sprint. */
export const sprintType: ColumnTypeDefinition = {
  id: 'sprint',
  storage: 'cell',
  capabilities: NOT_IN_VIEWS,
  normalizeValue(raw) {
    const value = asRecord(raw, 'sprint');
    if (isEmpty(value.sprintId)) return null;
    const sprintId = asString(value.sprintId, 'sprintId', 36);
    if (!UUID.test(sprintId)) throw new BadRequestException(`"${sprintId}" is not a valid sprint id`);
    return { sprintId };
  },
  filter: null,
  sql: {},
  display: () => '',
  transfer: { mapped: true },
};

/** `{typeId}` — the item's type (story, bug, …) from the board's agile settings. */
export const itemTypeType: ColumnTypeDefinition = {
  id: 'item_type',
  storage: 'cell',
  capabilities: NOT_IN_VIEWS,
  normalizeValue(raw) {
    const value = asRecord(raw, 'item_type');
    if (isEmpty(value.typeId)) return null;
    return { typeId: asString(value.typeId, 'typeId', 80) };
  },
  filter: null,
  sql: {},
  display: () => '',
  transfer: { mapped: true },
};
