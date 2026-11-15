import { BadRequestException } from '@nestjs/common';
import { describe, expect, it } from 'vitest';
import { normalizeColumnValue } from '../boards/column-values';
import { columnTypes } from '../columns/registry';
import {
  ApprovalActionError,
  applyApprovalAction,
  approvalFilterIds,
  normalizeApprovalSettings,
  readApprovalCell,
  type ApprovalActionInput,
  type ApprovalSettings,
  type ResolvedStep,
} from './approval-model';
import { evaluateTransition, normalizeWorkflow, type TransitionContext } from '../agile/workflow';
import { matchesTrigger } from '../automations/automation-logic';

const SUBMITTER = '11111111-1111-4111-8111-111111111111';
const ANN = '22222222-2222-4222-8222-222222222222';
const BOB = '33333333-3333-4333-8333-333333333333';
const CAT = '44444444-4444-4444-8444-444444444444';
const FINANCE = '55555555-5555-4555-8555-555555555555';
const OWNER = '66666666-6666-4666-8666-666666666666';

function settings(over: Partial<ApprovalSettings> = {}): ApprovalSettings {
  return {
    ...normalizeApprovalSettings({
      steps: [
        { name: 'Manager', approvers: { userIds: [ANN] }, rule: 'any', dueInDays: 2 },
        { name: 'Finance', approvers: { userIds: [BOB], teamIds: [FINANCE] }, rule: 'all' },
      ],
    }),
    ...over,
  };
}
const RESOLVED: ResolvedStep[] = [
  { userIds: [ANN], teamIds: [] },
  { userIds: [BOB], teamIds: [FINANCE] },
];

const NOW = new Date('2026-11-15T10:00:00Z');
function act(stored: unknown, kind: ApprovalActionInput['kind'], actor: string, extra: Partial<ApprovalActionInput> = {}, s = settings()) {
  return applyApprovalAction(stored, s, RESOLVED, { kind, actorUserId: actor, actorTeamIds: [], actorIsManager: false, now: NOW, ...extra });
}
function code(fn: () => unknown): string | undefined {
  try {
    fn();
  } catch (err) {
    return err instanceof ApprovalActionError ? err.code : 'other';
  }
  return undefined;
}

describe('approval settings', () => {
  it('normalises steps, ids and defaults', () => {
    const s = settings();
    expect(s.steps.map((st) => st.id)).toEqual(['step-1', 'step-2']);
    expect(s.onReject).toBe('stop');
    expect(s.allowSelfApproval).toBe(false);
    expect(s.steps[0].dueInDays).toBe(2);
  });

  it('rejects malformed steps', () => {
    expect(() => normalizeApprovalSettings({ steps: [{ name: '', approvers: { userIds: [ANN] } }] })).toThrow(BadRequestException);
    expect(() => normalizeApprovalSettings({ steps: [{ name: 'A', approvers: {} }] })).toThrow(/at least one/);
    expect(() => normalizeApprovalSettings({ steps: [{ name: 'A', approvers: { userIds: ['nope'] } }] })).toThrow(/uuid/);
    expect(() => normalizeApprovalSettings({ steps: [{ name: 'A', approvers: { boardRoles: ['admin'] } }] })).toThrow(/role/);
    expect(() => normalizeApprovalSettings({ steps: [{ name: 'A', approvers: { userIds: [ANN] }, rule: 'most' }] })).toThrow(/rule/);
    expect(() => normalizeApprovalSettings({ onReject: 'later' })).toThrow(/onReject/);
  });

  it('is never written as a plain cell', () => {
    expect(() => normalizeColumnValue('approval', {}, { state: 'approved' })).toThrow(/read-only/);
    expect(columnTypes.isReadOnly('approval')).toBe(true);
  });
});

