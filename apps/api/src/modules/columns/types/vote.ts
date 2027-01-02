import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import { capabilities, containsProbe, hasArray, lowerIcu, personSortKey, strArray, uuidList } from '../helpers';

/** `{userIds: [...]}` — who voted. Filters like people, counts as a number in formulas and mirrors. */
export const voteType: ColumnTypeDefinition = {
  id: 'vote',
  storage: 'cell',
  capabilities: capabilities(),

  normalizeValue: (raw) => uuidList(raw, 'vote', 'userIds', 'user'),

  filter: {
    kind: () => 'people',
    value: (cell) => strArray(cell?.userIds),
    sortKey: (value, _column, ctx) => personSortKey(value, ctx),
  },
  sql: {
    hasIds: (r) => hasArray(r.cell(), 'userIds'),
    idProbes: (r, id) => [containsProbe(r.cell(), { userIds: [id] })],
    sortKey(r) {
      r.requireIcu('Sorting by people');
      const v = r.cell();
      const first = sql`(${v} -> 'userIds' ->> 0)`;
      const names = JSON.stringify(r.ctx.memberNames ?? {});
      return {
        expr: sql`(case when ${hasArray(v, 'userIds')} then ${lowerIcu(sql`coalesce(${names}::jsonb ->> ${first}, ${first})`)} end)`,
        type: 'text',
      };
    },
  },

  display: (cell) => (cell ? `${strArray(cell.userIds).length} vote(s)` : ''),
  formula: { type: () => 'number', value: ({ cell }) => strArray(cell?.userIds).length },
  mirror: { kind: 'number', number: (cell) => (cell ? strArray(cell.userIds).length : null) },
  transfer: { mapped: true },
};
