import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import { containsProbe, readOnlyValue, rec } from '../helpers';
import {
  approvalFilterIds,
  approvalSettingsOf,
  approvalSortKey,
  defaultApprovalSettings,
  normalizeApprovalSettings,
  readApprovalCell,
  STEP_ID,
} from '../../approvals/approval-model';

/** Display text of a cell: `Pending · Finance review (2/3)`, `Approved`, … */
function approvalText(cell: Record<string, unknown> | null, settings: unknown): string {
  if (!cell) return '';
  const value = readApprovalCell(cell);
  switch (value.state) {
    case 'pending': {
      const steps = approvalSettingsOf(settings).steps;
      const step = value.step ?? 0;
      const name = steps[step]?.name;
      return `Pending${name ? ` · ${name}` : ''} (${step + 1}/${Math.max(steps.length, step + 1)})`;
    }
    case 'approved':
      return 'Approved';
    case 'rejected':
      return 'Rejected';
    default:
      return '';
  }
}

/**
 * Approval chains (modules/approvals; docs/api/approvals.md). The cell is
 * written only through the approval action endpoints, never as a plain cell
 * write — so the type is read-only for the cell endpoints, automations'
 * set/clear actions and imports.
 *
 * Filters as a choice whose ids are the state (`not_started`, `pending`,
 * `approved`, `rejected`), `step:N` while pending (0-based) and the ids of
 * the approvers still awaited — `me` expands to the viewer and their teams,
 * so "pending on me" is `is_any_of ['me']`. An empty cell is `not_started`.
 */
export const approvalType: ColumnTypeDefinition = {
  id: 'approval',
  storage: 'cell',
  capabilities: { editable: false, filterable: true, sortable: true, groupable: false, schedulable: false },

  defaultSettings: () => ({ ...defaultApprovalSettings() }),
  normalizeSettings: (input) => ({ ...normalizeApprovalSettings(input) }),
  async prepareSettings(settings, env) {
    const s = normalizeApprovalSettings(settings);
    const columns = await env.boardColumns();
    const byId = new Map(columns.map((c) => [c.id, c]));
    const userIds = [...new Set(s.steps.flatMap((step) => step.approvers.userIds))];
    const teamIds = [...new Set(s.steps.flatMap((step) => step.approvers.teamIds))];
    const [members, teams] = await Promise.all([env.activeMemberIds(userIds), env.accountTeamIds(teamIds)]);
    for (const [i, step] of s.steps.entries()) {
      const stranger = step.approvers.userIds.find((id) => !members.has(id));
      if (stranger) throw new BadRequestException(`steps[${i}].approvers.userIds: "${stranger}" is not an active member of this account`);
      const team = step.approvers.teamIds.find((id) => !teams.has(id));
      if (team) throw new BadRequestException(`steps[${i}].approvers.teamIds: unknown team "${team}"`);
      for (const id of step.approvers.peopleColumnIds) {
        const column = byId.get(id);
        if (!column || column.type !== 'people' || column.scope !== env.scope) {
          throw new BadRequestException(`steps[${i}].approvers.peopleColumnIds: "${id}" must be a People column of the same items`);
        }
      }
    }
    for (const id of s.lockColumnIds) {
      const column = byId.get(id);
      if (!column || column.scope !== env.scope || column.id === env.columnId || column.type === 'approval') {
        throw new BadRequestException(`lockColumnIds: "${id}" must be another (non-approval) column of the same items`);
      }
    }
    return { ...s };
  },
  normalizeValue: () => readOnlyValue('approval'),

  filter: {
    kind: () => 'choice',
    value: (cell) => approvalFilterIds(cell),
    resolvesMe: true,
    sortKey: (value) => {
      const ids = Array.isArray(value) ? value : [];
      const step = ids.find((id) => STEP_ID.test(id));
      return approvalSortKey(ids[0] ?? 'not_started', step ? Number(step.slice(5)) : null);
    },
  },
  sql: {
    // Never empty: an absent cell is `not_started`.
    hasIds: () => sql`true`,
    idProbes(r, id) {
      const cell = r.cell();
      const probes = [
        containsProbe(cell, { state: id }),
        containsProbe(cell, { awaitingUserIds: [id] }),
        containsProbe(cell, { awaitingTeamIds: [id] }),
      ];
      if (id === 'not_started') probes.push(sql`(jsonb_typeof(${cell} -> 'state') is distinct from 'string')`);
      const step = STEP_ID.exec(id);
      if (step) probes.push(containsProbe(cell, { state: 'pending', step: Number(step[1]) }));
      return probes;
    },
    sortKey(r) {
      const cell = r.cell();
      const state = sql`(case when jsonb_typeof(${cell} -> 'state') = 'string' then ${cell} ->> 'state' else 'not_started' end)`;
      // `approvalSortKey`: the step only counts when it is an integer 0..9999 (as `step:N` is only emitted then).
      const step = sql`(case when jsonb_typeof(${cell} -> 'step') = 'number' and (${cell} -> 'step')::numeric = trunc((${cell} -> 'step')::numeric) and (${cell} -> 'step')::numeric between 0 and 9999 then (${cell} ->> 'step')::float8 else 0 end)`;
      return {
        expr: sql`(case ${state} when 'not_started' then 0 when 'pending' then 1 + ${step} when 'approved' then 10000 when 'rejected' then 10001 else 10002 end)::float8`,
        type: 'number',
      };
    },
  },

  display: (cell, column) => approvalText(cell, column.settings),
  formula: { type: () => 'text', value: ({ cell }) => (cell ? readApprovalCell(cell).state : 'not_started') },
  mirror: { kind: 'text', text: (cell, settings) => approvalText(rec(cell), settings) || null },
  // Approval state belongs to its board's steps; it never moves or copies.
  transfer: {
    mapped: false,
    /** Duplicated boards: People and locked columns point at the copies. */
    remapSettings(raw, columnIdMap) {
      const s = approvalSettingsOf(raw);
      const map = (id: string) => columnIdMap.get(id) ?? id;
      return {
        ...(rec(raw) ?? {}),
        ...s,
        steps: s.steps.map((step) => ({ ...step, approvers: { ...step.approvers, peopleColumnIds: step.approvers.peopleColumnIds.map(map) } })),
        lockColumnIds: s.lockColumnIds.map(map),
      };
    },
  },
};