describe('approval state machine', () => {
  it('runs a two-step chain with an "all approvers" step that counts a team once', () => {
    const submitted = act(null, 'submit', SUBMITTER);
    expect(submitted.cell).toMatchObject({ state: 'pending', step: 0, round: 1, awaitingUserIds: [ANN] });
    expect(submitted.stepReached).toBe(0);
    expect(submitted.cell.dueAt).toBe('2026-11-17T10:00:00.000Z');

    const s1 = act(submitted.cell, 'approve', ANN);
    expect(s1.stepReached).toBe(1);
    expect(s1.cell).toMatchObject({ state: 'pending', step: 1, awaitingUserIds: [BOB], awaitingTeamIds: [FINANCE], dueAt: null });

    // A Finance member covers the team slot; Bob is still awaited.
    const team = act(s1.cell, 'approve', CAT, { actorTeamIds: [FINANCE] });
    expect(team.cell).toMatchObject({ state: 'pending', step: 1, awaitingUserIds: [BOB], awaitingTeamIds: [] });
    expect(team.decision?.slots).toEqual([FINANCE]);
    expect(code(() => act(team.cell, 'approve', CAT, { actorTeamIds: [FINANCE] }))).toBe('approval_not_an_approver');

    const done = act(team.cell, 'approve', BOB);
    expect(done.outcome).toBe('approved');
    expect(done.cell).toMatchObject({ state: 'approved', awaitingUserIds: [], awaitingTeamIds: [] });
    expect(done.cell.rounds[0]).toMatchObject({ round: 1, outcome: 'approved', submittedBy: SUBMITTER });
    expect(done.cell.rounds[0].decisions.map((d) => d.userId)).toEqual([ANN, CAT, BOB]);
  });

  it('one person in both a user and a team slot satisfies both', () => {
    const s1 = act(act(null, 'submit', SUBMITTER).cell, 'approve', ANN).cell;
    const both = act(s1, 'approve', BOB, { actorTeamIds: [FINANCE] });
    expect(both.outcome).toBe('approved');
    expect(both.decision?.slots).toEqual([BOB, FINANCE]);
  });

  it('enforces who may act', () => {
    const pending = act(null, 'submit', SUBMITTER).cell;
    expect(code(() => act(pending, 'approve', BOB))).toBe('approval_not_an_approver');
    expect(code(() => act(pending, 'withdraw', ANN))).toBe('approval_forbidden');
    expect(code(() => act(pending, 'reassign', SUBMITTER, { reassignTo: { userIds: [BOB], teamIds: [] } }))).toBe('approval_forbidden');
    expect(code(() => act(pending, 'submit', SUBMITTER))).toBe('approval_invalid_state');
    expect(code(() => act(null, 'approve', ANN))).toBe('approval_invalid_state');
    expect(code(() => act(null, 'resubmit', SUBMITTER))).toBe('approval_invalid_state');
    expect(code(() => applyApprovalAction(null, normalizeApprovalSettings({}), [], { kind: 'submit', actorUserId: SUBMITTER, actorTeamIds: [], actorIsManager: false, now: NOW }))).toBe(
      'approval_not_configured',
    );
  });

  it('keeps the submitter out of their own approval unless self-approval is allowed', () => {
    // Ann submits: step 1 (only Ann) would have no approvers left.
    expect(code(() => act(null, 'submit', ANN))).toBe('approval_no_approvers');
    const self = settings({ allowSelfApproval: true });
    const pending = act(null, 'submit', ANN, {}, self).cell;
    expect(act(pending, 'approve', ANN, {}, self).stepReached).toBe(1);
  });

  it('rejection with stop, required comment, then resubmission as a new round', () => {
    const strict = settings({ requireRejectComment: true });
    const pending = act(null, 'submit', SUBMITTER, {}, strict).cell;
    expect(code(() => act(pending, 'reject', ANN, {}, strict))).toBe('approval_comment_required');
    const rejected = act(pending, 'reject', ANN, { comment: '  Over budget ' }, strict);
    expect(rejected.outcome).toBe('rejected');
    expect(rejected.cell).toMatchObject({ state: 'rejected', step: 0, awaitingUserIds: [] });
    expect(rejected.decision).toMatchObject({ decision: 'rejected', comment: 'Over budget' });

    const again = act(rejected.cell, 'resubmit', SUBMITTER, {}, strict);
    expect(again.cell).toMatchObject({ state: 'pending', step: 0, round: 2 });
    expect(again.cell.rounds.map((r) => [r.round, r.outcome])).toEqual([
      [1, 'rejected'],
      [2, null],
    ]);
  });

  it('rejection with restart starts a new round at step 1 for the same submitter', () => {
    const restart = settings({ onReject: 'restart' });
    const s1 = act(act(null, 'submit', SUBMITTER, {}, restart).cell, 'approve', ANN, {}, restart).cell;
    const rejected = act(s1, 'reject', BOB, {}, restart);
    expect(rejected.outcome).toBe('rejected');
    expect(rejected.stepReached).toBe(0);
    expect(rejected.cell).toMatchObject({ state: 'pending', step: 0, round: 2, awaitingUserIds: [ANN] });
    expect(rejected.cell.rounds[1].submittedBy).toBe(SUBMITTER);
  });

  it('withdraw and reassign', () => {
    const pending = act(null, 'submit', SUBMITTER).cell;
    const withdrawn = act(pending, 'withdraw', SUBMITTER);
    expect(withdrawn.cell).toMatchObject({ state: 'not_started', step: null, round: 1 });
    expect(withdrawn.cell.rounds[0].outcome).toBe('withdrawn');
    expect(act(withdrawn.cell, 'submit', SUBMITTER).cell.round).toBe(2);

    const moved = act(pending, 'reassign', OWNER, { actorIsManager: true, reassignTo: { userIds: [CAT], teamIds: [] } });
    expect(moved.cell.awaitingUserIds).toEqual([CAT]);
    expect(moved.cell.rounds[0].reassignments?.[0]).toMatchObject({ step: 0, by: OWNER, userIds: [CAT] });
    expect(act(moved.cell, 'approve', CAT).stepReached).toBe(1);
    expect(code(() => act(moved.cell, 'approve', ANN))).toBe('approval_not_an_approver');
  });

  it('never mutates the stored value', () => {
    const pending = act(null, 'submit', SUBMITTER).cell;
    const copy = JSON.stringify(pending);
    act(pending, 'approve', ANN);
    expect(JSON.stringify(pending)).toBe(copy);
  });
});

