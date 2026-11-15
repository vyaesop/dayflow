import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  HttpException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
  UnprocessableEntityException,
} from '@nestjs/common';
import { and, eq, inArray, or, sql, type SQL } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import { runAsAccount } from '../../db/tenant-scope';
import {
  accountMembers,
  activityLog,
  boardMembers,
  boards,
  boardTeamMembers,
  columns,
  columnValues,
  items,
  teamMembers,
  teams,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService, type ColumnRow, type ItemRow } from '../access/board-context.service';
import { bumpVersion } from '../boards/concurrency';
import { EventsService } from '../events/events.service';
import { JobsService } from '../events/jobs.service';
import { NotifierService, type NotificationInput } from '../notifications/notifier.service';
import { AuditService, type AuditAction } from '../security/audit.service';
import {
  actorSlots,
  ApprovalActionError,
  applyApprovalAction,
  approvalSettingsOf,
  readApprovalCell,
  submitterOf,
  type ApprovalActionKind,
  type ApprovalCell,
  type ApprovalSettings,
  type ApprovalTransition,
  type ResolvedStep,
} from './approval-model';

export const REMINDER_QUEUE = 'approvals.reminder';
/** Overdue reminders per step: at the due time, then daily. */
export const MAX_REMINDERS = 5;
const DAY_MS = 86_400_000;

const AUDIT: Record<ApprovalActionKind, AuditAction> = {
  submit: 'approval.submitted',
  resubmit: 'approval.resubmitted',
  approve: 'approval.approved',
  reject: 'approval.rejected',
  withdraw: 'approval.withdrawn',
  reassign: 'approval.reassigned',
};

export interface ApprovalActionBody {
  comment?: string;
  userIds?: string[];
  teamIds?: string[];
}

export interface ApprovalViewer {
  canSubmit: boolean;
  canResubmit: boolean;
  canApprove: boolean;
  canWithdraw: boolean;
  canReassign: boolean;
}

export interface AwaitingApproval {
  itemId: string;
  itemName: string;
  isSubitem: boolean;
  boardId: string;
  boardName: string;
  columnId: string;
  columnTitle: string;
  step: number;
  stepName: string;
  stepCount: number;
  round: number;
  submittedBy: string | null;
  submittedAt: string | null;
  dueAt: string | null;
  overdue: boolean;
}

interface ReminderPayload {
  accountId: string;
  itemId: string;
  columnId: string;
  round: number;
  step: number;
  n: number;
}

/**
 * Approval column actions (docs/api/approvals.md): submit, approve, reject,
 * resubmit, withdraw and reassign. Each runs in one transaction that locks
 * the item row (version bump), applies the pure state machine
 * (approval-model.ts), stores the cell, writes the item activity entry and
 * the audit entry, records `cell.changed` + `item.updated` +
 * `approval.changed`, notifies the people concerned and schedules overdue
 * reminders — so none of it exists for an action that rolled back.
 */
