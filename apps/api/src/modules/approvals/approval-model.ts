import { BadRequestException } from '@nestjs/common';

/**
 * Approval columns — the pure part: settings, the cell shape and the state
 * machine. No I/O, so every rule is unit-tested (approval-model.spec.ts) and
 * the service only loads facts, calls `applyApprovalAction` and persists.
 * See docs/api/approvals.md.
 */

// ---------------------------------------------------------------- settings

export const APPROVAL_RULES = ['any', 'all'] as const;
export type ApprovalRule = (typeof APPROVAL_RULES)[number];
export const BOARD_ROLES = ['owner', 'member'] as const;
export type ApproverBoardRole = (typeof BOARD_ROLES)[number];

/** Who approves a step: any mix of people, teams, People columns of the item and board roles. */
export interface ApproverSpec {
  userIds: string[];
  teamIds: string[];
  peopleColumnIds: string[];
  boardRoles: ApproverBoardRole[];
}

export interface ApprovalStep {
  id: string;
  name: string;
  approvers: ApproverSpec;
  /** `any`: one approval completes the step. `all`: every approver (a team counts once) must approve. */
  rule: ApprovalRule;
  /** Reminders go out when the step is still pending this many days after it started. */
  dueInDays?: number;
}

export interface ApprovalSettings {
  steps: ApprovalStep[];
  /** `restart`: a rejection closes the round and a new round starts at step 1. `stop`: the item stays rejected until resubmitted. */
  onReject: 'restart' | 'stop';
  /** Columns that refuse edits while an approval is pending. */
  lockColumnIds: string[];
  requireRejectComment: boolean;
  /** Whether the submitter may decide on their own request (default no: separation of duties). */
  allowSelfApproval: boolean;
}

export const MAX_STEPS = 20;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function obj(raw: unknown, field: string): Record<string, unknown> {
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) throw new BadRequestException(`${field} must be an object`);
  return raw as Record<string, unknown>;
}

function idList(raw: unknown, field: string, max: number, uuid: boolean): string[] {
  if (raw === undefined || raw === null) return [];
  if (!Array.isArray(raw)) throw new BadRequestException(`${field} must be an array`);
  if (raw.length > max) throw new BadRequestException(`${field} may list at most ${max} entries`);
  const out = raw.map((v, i) => {
    if (typeof v !== 'string' || !v || v.length > 100 || (uuid && !UUID.test(v))) {
      throw new BadRequestException(`${field}[${i}] must be ${uuid ? 'a uuid' : 'an id'}`);
    }
    return v;
  });
  return [...new Set(out)];
}

export function defaultApprovalSettings(): ApprovalSettings {
  return { steps: [], onReject: 'stop', lockColumnIds: [], requireRejectComment: false, allowSelfApproval: false };
}

