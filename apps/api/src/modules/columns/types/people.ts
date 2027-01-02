import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import {
  asRecord,
  asStringArray,
  capabilities,
  containsProbe,
  hasArray,
  lowerIcu,
  personSortKey,
  strArray,
  UUID,
} from '../helpers';

/**
 * `{userIds: [...], teamIds?: [...]}` — people and/or teams. Team ids join
 * the user ids for filtering, so `is_any_of` matches either and `is_empty`
 * sees both.
 */
export const peopleType: ColumnTypeDefinition = {
  id: 'people',
  storage: 'cell',
  capabilities: capabilities(),

  normalizeValue(raw) {
    // `teamIds` is only stored when non-empty, so person-only cells keep their shape.
    const value = asRecord(raw, 'people');
    for (const key of Object.keys(value)) {
      if (key !== 'userIds' && key !== 'teamIds') throw new BadRequestException(`Unknown people field "${key}"`);
    }
    const userIds = asStringArray(value.userIds ?? [], 'userIds');
    for (const id of userIds) {
      if (!UUID.test(id)) throw new BadRequestException(`"${id}" is not a valid user id`);
    }
    const teamIds = asStringArray(value.teamIds ?? [], 'teamIds');
    for (const id of teamIds) {
      if (!UUID.test(id)) throw new BadRequestException(`"${id}" is not a valid team id`);
    }
    if (userIds.length + teamIds.length > 200) throw new BadRequestException('A people cell may assign at most 200 people and teams');
    // De-duplicate while preserving assignment order.
    const unique = [...new Set(userIds)];
    const uniqueTeams = [...new Set(teamIds)];
    if (!unique.length && !uniqueTeams.length) return null;
    return uniqueTeams.length ? { userIds: unique, teamIds: uniqueTeams } : { userIds: unique };
  },

  filter: {
    kind: () => 'people',
    value: (cell) => [...strArray(cell?.userIds), ...strArray(cell?.teamIds)],
    sortKey: (value, _column, ctx) => personSortKey(value, ctx),
  },
  sql: {
    hasIds: (r) => sql`(${hasArray(r.cell(), 'userIds')} or ${hasArray(r.cell(), 'teamIds')})`,
    // A wanted id may also be a team assigned in a People cell.
    idProbes: (r, id) => [containsProbe(r.cell(), { userIds: [id] }), containsProbe(r.cell(), { teamIds: [id] })],
    sortKey(r) {
      r.requireIcu('Sorting by people');
      const v = r.cell();
      // JS sorts on the first of [...userIds, ...teamIds].
      const first = sql`coalesce(${v} -> 'userIds' ->> 0, ${v} -> 'teamIds' ->> 0)`;
      const names = JSON.stringify(r.ctx.memberNames ?? {});
      const has = sql`(${hasArray(v, 'userIds')} or ${hasArray(v, 'teamIds')})`;
      return { expr: sql`(case when ${has} then ${lowerIcu(sql`coalesce(${names}::jsonb ->> ${first}, ${first})`)} end)`, type: 'text' };
    },
  },

  display: (cell, _column, _item, ctx) => {
    if (!cell) return '';
    const ids = [...strArray(cell.userIds), ...strArray(cell.teamIds)];
    if (ctx.memberNames) return ids.map((id) => ctx.memberNames?.[id] ?? id).join('; ');
    return ids.length ? `${ids.length} assigned` : '';
  },
  formula: {
    type: () => 'text',
    value: ({ cell, memberNames }) =>
      strArray(cell?.userIds)
        .map((id) => memberNames?.[id] ?? '')
        .filter(Boolean)
        .join(', '),
  },
  mirror: { kind: 'people' },
  transfer: { mapped: true },
};