@Injectable()
export class ApprovalsService implements OnModuleInit {
  private readonly logger = new Logger(ApprovalsService.name);

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly boardAccess: BoardAccessService,
    private readonly events: EventsService,
    private readonly jobs: JobsService,
    private readonly notifier: NotifierService,
    private readonly audit: AuditService,
  ) {}

  onModuleInit(): void {
    this.jobs.register<ReminderPayload>(REMINDER_QUEUE, (p) => runAsAccount(p.accountId, () => this.remind(p)), {
      maxAttempts: 5,
      backoffMs: 60_000,
    });
  }

  // ------------------------------------------------------------------ reads

  /** The cell plus what the caller may do with it (drives the client's action buttons). */
  async get(auth: AuthContext, itemId: string, columnId: string) {
    const { item, column } = await this.load(auth, itemId, columnId);
    const value = await this.cellOf(this.db, item.id, column.id);
    return { itemId, columnId, value, viewer: await this.viewerOf(auth, item, column, value) };
  }

  private async viewerOf(auth: AuthContext, item: ItemRow, column: ColumnRow, raw: unknown): Promise<ApprovalViewer> {
    const cell = readApprovalCell(raw);
    const settings = approvalSettingsOf(column.settings);
    const [teamIds, manager, canEdit] = await Promise.all([
      this.boardAccess.teamIdsOf(auth),
      this.ctx.isBoardManager(auth, item.boardId),
      this.ctx.writableCell(auth, item.id, column.id).then(
        () => true,
        () => false,
      ),
    ]);
    const submitter = submitterOf(cell);
    const isApprover = actorSlots(cell, auth.userId, teamIds).length > 0 && (settings.allowSelfApproval || submitter !== auth.userId);
    return {
      canSubmit: canEdit && cell.state === 'not_started' && settings.steps.length > 0,
      canResubmit: canEdit && cell.state === 'rejected' && settings.steps.length > 0,
      canApprove: isApprover,
      canWithdraw: cell.state === 'pending' && (manager || submitter === auth.userId),
      canReassign: cell.state === 'pending' && manager,
    };
  }

  /** Pending approvals awaiting the caller (directly or through a team), oldest due first — My Work. */
  async awaitingMe(auth: AuthContext): Promise<AwaitingApproval[]> {
    const teamIds = await this.boardAccess.teamIdsOf(auth);
    const probes: SQL[] = [sql`${columnValues.value} @> ${JSON.stringify({ awaitingUserIds: [auth.userId] })}::jsonb`];
    for (const t of teamIds) probes.push(sql`${columnValues.value} @> ${JSON.stringify({ awaitingTeamIds: [t] })}::jsonb`);
    const [rows, hidden] = await Promise.all([
      this.db
        .select({
          itemId: items.id,
          itemName: items.name,
          parentItemId: items.parentItemId,
          boardId: boards.id,
          boardName: boards.name,
          columnId: columns.id,
          columnTitle: columns.title,
          settings: columns.settings,
          value: columnValues.value,
        })
        .from(columnValues)
        .innerJoin(columns, eq(columns.id, columnValues.columnId))
        .innerJoin(items, eq(items.id, columnValues.itemId))
        .innerJoin(boards, eq(boards.id, items.boardId))
        .where(
          and(
            eq(boards.accountId, auth.accountId),
            eq(columns.type, 'approval'),
            sql`${columnValues.value} @> '{"state":"pending"}'::jsonb`,
            or(...probes),
            boardIsLive(),
            itemIsLive(),
            this.boardAccess.visibleTo(auth),
          ),
        )
        .limit(500),
      this.boardAccess.hiddenColumnIdsInAccount(auth),
    ]);
    const now = Date.now();
    const out: AwaitingApproval[] = [];
    for (const row of rows) {
      if (hidden.includes(row.columnId)) continue;
      const cell = readApprovalCell(row.value);
      const settings = approvalSettingsOf(row.settings);
      // Your own request is not awaiting you unless self-approval is allowed.
      if (!settings.allowSelfApproval && submitterOf(cell) === auth.userId) continue;
      const step = cell.step ?? 0;
      const round = cell.rounds[cell.rounds.length - 1];
      out.push({
        itemId: row.itemId,
        itemName: row.itemName,
        isSubitem: !!row.parentItemId,
        boardId: row.boardId,
        boardName: row.boardName,
        columnId: row.columnId,
        columnTitle: row.columnTitle,
        step,
        stepName: settings.steps[step]?.name ?? '',
        stepCount: settings.steps.length,
        round: cell.round,
        submittedBy: round?.submittedBy ?? null,
        submittedAt: round?.submittedAt ?? null,
        dueAt: cell.dueAt,
        overdue: !!cell.dueAt && Date.parse(cell.dueAt) < now,
      });
    }
    return out.sort((a, b) => (a.dueAt ?? '9999').localeCompare(b.dueAt ?? '9999') || (a.submittedAt ?? '').localeCompare(b.submittedAt ?? ''));
  }

  // ---------------------------------------------------------------- actions

  /**
   * Runs one action as `auth`. Who may act: submit/resubmit — anyone who may
   * edit the item and the column; approve/reject — an awaited approver of the
   * current step (a person, or a member of an awaited team), never the
   * submitter unless self-approval is allowed; withdraw — the submitter or a
   * board owner; reassign — board owners.
   */
  async act(auth: AuthContext, itemId: string, columnId: string, kind: ApprovalActionKind, body: ApprovalActionBody = {}) {
    const { item, column } = await this.load(auth, itemId, columnId);
    if (kind === 'submit' || kind === 'resubmit') await this.ctx.writableCell(auth, item.id, column.id);
    const [teamIds, manager] = await Promise.all([this.boardAccess.teamIdsOf(auth), this.ctx.isBoardManager(auth, item.boardId)]);
    if (kind === 'reassign' && !manager) throw this.refusal(new ApprovalActionError('approval_forbidden', 'Only board owners can reassign approvers'));
    const reassignTo = kind === 'reassign' ? await this.validateReassign(auth, body) : undefined;
    const settings = approvalSettingsOf(column.settings);

    const result = await this.events.transaction(async (tx) => {
      // Lock the item row first (as every cell write does), then read the cell.
      const now = new Date();
      const [stamped] = await tx
        .update(items)
        .set({ updatedAt: now, updatedByUserId: auth.userId, version: bumpVersion() })
        .where(eq(items.id, item.id))
        .returning({ version: items.version });
      if (!stamped) throw new NotFoundException('Item not found');
      const stored = await this.cellOf(tx, item.id, column.id);
      const resolved = await this.resolveSteps(tx, auth.accountId, item, settings);
      let transition: ApprovalTransition;
      try {
        transition = applyApprovalAction(stored, settings, resolved, {
          kind,
          actorUserId: auth.userId,
          actorTeamIds: teamIds,
          actorIsManager: manager,
          now,
          comment: body.comment,
          reassignTo,
        });
      } catch (err) {
        if (err instanceof ApprovalActionError) throw this.refusal(err);
        throw err;
      }
      await this.persist(tx, auth, item, column, settings, kind, transition, stamped.version, now, body.comment);
      return { value: transition.cell, version: stamped.version };
    });
    return { itemId, columnId, value: result.value, version: result.version, viewer: await this.viewerOf(auth, item, column, result.value) };
  }

  /**
   * Automations' "submit for approval": submits (or resubmits a rejected
   * request) as the rule's creator; an approval already pending or approved
   * is left alone.
   */
  async submitFromAutomation(auth: AuthContext, itemId: string, columnId: string): Promise<{ submitted: boolean; state: string }> {
    const { item, column } = await this.load(auth, itemId, columnId);
    const state = readApprovalCell(await this.cellOf(this.db, item.id, column.id)).state;
    if (state !== 'not_started' && state !== 'rejected') return { submitted: false, state };
    const res = await this.act(auth, itemId, columnId, state === 'rejected' ? 'resubmit' : 'submit');
    return { submitted: true, state: res.value.state };
  }

  // ----------------------------------------------------------- persistence

  private async persist(
    tx: Executor,
    auth: AuthContext,
    item: ItemRow,
    column: ColumnRow,
    settings: ApprovalSettings,
    kind: ApprovalActionKind,
    t: ApprovalTransition,
    version: number,
    now: Date,
    comment?: string,
  ): Promise<void> {
    const value = t.cell as unknown as Record<string, unknown>;
    await tx
      .insert(columnValues)
      .values({ itemId: item.id, columnId: column.id, value, updatedByUserId: auth.userId })
      .onConflictDoUpdate({
        target: [columnValues.itemId, columnValues.columnId],
        set: { value, updatedByUserId: auth.userId, updatedAt: now },
      });
    const step = t.cell.step;
    const stepName = step !== null ? (settings.steps[step]?.name ?? '') : '';
    const trimmed = comment?.trim() ? comment.trim().slice(0, 2000) : undefined;
    await tx.insert(activityLog).values({
      boardId: item.boardId,
      itemId: item.id,
      actorUserId: auth.userId,
      event: 'approval_action',
      payload: {
        columnId: column.id,
        columnTitle: column.title,
        action: kind,
        state: t.cell.state,
        step,
        stepName,
        round: t.cell.round,
        outcome: t.outcome,
        ...(trimmed && (kind === 'approve' || kind === 'reject') ? { comment: trimmed } : {}),
      },
    });
    await this.audit.record(
      auth,
      {
        action: AUDIT[kind],
        targetType: 'item',
        targetId: item.id,
        metadata: {
          boardId: item.boardId,
          columnId: column.id,
          step: t.previous.step,
          round: t.cell.round,
          state: t.cell.state,
          ...(trimmed ? { comment: trimmed } : {}),
          ...(kind === 'reassign' ? { userIds: t.cell.awaitingUserIds, teamIds: t.cell.awaitingTeamIds } : {}),
        },
      },
      tx,
    );

    await this.events.recordAll(tx, auth, [
      {
        type: 'cell.changed',
        boardId: item.boardId,
        itemId: item.id,
        payload: {
          itemId: item.id,
          columnId: column.id,
          columnType: column.type,
          value,
          previous: t.previous.round || t.previous.state !== 'not_started' ? (t.previous as unknown as Record<string, unknown>) : null,
          version,
        },
      },
      {
        type: 'item.updated',
        boardId: item.boardId,
        itemId: item.id,
        payload: { itemId: item.id, patch: { updatedAt: now.toISOString(), updatedByUserId: auth.userId, version } },
      },
      {
        type: 'approval.changed',
        boardId: item.boardId,
        itemId: item.id,
        payload: {
          itemId: item.id,
          columnId: column.id,
          action: kind,
          state: t.cell.state,
          step: t.cell.step,
          round: t.cell.round,
          previousState: t.previous.state,
          previousStep: t.previous.step,
          stepReached: t.stepReached,
          outcome: t.outcome,
          ...(t.decision
            ? { decision: { userId: t.decision.userId, decision: t.decision.decision, ...(t.decision.comment ? { comment: t.decision.comment } : {}) } }
            : {}),
        },
      },
    ]);

    // Notifications: the approvers of a step that just started (or was
    // reassigned), and the submitter when a round ends.
    const [board] = await tx.select({ name: boards.name }).from(boards).where(eq(boards.id, item.boardId)).limit(1);
    const base = { boardId: item.boardId, boardName: board?.name ?? '', itemId: item.id, itemName: item.name, columnId: column.id, columnTitle: column.title };
    const inputs: NotificationInput[] = [];
    if (t.stepReached !== null || kind === 'reassign') {
      const recipients = await this.peopleOf(tx, auth.accountId, t.cell.awaitingUserIds, t.cell.awaitingTeamIds);
      for (const userId of recipients) {
        if (userId === auth.userId) continue;
        inputs.push({ accountId: auth.accountId, userId, type: 'approval', actorUserId: auth.userId, payload: { ...base, kind: 'requested', stepName } });
      }
    }
    if (t.outcome === 'approved' || t.outcome === 'rejected') {
      const submitter = t.previous.rounds[t.previous.rounds.length - 1]?.submittedBy;
      if (submitter && submitter !== auth.userId && (await this.peopleOf(tx, auth.accountId, [submitter], [])).length) {
        const decidedStep = t.decision ? (settings.steps[t.decision.step]?.name ?? '') : '';
        inputs.push({
          accountId: auth.accountId,
          userId: submitter,
          type: 'approval',
          actorUserId: auth.userId,
          payload: { ...base, kind: t.outcome, stepName: decidedStep, ...(t.decision?.comment ? { comment: t.decision.comment } : {}) },
        });
      }
    }
    if (inputs.length) await this.notifier.dispatch(inputs, { tx });

    if (t.stepReached !== null && t.cell.dueAt) await this.scheduleReminder(tx, auth.accountId, item.id, column.id, t.cell, 1, new Date(t.cell.dueAt));
  }

  // -------------------------------------------------------------- reminders

  private async scheduleReminder(exec: Executor, accountId: string, itemId: string, columnId: string, cell: ApprovalCell, n: number, runAt: Date) {
    const payload: ReminderPayload = { accountId, itemId, columnId, round: cell.round, step: cell.step ?? 0, n };
    await this.jobs.enqueue(exec, REMINDER_QUEUE, payload as unknown as Record<string, unknown>, {
      runAt,
      dedupeKey: `approval:reminder:${itemId}:${columnId}:${payload.round}:${payload.step}:${n}`,
    });
  }

  /**
   * Job: the step is overdue. Idempotent — the reminder count is stamped on
   * the cell in the same transaction as the notifications, and a request
   * that moved on (decided, withdrawn, next step, new round) is left alone.
   */
  async remind(p: ReminderPayload): Promise<void> {
    await this.events.transaction(async (tx) => {
      const [row] = await tx
        .select({ value: columnValues.value, title: columns.title, settings: columns.settings, itemName: items.name, boardId: items.boardId, boardName: boards.name })
        .from(columnValues)
        .innerJoin(columns, eq(columns.id, columnValues.columnId))
        .innerJoin(items, eq(items.id, columnValues.itemId))
        .innerJoin(boards, eq(boards.id, items.boardId))
        .where(and(eq(columnValues.itemId, p.itemId), eq(columnValues.columnId, p.columnId), itemIsLive(), boardIsLive()))
        .for('update', { of: columnValues })
        .limit(1);
      if (!row) return;
      const cell = readApprovalCell(row.value);
      if (cell.state !== 'pending' || cell.round !== p.round || cell.step !== p.step) return;
      if ((cell.remindersSent ?? 0) >= p.n) return;
      const settings = approvalSettingsOf(row.settings);
      const recipients = await this.peopleOf(tx, p.accountId, cell.awaitingUserIds, cell.awaitingTeamIds);
      if (recipients.length) {
        await this.notifier.dispatch(
          recipients.map((userId) => ({
            accountId: p.accountId,
            userId,
            type: 'approval' as const,
            actorUserId: null,
            payload: {
              boardId: row.boardId,
              boardName: row.boardName,
              itemId: p.itemId,
              itemName: row.itemName,
              columnId: p.columnId,
              columnTitle: row.title,
              kind: 'reminder',
              stepName: settings.steps[p.step]?.name ?? '',
              dueAt: cell.dueAt,
            },
          })),
          { tx },
        );
      }
      // Stamped without a version bump or events: the request did not change.
      await tx
        .update(columnValues)
        .set({ value: sql`jsonb_set(${columnValues.value}, '{remindersSent}', ${String(p.n)}::jsonb)` })
        .where(and(eq(columnValues.itemId, p.itemId), eq(columnValues.columnId, p.columnId)));
      if (p.n < MAX_REMINDERS) {
        await this.scheduleReminder(tx, p.accountId, p.itemId, p.columnId, cell, p.n + 1, new Date(Date.now() + DAY_MS));
      }
    });
    this.logger.debug(`Approval reminder ${p.n} for item ${p.itemId}`);
  }

  // ---------------------------------------------------------------- helpers

  private async load(auth: AuthContext, itemId: string, columnId: string): Promise<{ item: ItemRow; column: ColumnRow }> {
    const item = await this.ctx.visibleItem(auth, itemId);
    const [column] = await this.db
      .select()
      .from(columns)
      .where(and(eq(columns.id, columnId), eq(columns.boardId, item.boardId), eq(columns.type, 'approval')))
      .limit(1);
    if (!column) throw new NotFoundException('Approval column not found on this item');
    if (column.scope !== (item.parentItemId ? 'subitems' : 'items')) throw new BadRequestException(`That column belongs to the board's ${column.scope}`);
    // A column hidden from the caller does not exist for them.
    if ((await this.boardAccess.hiddenColumnIds(auth, item.boardId)).has(column.id)) throw new NotFoundException('Approval column not found on this item');
    return { item, column };
  }

  private async cellOf(exec: Executor, itemId: string, columnId: string): Promise<Record<string, unknown> | null> {
    const [row] = await exec
      .select({ value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.itemId, itemId), eq(columnValues.columnId, columnId)))
      .limit(1);
    return (row?.value ?? null) as Record<string, unknown> | null;
  }

  /** Every step's approvers as they stand now: people, teams, People cells of the item and board roles. */
  async resolveSteps(exec: Executor, accountId: string, item: { id: string; boardId: string }, settings: ApprovalSettings): Promise<ResolvedStep[]> {
    if (!settings.steps.length) return [];
    const peopleColumnIds = [...new Set(settings.steps.flatMap((s) => s.approvers.peopleColumnIds))];
    const roles = [...new Set(settings.steps.flatMap((s) => s.approvers.boardRoles))];
    const [cells, roleUsers, roleTeams] = await Promise.all([
      peopleColumnIds.length
        ? exec
            .select({ columnId: columnValues.columnId, value: columnValues.value })
            .from(columnValues)
            .where(and(eq(columnValues.itemId, item.id), inArray(columnValues.columnId, peopleColumnIds)))
        : Promise.resolve([]),
      roles.length
        ? exec
            .select({ userId: boardMembers.userId, role: boardMembers.role })
            .from(boardMembers)
            .where(and(eq(boardMembers.boardId, item.boardId), inArray(boardMembers.role, roles)))
        : Promise.resolve([]),
      roles.length
        ? exec
            .select({ teamId: boardTeamMembers.teamId, role: boardTeamMembers.role })
            .from(boardTeamMembers)
            .where(and(eq(boardTeamMembers.boardId, item.boardId), inArray(boardTeamMembers.role, roles)))
        : Promise.resolve([]),
    ]);
    const ids = (v: unknown, key: string): string[] => {
      const list = (v as Record<string, unknown> | null)?.[key];
      return Array.isArray(list) ? list.filter((x): x is string => typeof x === 'string') : [];
    };
    const draft = settings.steps.map((step) => {
      const userIds = new Set(step.approvers.userIds);
      const teamIds = new Set(step.approvers.teamIds);
      for (const c of cells) {
        if (!step.approvers.peopleColumnIds.includes(c.columnId)) continue;
        ids(c.value, 'userIds').forEach((id) => userIds.add(id));
        ids(c.value, 'teamIds').forEach((id) => teamIds.add(id));
      }
      for (const r of roleUsers) if (step.approvers.boardRoles.includes(r.role as 'owner' | 'member')) userIds.add(r.userId);
      for (const r of roleTeams) if (step.approvers.boardRoles.includes(r.role as 'owner' | 'member')) teamIds.add(r.teamId);
      return { userIds: [...userIds], teamIds: [...teamIds] };
    });
    // Only active members and teams of this account can approve.
    const allUsers = [...new Set(draft.flatMap((d) => d.userIds))];
    const allTeams = [...new Set(draft.flatMap((d) => d.teamIds))];
    const [activeUsers, liveTeams] = await Promise.all([
      allUsers.length
        ? exec
            .select({ id: accountMembers.userId })
            .from(accountMembers)
            .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.status, 'active'), inArray(accountMembers.userId, allUsers)))
        : Promise.resolve([]),
      allTeams.length
        ? exec.select({ id: teams.id }).from(teams).where(and(eq(teams.accountId, accountId), inArray(teams.id, allTeams)))
        : Promise.resolve([]),
    ]);
    const okUsers = new Set(activeUsers.map((r) => r.id));
    const okTeams = new Set(liveTeams.map((r) => r.id));
    return draft.map((d) => ({ userIds: d.userIds.filter((id) => okUsers.has(id)), teamIds: d.teamIds.filter((id) => okTeams.has(id)) }));
  }

  /** Active account members among `userIds` plus the members of `teamIds`. */
  private async peopleOf(exec: Executor, accountId: string, userIds: string[], teamIds: string[]): Promise<string[]> {
    const viaTeams = teamIds.length
      ? await exec
          .select({ userId: teamMembers.userId })
          .from(teamMembers)
          .innerJoin(teams, eq(teams.id, teamMembers.teamId))
          .where(and(inArray(teamMembers.teamId, teamIds), eq(teams.accountId, accountId)))
      : [];
    const wanted = [...new Set([...userIds, ...viaTeams.map((r) => r.userId)])];
    if (!wanted.length) return [];
    const rows = await exec
      .select({ userId: accountMembers.userId })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.status, 'active'), inArray(accountMembers.userId, wanted)));
    return rows.map((r) => r.userId);
  }

  private async validateReassign(auth: AuthContext, body: ApprovalActionBody): Promise<ResolvedStep> {
    const userIds = [...new Set(body.userIds ?? [])];
    const teamIds = [...new Set(body.teamIds ?? [])];
    if (!userIds.length && !teamIds.length) throw new BadRequestException('Reassign to at least one person or team');
    const people = await this.peopleOf(this.db, auth.accountId, userIds, []);
    if (people.length !== userIds.length) throw new BadRequestException('Approvers must be active members of this account');
    if (teamIds.length) {
      const found = await this.db.select({ id: teams.id }).from(teams).where(and(eq(teams.accountId, auth.accountId), inArray(teams.id, teamIds)));
      if (found.length !== teamIds.length) throw new BadRequestException('Unknown team');
    }
    return { userIds, teamIds };
  }

  /** Maps a refused action to its HTTP status, keeping the `code`. */
  private refusal(err: ApprovalActionError): HttpException {
    const body = { code: err.code, message: err.message, ...err.details };
    switch (err.code) {
      case 'approval_not_an_approver':
      case 'approval_self_approval':
      case 'approval_forbidden':
        return new ForbiddenException({ statusCode: 403, error: 'Forbidden', ...body });
      case 'approval_invalid_state':
        return new ConflictException({ statusCode: 409, error: 'Conflict', ...body });
      default:
        return new UnprocessableEntityException({ statusCode: 422, error: 'Unprocessable Entity', ...body });
    }
  }
}