/** Validates the shape of approval settings (references are checked against the database separately). */
export function normalizeApprovalSettings(input: Record<string, unknown>): ApprovalSettings {
  const out = defaultApprovalSettings();
  if (input.steps !== undefined && input.steps !== null) {
    if (!Array.isArray(input.steps)) throw new BadRequestException('steps must be an array');
    if (input.steps.length > MAX_STEPS) throw new BadRequestException(`An approval may have at most ${MAX_STEPS} steps`);
    const ids = new Set<string>();
    out.steps = input.steps.map((raw, index) => {
      const field = `steps[${index}]`;
      const step = obj(raw, field);
      let id = typeof step.id === 'string' ? step.id.trim() : '';
      if (!id) id = `step-${index + 1}`;
      if (id.length > 40 || ids.has(id)) throw new BadRequestException(`${field}.id must be unique (at most 40 characters)`);
      ids.add(id);
      const name = typeof step.name === 'string' ? step.name.trim() : '';
      if (!name || name.length > 80) throw new BadRequestException(`${field}.name is required (at most 80 characters)`);
      const a = step.approvers === undefined ? {} : obj(step.approvers, `${field}.approvers`);
      const roles = idList(a.boardRoles, `${field}.approvers.boardRoles`, 2, false);
      for (const role of roles) {
        if (!BOARD_ROLES.includes(role as ApproverBoardRole)) throw new BadRequestException(`${field}.approvers.boardRoles: unknown role "${role}"`);
      }
      const approvers: ApproverSpec = {
        userIds: idList(a.userIds, `${field}.approvers.userIds`, 50, true),
        teamIds: idList(a.teamIds, `${field}.approvers.teamIds`, 20, true),
        peopleColumnIds: idList(a.peopleColumnIds, `${field}.approvers.peopleColumnIds`, 5, false),
        boardRoles: roles as ApproverBoardRole[],
      };
      if (!approvers.userIds.length && !approvers.teamIds.length && !approvers.peopleColumnIds.length && !approvers.boardRoles.length) {
        throw new BadRequestException(`${field}.approvers must name at least one user, team, People column or board role`);
      }
      const rule = step.rule ?? 'any';
      if (!APPROVAL_RULES.includes(rule as ApprovalRule)) throw new BadRequestException(`${field}.rule must be any or all`);
      const result: ApprovalStep = { id, name, approvers, rule: rule as ApprovalRule };
      if (step.dueInDays !== undefined && step.dueInDays !== null) {
        const d = step.dueInDays;
        if (typeof d !== 'number' || !Number.isInteger(d) || d < 1 || d > 365) throw new BadRequestException(`${field}.dueInDays must be 1..365`);
        result.dueInDays = d;
      }
      return result;
    });
  }
  if (input.onReject !== undefined && input.onReject !== null) {
    if (input.onReject !== 'restart' && input.onReject !== 'stop') throw new BadRequestException('onReject must be restart or stop');
    out.onReject = input.onReject;
  }
  out.lockColumnIds = idList(input.lockColumnIds, 'lockColumnIds', 50, false);
  out.requireRejectComment = input.requireRejectComment === true;
  out.allowSelfApproval = input.allowSelfApproval === true;
  return out;
}

/** Settings as stored, read leniently (never throws). */
export function approvalSettingsOf(raw: unknown): ApprovalSettings {
  const r = typeof raw === 'object' && raw !== null ? (raw as Record<string, unknown>) : {};
  try {
    return normalizeApprovalSettings(r);
  } catch {
    return { ...defaultApprovalSettings(), lockColumnIds: Array.isArray(r.lockColumnIds) ? (r.lockColumnIds as string[]) : [] };
  }
}

// -------------------------------------------------------------------- cell

export const APPROVAL_STATES = ['not_started', 'pending', 'approved', 'rejected'] as const;
export type ApprovalState = (typeof APPROVAL_STATES)[number];
export type Decision = 'approved' | 'rejected';
export type RoundOutcome = 'approved' | 'rejected' | 'withdrawn';

export interface ApprovalDecision {
  step: number;
  userId: string;
  decision: Decision;
  at: string;
  comment?: string;
  /** The approver slots (user and/or team ids) this decision satisfied. */
  slots: string[];
}

export interface ApprovalRound {
  round: number;
  submittedBy: string | null;
  submittedAt: string;
  outcome: RoundOutcome | null;
  closedAt: string | null;
  decisions: ApprovalDecision[];
  /** Board-owner reassignments in this round. */
  reassignments?: Array<{ step: number; by: string | null; at: string; userIds: string[]; teamIds: string[] }>;
}

/**
 * The stored value. `state`, `step`, `awaitingUserIds` and `awaitingTeamIds`
 * are top-level so filters run on the jsonb GIN index. `step` is the 0-based
 * index of the current step while pending (the rejecting step once rejected).
 */
export interface ApprovalCell {
  state: ApprovalState;
  step: number | null;
  round: number;
  stepStartedAt: string | null;
  dueAt: string | null;
  /** Approver slots of the current step that have not approved yet (pending only). */
  awaitingUserIds: string[];
  awaitingTeamIds: string[];
  /** Every round, oldest first; the last one is the current or latest. */
  rounds: ApprovalRound[];
  /** Overdue reminders sent for the current step. */
  remindersSent?: number;
}

/** Rounds kept on a cell (older ones are dropped). */
export const MAX_ROUNDS = 50;

