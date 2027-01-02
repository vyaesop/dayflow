import { BadRequestException } from '@nestjs/common';

/**
 * Status workflows — pure rules, no I/O, so they are unit-testable and the
 * same evaluation backs enforcement (`WorkflowService.assertTransition`) and
 * the "which moves can I make" endpoint.
 *
 * A workflow belongs to one status column:
 *
 * - `transitions`: rules `{from, to[], conditions?}`. `from` is a label id or
 *   `'*'` (any status, including none); `to` lists label ids or `['*']`.
 * - `initialLabelIds`: where an item may enter the workflow from "no
 *   status" (creation, first set, move from another board). Empty = any.
 *   New items get the first one automatically.
 * - `doneLabelIds`: what counts as done for reports, sprints and releases.
 *   Defaults to the column's labels marked `isDone`.
 * - `allowClear`: whether the status may be cleared once set (default no).
 *
 * A transition is allowed when at least one matching rule's conditions all
 * pass. Writing the label an item already has is never a transition.
 */

export const ANY = '*';

export interface TransitionConditions {
  /** Only people assigned to the item (in `assigneeColumnId`, else any People column). */
  onlyAssignees?: boolean;
  assigneeColumnId?: string | null;
  /** Only board owners (and account admins). */
  onlyBoardOwners?: boolean;
  /** Columns that must be non-empty before the transition, e.g. Story points before In progress. */
  requiredColumnIds?: string[];
  /** Refused while an item that `blocks` this one (an item link) is not done. */
  notBlocked?: boolean;
  /** Approval columns that must be `approved` first ("requires approval"). */
  approvedColumnIds?: string[];
}

export interface TransitionRule {
  from: string;
  to: string[];
  conditions?: TransitionConditions;
}

export interface WorkflowConfig {
  enabled: boolean;
  initialLabelIds: string[];
  doneLabelIds: string[];
  allowClear: boolean;
  transitions: TransitionRule[];
}

export interface LabelRef {
  id: string;
  label: string;
  isDone?: boolean;
}

export type ConditionFailure =
  | { kind: 'only_assignees' }
  | { kind: 'only_board_owners' }
  | { kind: 'required_columns'; columnIds: string[] }
  | { kind: 'blocked'; blockerIds: string[] }
  | { kind: 'approval_required'; columnIds: string[] };

export type TransitionCode = 'workflow_transition_not_allowed' | 'workflow_condition_failed';

export interface TransitionVerdict {
  allowed: boolean;
  code?: TransitionCode;
  failures: ConditionFailure[];
}

/** What the evaluation needs to know about the item and the actor. */
export interface TransitionContext {
  /** Non-empty cells on the item, by column id. */
  filledColumnIds: ReadonlySet<string>;
  /** People cells on the item: column id → assigned user ids. */
  peopleByColumn: ReadonlyMap<string, readonly string[]>;
  actorUserId: string | null;
  actorIsBoardOwner: boolean;
  /**
   * Automations and other system writers: transitions and required columns
   * still apply, actor conditions (assignee/owner) do not — there is no
   * human actor to test.
   */
  skipActorConditions?: boolean;
  /** Items blocking this one (blocks links) whose status is not done. */
  openBlockerIds?: readonly string[];
  /** Approval columns of the item whose request is approved. */
  approvedColumnIds?: ReadonlySet<string>;
}

function asStringList(raw: unknown, field: string): string[] {
  if (raw === undefined || raw === null) return [];
  if (!Array.isArray(raw)) throw new BadRequestException(`${field} must be an array`);
  return [...new Set(raw.map((v, i) => {
    if (typeof v !== 'string' || !v.length || v.length > 80) throw new BadRequestException(`${field}[${i}] must be a label id`);
    return v;
  }))];
}

/**
 * Validates a workflow against the column's labels and the board's columns.
 * Unknown label/column ids are refused (400) so a typo cannot silently lock
 * items in place.
 */