describe('approval filter values', () => {
  it('state, step while pending, and awaited approvers; empty = not started', () => {
    expect(approvalFilterIds(null)).toEqual(['not_started']);
    expect(approvalFilterIds({ state: 'pending', step: 1, awaitingUserIds: [ANN], awaitingTeamIds: [FINANCE] })).toEqual(['pending', 'step:1', ANN, FINANCE]);
    expect(approvalFilterIds({ state: 'approved', step: 1 })).toEqual(['approved']);
    expect(readApprovalCell(null).state).toBe('not_started');
  });

  it('sorts not started, pending by step, approved, rejected', () => {
    const key = (cell: unknown) => columnTypes.get('approval').filter!.sortKey!(approvalFilterIds(cell), { id: 'c', type: 'approval', title: '', settings: {}, position: 0 }, { userId: null, now: NOW });
    expect([key(null), key({ state: 'pending', step: 0 }), key({ state: 'pending', step: 2 }), key({ state: 'approved' }), key({ state: 'rejected' })]).toEqual([0, 1, 3, 10000, 10001]);
  });
});

describe('approval in automations and workflows', () => {
  const event = (payload: Record<string, unknown>) => ({ type: 'approval.changed' as const, itemId: 'i', payload: { columnId: 'appr', ...payload } as never });

  it('triggers on approved / rejected / step reached', () => {
    expect(matchesTrigger({ type: 'approval_approved', config: { columnId: 'appr' } }, event({ outcome: 'approved' }))).toBe(true);
    expect(matchesTrigger({ type: 'approval_approved', config: { columnId: 'other' } }, event({ outcome: 'approved' }))).toBe(false);
    expect(matchesTrigger({ type: 'approval_rejected', config: { columnId: 'appr' } }, event({ outcome: 'rejected', stepReached: 0 }))).toBe(true);
    expect(matchesTrigger({ type: 'approval_rejected', config: { columnId: 'appr' } }, event({ outcome: 'withdrawn' }))).toBe(false);
    expect(matchesTrigger({ type: 'approval_step_reached', config: { columnId: 'appr', step: 1 } }, event({ stepReached: 1 }))).toBe(true);
    expect(matchesTrigger({ type: 'approval_step_reached', config: { columnId: 'appr', step: 1 } }, event({ stepReached: 0 }))).toBe(false);
    expect(matchesTrigger({ type: 'approval_step_reached', config: { columnId: 'appr' } }, event({ stepReached: null }))).toBe(false);
  });

  it('"requires approval approved" blocks a status transition until approved', () => {
    const labels = [
      { id: 'draft', label: 'Draft' },
      { id: 'funded', label: 'Funded' },
    ];
    const workflow = normalizeWorkflow(
      { transitions: [{ from: 'draft', to: ['funded'], conditions: { approvedColumnIds: ['appr'] } }] },
      labels,
      new Map([['appr', { type: 'approval' }]]),
    );
    expect(() =>
      normalizeWorkflow({ transitions: [{ from: 'draft', to: ['funded'], conditions: { approvedColumnIds: ['x'] } }] }, labels, new Map([['x', { type: 'text' }]])),
    ).toThrow(/approval column/);
    const ctx = (approved: string[]): TransitionContext => ({
      filledColumnIds: new Set(),
      peopleByColumn: new Map(),
      actorUserId: ANN,
      actorIsBoardOwner: false,
      approvedColumnIds: new Set(approved),
    });
    expect(evaluateTransition(workflow, 'draft', 'funded', ctx([]))).toMatchObject({
      allowed: false,
      code: 'workflow_condition_failed',
      failures: [{ kind: 'approval_required', columnIds: ['appr'] }],
    });
    expect(evaluateTransition(workflow, 'draft', 'funded', ctx(['appr'])).allowed).toBe(true);
  });
});