function strings(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

/** A stored cell read leniently; an empty cell is "not started". */
export function readApprovalCell(raw: unknown): ApprovalCell {
  const r = typeof raw === 'object' && raw !== null && !Array.isArray(raw) ? (raw as Record<string, unknown>) : {};
  const state = APPROVAL_STATES.includes(r.state as ApprovalState) ? (r.state as ApprovalState) : 'not_started';
  return {
    state,
    step: typeof r.step === 'number' && Number.isInteger(r.step) ? r.step : null,
    round: typeof r.round === 'number' && Number.isInteger(r.round) ? r.round : 0,
    stepStartedAt: typeof r.stepStartedAt === 'string' ? r.stepStartedAt : null,
    dueAt: typeof r.dueAt === 'string' ? r.dueAt : null,
    awaitingUserIds: strings(r.awaitingUserIds),
    awaitingTeamIds: strings(r.awaitingTeamIds),
    rounds: Array.isArray(r.rounds) ? (r.rounds as ApprovalRound[]) : [],
    ...(typeof r.remindersSent === 'number' ? { remindersSent: r.remindersSent } : {}),
  };
}

export function currentRound(cell: ApprovalCell): ApprovalRound | null {
  return cell.rounds.length ? cell.rounds[cell.rounds.length - 1] : null;
}

export function submitterOf(cell: ApprovalCell): string | null {
  return currentRound(cell)?.submittedBy ?? null;
}

// ----------------------------------------------------------- filter values

/** The comparable ids of a cell: its state, `step:N` while pending, and the awaited approvers. */
export function approvalFilterIds(raw: unknown): string[] {
  const r = typeof raw === 'object' && raw !== null && !Array.isArray(raw) ? (raw as Record<string, unknown>) : null;
  const state = typeof r?.state === 'string' ? r.state : 'not_started';
  const out = [state];
  if (state === 'pending' && isStepIndex(r?.step)) out.push(`step:${r!.step as number}`);
  out.push(...strings(r?.awaitingUserIds), ...strings(r?.awaitingTeamIds));
  return out;
}

/** A step index the filters understand: an integer 0..9999. */
export function isStepIndex(v: unknown): v is number {
  return typeof v === 'number' && Number.isInteger(v) && v >= 0 && v <= 9999;
}

/** `step:N` filter ids, strictly (no leading zeros, so SQL and memory agree). */
export const STEP_ID = /^step:(0|[1-9]\d{0,3})$/;

/** Sort order: not started, pending by step, approved, rejected; other states last. */
export function approvalSortKey(state: string, step: number | null): number {
  switch (state) {
    case 'not_started':
      return 0;
    case 'pending':
      return 1 + (step ?? 0);
    case 'approved':
      return 10_000;
    case 'rejected':
      return 10_001;
    default:
      return 10_002;
  }
}

// ----------------------------------------------------------- state machine

/** One step's approvers resolved at action time. */
export interface ResolvedStep {
  userIds: string[];
  teamIds: string[];
}

export type ApprovalActionKind = 'submit' | 'resubmit' | 'approve' | 'reject' | 'withdraw' | 'reassign';

export interface ApprovalActionInput {
  kind: ApprovalActionKind;
  actorUserId: string | null;
  /** Teams the actor belongs to (team slots they can satisfy). */
  actorTeamIds: string[];
  /** Board owners and account admins (withdraw/reassign anyone's request). */
  actorIsManager: boolean;
  now: Date;
  comment?: string;
  /** reassign: the new approvers of the current step. */
  reassignTo?: ResolvedStep;
}

export type ApprovalErrorCode =
  | 'approval_not_configured'
  | 'approval_invalid_state'
  | 'approval_not_an_approver'
  | 'approval_self_approval'
  | 'approval_comment_required'
  | 'approval_no_approvers'
  | 'approval_forbidden';

/** A refused action; the service maps it to 403/409/422 with `code`. */
export class ApprovalActionError extends Error {
  constructor(
    readonly code: ApprovalErrorCode,
    message: string,
    readonly details: Record<string, unknown> = {},
  ) {
    super(message);
  }
}

export interface ApprovalTransition {
  previous: ApprovalCell;
  cell: ApprovalCell;
  /** The step that started with this action (0-based). */
  stepReached: number | null;
  /** The outcome of a round this action closed. */
  outcome: RoundOutcome | null;
  /** The decision recorded, if any. */
  decision: ApprovalDecision | null;
}

const DAY_MS = 86_400_000;

/**
 * The approver slots of a step for a request: its resolved users and teams,
 * minus the submitter unless self-approval is allowed (they may still be
 * covered by a team slot another member satisfies).
 */
export function stepSlots(settings: ApprovalSettings, resolved: ResolvedStep[], step: number, submitter: string | null): ResolvedStep {
  const approvers = resolved[step] ?? { userIds: [], teamIds: [] };
  const userIds = [...new Set(approvers.userIds)].filter((id) => settings.allowSelfApproval || id !== submitter);
  return { userIds, teamIds: [...new Set(approvers.teamIds)] };
}

function enterStep(cell: ApprovalCell, settings: ApprovalSettings, resolved: ResolvedStep[], step: number, now: Date): void {
  const approvers = stepSlots(settings, resolved, step, submitterOf(cell));
  const due = settings.steps[step]?.dueInDays;
  cell.state = 'pending';
  cell.step = step;
  cell.stepStartedAt = now.toISOString();
  cell.dueAt = due ? new Date(now.getTime() + due * DAY_MS).toISOString() : null;
  cell.awaitingUserIds = [...approvers.userIds];
  cell.awaitingTeamIds = [...approvers.teamIds];
  delete cell.remindersSent;
}

function clearPending(cell: ApprovalCell): void {
  cell.awaitingUserIds = [];
  cell.awaitingTeamIds = [];
  cell.dueAt = null;
  delete cell.remindersSent;
}

function startRound(cell: ApprovalCell, settings: ApprovalSettings, resolved: ResolvedStep[], submittedBy: string | null, now: Date): void {
  const round = (cell.rounds.length ? cell.rounds[cell.rounds.length - 1].round : cell.round) + 1;
  cell.round = round;
  cell.rounds = [...cell.rounds, { round, submittedBy, submittedAt: now.toISOString(), outcome: null, closedAt: null, decisions: [] }].slice(-MAX_ROUNDS);
  enterStep(cell, settings, resolved, 0, now);
}

function closeRound(cell: ApprovalCell, outcome: RoundOutcome, now: Date): void {
  const round = currentRound(cell);
  if (round) {
    round.outcome = outcome;
    round.closedAt = now.toISOString();
  }
}

/** The awaited slots the actor can satisfy: their own user slot and any awaited team they belong to. */
export function actorSlots(cell: ApprovalCell, actorUserId: string | null, actorTeamIds: string[]): string[] {
  if (!actorUserId || cell.state !== 'pending') return [];
  const slots: string[] = [];
  if (cell.awaitingUserIds.includes(actorUserId)) slots.push(actorUserId);
  for (const t of cell.awaitingTeamIds) if (actorTeamIds.includes(t)) slots.push(t);
  return slots;
}

/**
 * Applies one action. `resolved` holds every step's approvers as they stand
 * now (People columns, board roles and teams resolved by the service).
 * Throws `ApprovalActionError` when the action is not allowed.
 */
export function applyApprovalAction(
  stored: unknown,
  settings: ApprovalSettings,
  resolved: ResolvedStep[],
  input: ApprovalActionInput,
): ApprovalTransition {
  const previous = readApprovalCell(stored);
  const cell: ApprovalCell = JSON.parse(JSON.stringify(previous)) as ApprovalCell;
  const now = input.now;
  const result: ApprovalTransition = { previous, cell, stepReached: null, outcome: null, decision: null };
  const invalid = (what: string): never => {
    throw new ApprovalActionError('approval_invalid_state', `Cannot ${what} an approval that is ${cell.state.replace('_', ' ')}`, { state: cell.state });
  };
  const requireSteps = () => {
    if (!settings.steps.length) throw new ApprovalActionError('approval_not_configured', 'This approval column has no steps yet');
    const empty = settings.steps.findIndex((_, i) => {
      const slots = stepSlots(settings, resolved, i, input.actorUserId);
      return !slots.userIds.length && !slots.teamIds.length;
    });
    if (empty !== -1) {
      throw new ApprovalActionError('approval_no_approvers', `Step "${settings.steps[empty].name}" has no approvers for this item`, { step: empty });
    }
  };

  switch (input.kind) {
    case 'submit':
    case 'resubmit': {
      if (input.kind === 'submit' && cell.state !== 'not_started') invalid('submit');
      if (input.kind === 'resubmit' && cell.state !== 'rejected') invalid('resubmit');
      requireSteps();
      startRound(cell, settings, resolved, input.actorUserId, now);
      result.stepReached = 0;
      return result;
    }

    case 'withdraw': {
      if (cell.state !== 'pending') invalid('withdraw');
      if (!input.actorIsManager && input.actorUserId !== submitterOf(cell)) {
        throw new ApprovalActionError('approval_forbidden', 'Only the submitter or a board owner can withdraw this request');
      }
      closeRound(cell, 'withdrawn', now);
      cell.state = 'not_started';
      cell.step = null;
      cell.stepStartedAt = null;
      clearPending(cell);
      result.outcome = 'withdrawn';
      return result;
    }

    case 'reassign': {
      if (cell.state !== 'pending') invalid('reassign');
      if (!input.actorIsManager) throw new ApprovalActionError('approval_forbidden', 'Only board owners can reassign approvers');
      const to = input.reassignTo;
      if (!to || (!to.userIds.length && !to.teamIds.length)) {
        throw new ApprovalActionError('approval_no_approvers', 'Reassign to at least one person or team');
      }
      cell.awaitingUserIds = [...new Set(to.userIds)];
      cell.awaitingTeamIds = [...new Set(to.teamIds)];
      const round = currentRound(cell);
      if (round) {
        round.reassignments = [
          ...(round.reassignments ?? []),
          { step: cell.step ?? 0, by: input.actorUserId, at: now.toISOString(), userIds: cell.awaitingUserIds, teamIds: cell.awaitingTeamIds },
        ];
      }
      return result;
    }

    case 'approve':
    case 'reject': {
      if (cell.state !== 'pending' || cell.step === null) invalid(input.kind);
      const slots = actorSlots(cell, input.actorUserId, input.actorTeamIds);
      if (!slots.length) throw new ApprovalActionError('approval_not_an_approver', 'You are not an approver of the current step');
      if (!settings.allowSelfApproval && input.actorUserId === submitterOf(cell)) {
        throw new ApprovalActionError('approval_self_approval', 'You cannot decide on a request you submitted');
      }
      const comment = input.comment?.trim() || undefined;
      if (input.kind === 'reject' && settings.requireRejectComment && !comment) {
        throw new ApprovalActionError('approval_comment_required', 'A comment is required to reject');
      }
      const step = cell.step!;
      const decision: ApprovalDecision = {
        step,
        userId: input.actorUserId!,
        decision: input.kind === 'approve' ? 'approved' : 'rejected',
        at: now.toISOString(),
        ...(comment ? { comment: comment.slice(0, 2000) } : {}),
        slots,
      };
      currentRound(cell)?.decisions.push(decision);
      result.decision = decision;

      if (input.kind === 'reject') {
        closeRound(cell, 'rejected', now);
        result.outcome = 'rejected';
        if (settings.onReject === 'restart' && settings.steps.length) {
          // A new round for the same submitter, from step 1.
          startRound(cell, settings, resolved, submitterOf(cell), now);
          result.stepReached = 0;
        } else {
          cell.state = 'rejected';
          clearPending(cell);
        }
        return result;
      }

      const rule = settings.steps[step]?.rule ?? 'any';
      if (rule === 'all') {
        cell.awaitingUserIds = cell.awaitingUserIds.filter((id) => !slots.includes(id));
        cell.awaitingTeamIds = cell.awaitingTeamIds.filter((id) => !slots.includes(id));
        if (cell.awaitingUserIds.length || cell.awaitingTeamIds.length) return result;
      }
      if (step + 1 < settings.steps.length) {
        enterStep(cell, settings, resolved, step + 1, now);
        result.stepReached = step + 1;
      } else {
        closeRound(cell, 'approved', now);
        cell.state = 'approved';
        clearPending(cell);
        result.outcome = 'approved';
      }
      return result;
    }
  }
}