export function normalizeWorkflow(
  raw: unknown,
  labels: readonly LabelRef[],
  boardColumns: ReadonlyMap<string, { type: string }>,
): WorkflowConfig {
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) {
    throw new BadRequestException('workflow must be an object');
  }
  const input = raw as Record<string, unknown>;
  const labelIds = new Set(labels.map((l) => l.id));
  const checkLabel = (id: string, field: string, allowAny: boolean) => {
    if (allowAny && id === ANY) return;
    if (!labelIds.has(id)) throw new BadRequestException(`${field}: unknown status label "${id}"`);
  };

  const initialLabelIds = asStringList(input.initialLabelIds, 'initialLabelIds');
  initialLabelIds.forEach((id) => checkLabel(id, 'initialLabelIds', false));
  const doneLabelIds =
    input.doneLabelIds === undefined || input.doneLabelIds === null
      ? labels.filter((l) => l.isDone).map((l) => l.id)
      : asStringList(input.doneLabelIds, 'doneLabelIds');
  doneLabelIds.forEach((id) => checkLabel(id, 'doneLabelIds', false));

  if (input.transitions !== undefined && !Array.isArray(input.transitions)) {
    throw new BadRequestException('transitions must be an array');
  }
  const rawRules = (input.transitions ?? []) as unknown[];
  if (rawRules.length > 200) throw new BadRequestException('A workflow may have at most 200 transitions');
  const transitions = rawRules.map((entry, index): TransitionRule => {
    if (typeof entry !== 'object' || entry === null) throw new BadRequestException(`transitions[${index}] must be an object`);
    const rule = entry as Record<string, unknown>;
    if (typeof rule.from !== 'string') throw new BadRequestException(`transitions[${index}].from must be a label id or "*"`);
    checkLabel(rule.from, `transitions[${index}].from`, true);
    const to = typeof rule.to === 'string' ? [rule.to] : asStringList(rule.to, `transitions[${index}].to`);
    if (to.length === 0) throw new BadRequestException(`transitions[${index}].to must name at least one label`);
    to.forEach((id) => checkLabel(id, `transitions[${index}].to`, true));
    const out: TransitionRule = { from: rule.from, to: to.includes(ANY) ? [ANY] : to };
    const conditions = normalizeConditions(rule.conditions, `transitions[${index}].conditions`, boardColumns);
    if (conditions) out.conditions = conditions;
    return out;
  });

  return {
    enabled: input.enabled !== false,
    initialLabelIds,
    doneLabelIds,
    allowClear: input.allowClear === true,
    transitions,
  };
}

function normalizeConditions(
  raw: unknown,
  field: string,
  boardColumns: ReadonlyMap<string, { type: string }>,
): TransitionConditions | undefined {
  if (raw === undefined || raw === null) return undefined;
  if (typeof raw !== 'object' || Array.isArray(raw)) throw new BadRequestException(`${field} must be an object`);
  const input = raw as Record<string, unknown>;
  const out: TransitionConditions = {};
  if (input.onlyAssignees === true) {
    out.onlyAssignees = true;
    if (typeof input.assigneeColumnId === 'string') {
      const column = boardColumns.get(input.assigneeColumnId);
      if (!column || column.type !== 'people') throw new BadRequestException(`${field}.assigneeColumnId must be a People column on this board`);
      out.assigneeColumnId = input.assigneeColumnId;
    }
  }
  if (input.onlyBoardOwners === true) out.onlyBoardOwners = true;
  const required = asStringList(input.requiredColumnIds, `${field}.requiredColumnIds`);
  for (const id of required) {
    if (!boardColumns.has(id)) throw new BadRequestException(`${field}.requiredColumnIds: unknown column "${id}"`);
  }
  if (required.length) out.requiredColumnIds = required;
  if (input.notBlocked === true) out.notBlocked = true;
  const approvals = asStringList(input.approvedColumnIds, `${field}.approvedColumnIds`);
  for (const id of approvals) {
    if (boardColumns.get(id)?.type !== 'approval') throw new BadRequestException(`${field}.approvedColumnIds: "${id}" is not an approval column on this board`);
  }
  if (approvals.length) out.approvedColumnIds = approvals;
  return Object.keys(out).length ? out : undefined;
}

/**
 * Drops references to labels that were deleted from the column since the
 * workflow was saved, so editing labels never breaks enforcement.
 */
export function pruneWorkflow(workflow: WorkflowConfig, labels: readonly LabelRef[]): WorkflowConfig {
  const ids = new Set(labels.map((l) => l.id));
  const keep = (id: string) => id === ANY || ids.has(id);
  return {
    ...workflow,
    initialLabelIds: workflow.initialLabelIds.filter(keep),
    doneLabelIds: workflow.doneLabelIds.filter(keep),
    transitions: workflow.transitions
      .filter((r) => keep(r.from))
      .map((r) => ({ ...r, to: r.to.filter(keep) }))
      .filter((r) => r.to.length > 0),
  };
}

function conditionFailures(conditions: TransitionConditions | undefined, ctx: TransitionContext): ConditionFailure[] {
  if (!conditions) return [];
  const failures: ConditionFailure[] = [];
  if (!ctx.skipActorConditions) {
    if (conditions.onlyAssignees) {
      const actor = ctx.actorUserId;
      const columnIds = conditions.assigneeColumnId ? [conditions.assigneeColumnId] : [...ctx.peopleByColumn.keys()];
      const assigned = !!actor && columnIds.some((id) => (ctx.peopleByColumn.get(id) ?? []).includes(actor));
      if (!assigned) failures.push({ kind: 'only_assignees' });
    }
    if (conditions.onlyBoardOwners && !ctx.actorIsBoardOwner) failures.push({ kind: 'only_board_owners' });
  }
  const missing = (conditions.requiredColumnIds ?? []).filter((id) => !ctx.filledColumnIds.has(id));
  if (missing.length) failures.push({ kind: 'required_columns', columnIds: missing });
  if (conditions.notBlocked && ctx.openBlockerIds?.length) failures.push({ kind: 'blocked', blockerIds: [...ctx.openBlockerIds] });
  const unapproved = (conditions.approvedColumnIds ?? []).filter((id) => !ctx.approvedColumnIds?.has(id));
  if (unapproved.length) failures.push({ kind: 'approval_required', columnIds: unapproved });
  return failures;
}

/** Decides one move from `from` to `to` (label ids; null = no status). */
export function evaluateTransition(
  workflow: WorkflowConfig | null | undefined,
  from: string | null,
  to: string | null,
  ctx: TransitionContext,
): TransitionVerdict {
  if (!workflow || !workflow.enabled || from === to) return { allowed: true, failures: [] };
  if (to === null) {
    return workflow.allowClear
      ? { allowed: true, failures: [] }
      : { allowed: false, code: 'workflow_transition_not_allowed', failures: [] };
  }
  // Entering the workflow from no status: the initial labels are always open.
  if (from === null && (workflow.initialLabelIds.length === 0 || workflow.initialLabelIds.includes(to))) {
    return { allowed: true, failures: [] };
  }
  const candidates = workflow.transitions.filter(
    (r) => (r.from === ANY || r.from === from) && (r.to.includes(ANY) || r.to.includes(to)),
  );
  if (candidates.length === 0) return { allowed: false, code: 'workflow_transition_not_allowed', failures: [] };
  let best: ConditionFailure[] | null = null;
  for (const rule of candidates) {
    const failures = conditionFailures(rule.conditions, ctx);
    if (failures.length === 0) return { allowed: true, failures: [] };
    if (!best || failures.length < best.length) best = failures;
  }
  return { allowed: false, code: 'workflow_condition_failed', failures: best ?? [] };
}

export interface AllowedTransitions {
  /** Labels the item may move to right now. */
  allowed: string[];
  /** Labels a rule leads to but whose conditions currently fail — the UI can show them disabled with the reason. */
  blocked: Array<{ labelId: string; failures: ConditionFailure[] }>;
  canClear: boolean;
}

/** Every label the item could move to from `from`, split into allowed and condition-blocked. */
export function allowedTransitions(
  workflow: WorkflowConfig | null | undefined,
  labels: readonly LabelRef[],
  from: string | null,
  ctx: TransitionContext,
): AllowedTransitions {
  const allowed: string[] = [];
  const blocked: AllowedTransitions['blocked'] = [];
  for (const label of labels) {
    if (label.id === from) continue;
    const verdict = evaluateTransition(workflow, from, label.id, ctx);
    if (verdict.allowed) allowed.push(label.id);
    else if (verdict.code === 'workflow_condition_failed') blocked.push({ labelId: label.id, failures: verdict.failures });
  }
  const canClear = from !== null && evaluateTransition(workflow, from, null, ctx).allowed;
  return { allowed, blocked, canClear };
}

/** The done labels of a status column: the workflow's when there is one, else the labels marked done. */
export function doneLabelsOf(workflow: WorkflowConfig | null | undefined, labels: readonly LabelRef[]): string[] {
  if (workflow && workflow.doneLabelIds.length) return workflow.doneLabelIds;
  return labels.filter((l) => l.isDone).map((l) => l.id);
}
