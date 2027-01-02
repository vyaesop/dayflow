import { HttpException, Inject, Injectable, Logger, OnModuleInit, Optional } from '@nestjs/common';
import { SettingsService } from '../settings/settings.service';
import { and, desc, eq, gte, inArray, ne, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { automationRules, automationRuns, boards, columnValues, domainEvents, items } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { matchesFilters, type PresetOptions } from '../boards/view-query';
import { ItemWritesService } from '../boards/item-writes.service';
import { EventsService } from '../events/events.service';
import { isEventOf, type AutomationVia, type DomainEvent, type EventActor } from '../events/event-types';
import { JobsService, type JobContext } from '../events/jobs.service';
import { ItemsService } from '../items/items.service';
import { ApprovalsService } from '../approvals/approvals.service';
import { NotifierService } from '../notifications/notifier.service';
import {
  AutomationConfigError,
  ITEMLESS_TRIGGERS,
  type ActionOf,
  type ActionSpec,
  type BoardShape,
  type RuleConfig,
  type TriggerOf,
  type TriggerSpec,
} from './automation-config';
import { AutomationContextService, peopleIn, toQueryItem, type ItemState, type RuleRow } from './automation-context.service';
import {
  causationDepth,
  DEFAULT_MAX_RUNS_PER_MINUTE,
  EVENT_TRIGGERS,
  eventItemId,
  isLoop,
  matchesTrigger,
  withinRateLimit,
} from './automation-logic';
import { renderTemplate } from './automation-template';
import { addDaysIso, dateArrivesAt, isIsoDate, localDateIn, nextRecurrence, type RecurrenceConfig } from './automation-time';

export const RUN_QUEUE = 'automations.run';
export const DATE_QUEUE = 'automations.date';
export const RECURRING_QUEUE = 'automations.recurring';
export const SWEEP_QUEUE = 'automations.sweep';

/** Runs kept per rule (older ones are trimmed once they are also a day old). */
export const RUN_LOG_LIMIT = 200;

export type RunStatus = 'running' | 'succeeded' | 'failed' | 'skipped' | 'stopped';

/** One occurrence of a rule's trigger. */
interface Occurrence {
  /** Idempotency key, unique per rule. */
  key: string;
  eventId?: number;
  event?: DomainEvent;
  itemId: string | null;
  depth: number;
  triggerUserId: string | null;
}

interface RunContext {
  rule: RuleRow;
  config: RuleConfig;
  shape: BoardShape;
  auth: AuthContext & { via: AutomationVia };
  boardName: string;
  item: ItemState | null;
  occurrence: Occurrence;
  updateText?: string;
}

type ActionResult = Record<string, unknown>;

/** A run that ended before any action: why. */
interface Halt {
  status: Exclude<RunStatus, 'running' | 'succeeded'>;
  reason: string;
  error?: string;
}

/**
 * The automation engine. Domain events are matched against enabled rules by
 * the `automations.dispatch` subscriber, which enqueues one
 * `automations.run` job per (event, rule); date-arrives and recurring rules
 * are driven by `automations.date` / `automations.recurring` jobs scheduled
 * at their fire time. Every run claims an `automation_runs` row keyed on
 * (rule, occurrence) first, so a retried or duplicated job never acts twice.
 *
 * Actions go through the ordinary write services as the rule's creator
 * (re-checked before each run) with `via: {automationId, depth}`, so they
 * produce normal activity entries, realtime frames and domain events — and
 * the next rule down the chain sees the depth and stops at
 * `MAX_CAUSATION_DEPTH`.
 */
@Injectable()
export class AutomationEngine implements OnModuleInit {
  private readonly logger = new Logger(AutomationEngine.name);
  private readonly maxRunsPerMinute = positiveInt(process.env.AUTOMATIONS_MAX_RUNS_PER_MINUTE, DEFAULT_MAX_RUNS_PER_MINUTE);

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly jobs: JobsService,
    private readonly context: AutomationContextService,
    private readonly itemWrites: ItemWritesService,
    private readonly itemsService: ItemsService,
    private readonly notifier: NotifierService,
    private readonly approvals: ApprovalsService,
    @Optional() private readonly settings?: SettingsService,
  ) {}

  /** The organisation switched automations off (Settings → Features): rules stay, nothing fires. */
  private async switchedOff(accountId: string): Promise<boolean> {
    return !!this.settings && !(await this.settings.isEnabled(accountId, 'automations'));
  }

  onModuleInit(): void {
    this.events.subscribe(
      'automations.dispatch',
      ['item.created', 'cell.changed', 'item.moved', 'item.deleted', 'update.created', 'file.version_added', 'file.version_restored', 'approval.changed'],
      (event) => this.dispatch(event),
      { maxAttempts: 8, when: (e) => e.boardId !== null },
    );
    this.events.subscribe(
      'automations.maintain',
      ['column.deleted', 'column.updated', 'group.deleted', 'board.updated', 'account.member_removed', 'account.member_role_changed', 'account.member_status_changed'],
      (event) => this.maintain(event),
      {
        maxAttempts: 5,
        when: (e) => {
          if (isEventOf(e, 'column.updated')) return e.payload.patch.settings !== undefined;
          if (isEventOf(e, 'board.updated')) return e.payload.patch.membersChanged === true;
          return true;
        },
      },
    );
    this.jobs.register<{ ruleId: string; eventId: number }>(RUN_QUEUE, (p, ctx) => this.runForEvent(p.ruleId, Number(p.eventId), ctx), {
      maxAttempts: 5,
      backoffMs: 10_000,
    });
    this.jobs.register<{ ruleId: string; itemId: string; fireAt: string }>(DATE_QUEUE, (p, ctx) => this.runForDate(p, ctx), {
      maxAttempts: 5,
      backoffMs: 30_000,
    });
    this.jobs.register<{ ruleId: string; slot: string }>(RECURRING_QUEUE, (p, ctx) => this.runRecurring(p, ctx), {
      maxAttempts: 5,
      backoffMs: 30_000,
    });
    this.jobs.register(SWEEP_QUEUE, () => this.sweep());
    this.jobs.schedule(SWEEP_QUEUE, { everyMs: 15 * 60 * 1000 });
  }

  // ------------------------------------------------------------------ dispatch

  /** Fan-out: one run job per rule whose trigger this event fires, plus date-arrives scheduling. */
  async dispatch(event: DomainEvent): Promise<void> {
    if (!event.boardId) return;
    if (await this.switchedOff(event.accountId)) return;
    const triggerTypes: string[] = [...(EVENT_TRIGGERS[event.type] ?? [])];
    const schedulesDates = event.type === 'cell.changed' || event.type === 'item.created';
    if (schedulesDates) triggerTypes.push('date_arrives');
    if (!triggerTypes.length) return;

    const rules = await this.db
      .select()
      .from(automationRules)
      .where(and(eq(automationRules.boardId, event.boardId), eq(automationRules.enabled, true), inArray(automationRules.triggerType, triggerTypes)));
    const jobs: Array<{ queue: string; payload: Record<string, unknown>; dedupeKey: string }> = [];
    for (const rule of rules) {
      const trigger = rule.trigger as TriggerSpec;
      if (trigger.type === 'date_arrives') {
        await this.scheduleDateFromEvent(rule, trigger, event);
      } else if (matchesTrigger(trigger, event)) {
        jobs.push({ queue: RUN_QUEUE, payload: { ruleId: rule.id, eventId: event.id }, dedupeKey: `automation:run:${rule.id}:${event.id}` });
      }
    }
    if (jobs.length) await this.jobs.enqueueMany(this.db, jobs);
  }

  private async runForEvent(ruleId: string, eventId: number, job?: JobContext): Promise<void> {
    const rule = await this.loadRule(ruleId);
    if (!rule?.enabled) return;
    const [event] = (await this.db.select().from(domainEvents).where(eq(domainEvents.id, eventId)).limit(1)) as DomainEvent[];
    if (!event || event.boardId !== rule.boardId) return;
    // The rule may have been edited since the event was dispatched.
    if (!matchesTrigger(rule.trigger as TriggerSpec, event)) return;
    await this.execute(
      rule,
      {
        key: `event:${event.id}`,
        eventId: event.id,
        event,
        itemId: eventItemId(event),
        depth: causationDepth(event),
        triggerUserId: event.actorUserId,
      },
      job,
    );
  }

  /**
   * How date presets in a rule's conditions resolve ("Due is this month",
   * "… this EFY quarter"): the organisation's calendar (`both` counts as
   * Ethiopian) and week start, with "today" taken in the rule's own time
   * zone — the same `resolveDateRange` saved views use.
   */
  async presetOptionsFor(rule: { accountId: string; timezone: string | null }): Promise<PresetOptions> {
    const org = this.settings ? await this.settings.presetOptionsFor(rule.accountId, null) : {};
    return { ...org, ...(rule.timezone ? { timeZone: rule.timezone } : {}) };
  }

  // --------------------------------------------------------------- date arrives

  private async scheduleDateFromEvent(rule: RuleRow, trigger: TriggerOf<'date_arrives'>, event: DomainEvent): Promise<void> {
    if (isEventOf(event, 'cell.changed')) {
      if (event.payload.columnId !== trigger.config.columnId) return;
      await this.scheduleDate(rule, trigger, event.payload.itemId, event.payload.value);
    } else if (isEventOf(event, 'item.created')) {
      const value = event.payload.item.values?.[trigger.config.columnId];
      if (value) await this.scheduleDate(rule, trigger, event.payload.item.id, value);
    }
  }

  /** Enqueues the date-arrives job for one item's cell, when its fire time is still ahead. */
  private async scheduleDate(rule: RuleRow, trigger: TriggerOf<'date_arrives'>, itemId: string, cell: unknown, now = new Date()): Promise<void> {
    const fireAt = fireTimeOf(trigger, cell, rule.timezone);
    if (!fireAt || fireAt.getTime() <= now.getTime()) return;
    const iso = fireAt.toISOString();
    await this.jobs.enqueue(this.db, DATE_QUEUE, { ruleId: rule.id, itemId, fireAt: iso }, { runAt: fireAt, dedupeKey: `automation:date:${rule.id}:${itemId}:${iso}` });
  }

  private async runForDate(p: { ruleId: string; itemId: string; fireAt: string }, job?: JobContext): Promise<void> {
    const rule = await this.loadRule(p.ruleId);
    if (!rule?.enabled || rule.triggerType !== 'date_arrives') return;
    const trigger = rule.trigger as TriggerOf<'date_arrives'>;
    const [cell] = await this.db
      .select({ value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.itemId, p.itemId), eq(columnValues.columnId, trigger.config.columnId)))
      .limit(1);
    // The date (or the rule) changed since this job was scheduled; the new value has its own job.
    if (fireTimeOf(trigger, cell?.value, rule.timezone)?.toISOString() !== p.fireAt) return;
    await this.execute(rule, { key: `date:${p.itemId}:${p.fireAt}`, itemId: p.itemId, depth: 0, triggerUserId: null }, job);
  }

  // ------------------------------------------------------------------ recurring

  /** Enqueues the next occurrence after `after` (idempotent: keyed on the slot). */
  async scheduleRecurring(rule: RuleRow, after = new Date()): Promise<Date | null> {
    const trigger = rule.trigger as TriggerOf<'recurring'>;
    const next = nextRecurrence(trigger.config as RecurrenceConfig, rule.timezone, after);
    if (!next) return null;
    const slot = next.toISOString();
    await this.jobs.enqueue(this.db, RECURRING_QUEUE, { ruleId: rule.id, slot }, { runAt: next, dedupeKey: `automation:recurring:${rule.id}:${slot}` });
    return next;
  }

  private async runRecurring(p: { ruleId: string; slot: string }, job?: JobContext): Promise<void> {
    const rule = await this.loadRule(p.ruleId);
    if (!rule?.enabled || rule.triggerType !== 'recurring') return;
    const slot = new Date(p.slot);
    const expected = nextRecurrence((rule.trigger as TriggerOf<'recurring'>).config as RecurrenceConfig, rule.timezone, new Date(slot.getTime() - 1));
    // The schedule changed since this job was queued; the new slot has its own job.
    if (expected?.toISOString() !== p.slot) return;
    await this.execute(rule, { key: `schedule:${p.slot}`, itemId: null, depth: 0, triggerUserId: null }, job);
    // Never catch up on a backlog of missed slots: the next one is in the future.
    await this.scheduleRecurring(rule, new Date(Math.max(slot.getTime(), Date.now())));
  }

  /**
   * (Re)creates the clock-driven jobs of a rule that was just created,
   * edited or enabled. Stale jobs of the old configuration notice the change
   * and do nothing when they run.
   */
  async reschedule(rule: RuleRow): Promise<void> {
    if (!rule.enabled) return;
    const trigger = rule.trigger as TriggerSpec;
    if (trigger.type === 'recurring') {
      await this.scheduleRecurring(rule);
    } else if (trigger.type === 'date_arrives') {
      const cells = await this.db
        .select({ itemId: columnValues.itemId, value: columnValues.value })
        .from(columnValues)
        .innerJoin(items, eq(items.id, columnValues.itemId))
        .where(and(eq(columnValues.columnId, trigger.config.columnId), itemIsLive()));
      const now = new Date();
      for (const cell of cells) await this.scheduleDate(rule, trigger, cell.itemId, cell.value, now);
    }
  }

  /** Safety net for recurring chains (a dead-lettered job would otherwise end one). */
  private async sweep(): Promise<void> {
    const rules = await this.db
      .select()
      .from(automationRules)
      .where(and(eq(automationRules.enabled, true), eq(automationRules.triggerType, 'recurring')));
    for (const rule of rules) await this.scheduleRecurring(rule);
  }

  // ------------------------------------------------------------------ execution

  /**
   * Runs a rule for one occurrence, at most once: the run row is claimed
   * first; a retried job finds it and either stops (already finished) or
   * resumes after the last completed action.
   */
  async execute(rule: RuleRow, occurrence: Occurrence, job?: JobContext): Promise<void> {
    if (await this.switchedOff(rule.accountId)) return;
    const [claimed] = await this.db
      .insert(automationRuns)
      .values({
        ruleId: rule.id,
        boardId: rule.boardId,
        triggerKey: occurrence.key,
        eventId: occurrence.eventId ?? null,
        itemId: occurrence.itemId,
        status: 'running',
        depth: occurrence.depth,
      })
      .onConflictDoNothing()
      .returning();
    let run = claimed;
    if (!run) {
      [run] = await this.db
        .select()
        .from(automationRuns)
        .where(and(eq(automationRuns.ruleId, rule.id), eq(automationRuns.triggerKey, occurrence.key)))
        .limit(1);
      if (!run || run.status !== 'running') return;
    }
    // Past its first action, a run resumes without re-checking conditions or
    // the rate limit (its own earlier actions may have changed the item).
    const resumed = run.actionsDone > 0;

    let ctx: RunContext;
    try {
      const prepared = await this.prepare(rule, occurrence, run.id, resumed);
      if ('halt' in prepared) {
        await this.finish(rule.id, run.id, prepared.halt.status, prepared.halt.reason, prepared.halt.error);
        return;
      }
      ctx = prepared.ctx;
    } catch (err) {
      if (job && job.attempt < job.maxAttempts) throw err;
      await this.finish(rule.id, run.id, 'failed', 'error', errorMessage(err));
      return;
    }

    const results = [...((run.results as ActionResult[]) ?? [])];
    for (let index = run.actionsDone; index < ctx.config.actions.length; index++) {
      const action = ctx.config.actions[index];
      try {
        const result = await this.perform(action, ctx, async (tx, outcome) => {
          await tx
            .update(automationRuns)
            .set({ actionsDone: index + 1, results: [...results, { index, type: action.type, ok: true, ...outcome }] })
            .where(eq(automationRuns.id, run.id));
        });
        results.push({ index, type: action.type, ok: true, ...result.outcome });
        if (!result.recorded) {
          await this.db.update(automationRuns).set({ actionsDone: index + 1, results }).where(eq(automationRuns.id, run.id));
        }
      } catch (err) {
        // Business refusals (403/404/400 from a write service) are final;
        // anything else (the database blinked) is retried by the job,
        // resuming at this action.
        if (!(err instanceof HttpException) && job && job.attempt < job.maxAttempts) throw err;
        results.push({ index, type: action.type, ok: false, error: errorMessage(err) });
        await this.db.update(automationRuns).set({ results }).where(eq(automationRuns.id, run.id));
        await this.finish(rule.id, run.id, 'failed', 'action_failed', `Action ${index + 1} (${action.type}): ${errorMessage(err)}`, ctx.item?.id);
        return;
      }
    }
    await this.finish(rule.id, run.id, 'succeeded', null, null, ctx.item?.id);
  }

  /** Every check before the first action; returns why to stop, or what the actions need. */
  private async prepare(rule: RuleRow, occ: Occurrence, runId: string, resumed: boolean): Promise<{ halt: Halt } | { ctx: RunContext }> {
    if (isLoop(occ.depth)) {
      return { halt: { status: 'stopped', reason: 'loop', error: `Stopped: this rule was triggered by a chain of ${occ.depth} automations` } };
    }
    const [board] = await this.db.select({ name: boards.name, archivedAt: boards.archivedAt, trashedAt: boards.trashedAt }).from(boards).where(eq(boards.id, rule.boardId)).limit(1);
    if (!board || board.archivedAt || board.trashedAt) return { halt: { status: 'stopped', reason: 'board_inactive' } };

    const authority = await this.context.authority(rule);
    if ('problem' in authority) {
      await this.disable(rule, 'creator_lost_access', authority.problem);
      return { halt: { status: 'stopped', reason: 'creator_lost_access', error: authority.problem } };
    }

    let config: RuleConfig;
    let shape: BoardShape;
    try {
      ({ config, shape } = await this.context.revalidate(rule, authority.auth));
    } catch (err) {
      if (!(err instanceof AutomationConfigError)) throw err;
      await this.disable(rule, 'invalid_config', err.message);
      return { halt: { status: 'stopped', reason: 'invalid_config', error: err.message } };
    }

    if (!resumed) {
      const [recent] = await this.db
        .select({ n: sql<number>`count(*)::int` })
        .from(automationRuns)
        .where(
          and(
            eq(automationRuns.boardId, rule.boardId),
            gte(automationRuns.startedAt, new Date(Date.now() - 60_000)),
            inArray(automationRuns.status, ['running', 'succeeded', 'failed']),
            ne(automationRuns.id, runId),
          ),
        );
      if (!withinRateLimit(Number(recent?.n ?? 0), this.maxRunsPerMinute)) {
        return { halt: { status: 'stopped', reason: 'rate_limited', error: `More than ${this.maxRunsPerMinute} automation runs on this board in the last minute` } };
      }
    }

    let item: ItemState | null = null;
    if (occ.itemId) {
      item = await this.context.loadItem(occ.itemId);
      const archivedTrigger = config.trigger.type === 'item_archived';
      const gone = !item || item.boardId !== rule.boardId || item.trashedAt || (!archivedTrigger && item.archivedAt);
      if (gone) return { halt: { status: 'skipped', reason: 'item_gone' } };
    } else if (!ITEMLESS_TRIGGERS.has(config.trigger.type)) {
      return { halt: { status: 'skipped', reason: 'item_gone' } };
    }

    if (item && config.conditions && !resumed) {
      const ok = matchesFilters(toQueryItem(item), config.conditions, shape.columns, {
        userId: rule.createdByUserId,
        now: new Date(),
        ...(await this.presetOptionsFor(rule)),
      });
      if (!ok) return { halt: { status: 'skipped', reason: 'condition' } };
    }

    const updateText = occ.event && isEventOf(occ.event, 'update.created') ? occ.event.payload.snippet : undefined;
    return {
      ctx: {
        rule,
        config,
        shape,
        // A client id no connection uses: realtime then skips nobody, so the
        // creator's own devices see the automation's change too.
        auth: { ...authority.auth, clientId: `automation:${rule.id}`, via: { automationId: rule.id, depth: occ.depth + 1 } },
        boardName: board.name,
        item,
        occurrence: occ,
        updateText,
      },
    };
  }

  private async perform(
    action: ActionSpec,
    ctx: RunContext,
    markDone: (tx: Executor, outcome: ActionResult) => Promise<void>,
  ): Promise<{ outcome: ActionResult; recorded: boolean }> {
    const { auth } = ctx;
    const item = ctx.item;
    const needItem = (): ItemState => {
      if (!item) throw new AutomationActionError('There is no item to act on');
      return item;
    };
    const refresh = async () => {
      if (ctx.item) ctx.item = (await this.context.loadItem(ctx.item.id)) ?? ctx.item;
    };

    switch (action.type) {
      case 'notify': {
        const recipients = await this.recipientsOf(action, ctx);
        const message = await this.render(action.message, ctx);
        const outcome = { notified: recipients };
        await this.events.transaction(async (tx) => {
          if (recipients.length) {
            await this.notifier.dispatch(
              recipients.map((userId) => ({
                accountId: ctx.rule.accountId,
                userId,
                type: 'automation' as const,
                actorUserId: auth.userId,
                payload: {
                  boardId: ctx.rule.boardId,
                  boardName: ctx.boardName,
                  itemId: item?.id,
                  itemName: item?.name ?? '',
                  message,
                  automationId: ctx.rule.id,
                  automationName: ctx.rule.name,
                },
              })),
              { tx },
            );
          }
          // Marked in the same transaction: a retry can never notify twice.
          await markDone(tx, outcome);
        });
        return { outcome, recorded: true };
      }
      case 'set_column': {
        const target = needItem();
        const value = this.resolveSetValue(action, ctx, target);
        if (value === undefined) return { outcome: { skipped: 'no value to set' }, recorded: false };
        const res = await this.itemWrites.setCellValue(auth, target.id, action.columnId, value);
        await refresh();
        return { outcome: { itemId: target.id, columnId: action.columnId, value: res.value }, recorded: false };
      }
      case 'clear_column': {
        const target = needItem();
        await this.itemWrites.setCellValue(auth, target.id, action.columnId, null);
        await refresh();
        return { outcome: { itemId: target.id, columnId: action.columnId }, recorded: false };
      }
      case 'assign_creator': {
        const target = needItem();
        if (!target.createdByUserId) return { outcome: { skipped: 'the item has no creator' }, recorded: false };
        const userIds = mergeIds(target.values[action.columnId], [target.createdByUserId]);
        await this.itemWrites.setCellValue(auth, target.id, action.columnId, { userIds });
        await refresh();
        return { outcome: { itemId: target.id, userIds }, recorded: false };
      }
      case 'move_to_group': {
        const target = needItem();
        if (target.groupId === action.groupId) return { outcome: { unchanged: true }, recorded: false };
        await this.itemWrites.moveItem(auth, target.id, { groupId: action.groupId });
        await refresh();
        return { outcome: { itemId: target.id, groupId: action.groupId }, recorded: false };
      }
      case 'move_to_board': {
        const target = needItem();
        await this.itemWrites.moveToBoard(auth, target.id, { boardId: action.boardId, groupId: action.groupId });
        return { outcome: { itemId: target.id, boardId: action.boardId }, recorded: false };
      }
      case 'duplicate_item': {
        const copy = await this.itemWrites.duplicateItem(auth, needItem().id);
        return { outcome: { itemId: copy.id }, recorded: false };
      }
      case 'create_item': {
        const name = (await this.render(action.name, ctx)).slice(0, 500) || 'New item';
        const created = await this.itemWrites.createItem(auth, ctx.rule.boardId, { groupId: action.groupId, name });
        for (const [columnId, value] of Object.entries(action.values ?? {})) {
          await this.itemWrites.setCellValue(auth, created.id, columnId, value);
        }
        // Item-less rules act on the item they just created from here on.
        if (!ctx.item) ctx.item = await this.context.loadItem(created.id);
        return { outcome: { itemId: created.id }, recorded: false };
      }
      case 'create_subitem': {
        const parent = needItem();
        const name = (await this.render(action.name, ctx)).slice(0, 500) || 'New subitem';
        const created = await this.itemWrites.createSubitem(auth, parent.id, { name });
        for (const [columnId, value] of Object.entries(action.values ?? {})) {
          await this.itemWrites.setCellValue(auth, created.id, columnId, value);
        }
        return { outcome: { itemId: created.id }, recorded: false };
      }
      case 'archive_item':
        await this.itemWrites.archiveItem(auth, needItem().id);
        return { outcome: { itemId: needItem().id }, recorded: false };
      case 'delete_item':
        await this.itemWrites.trashItem(auth, needItem().id);
        return { outcome: { itemId: needItem().id }, recorded: false };
      case 'submit_for_approval': {
        const target = needItem();
        const res = await this.approvals.submitFromAutomation(auth, target.id, action.columnId);
        await refresh();
        return { outcome: res.submitted ? { itemId: target.id, columnId: action.columnId, state: res.state } : { skipped: `approval is ${res.state}` }, recorded: false };
      }
      case 'create_update': {
        const target = needItem();
        const body = (await this.render(action.body, ctx)).slice(0, 10_000) || '(automation)';
        const update = await this.itemsService.addUpdate(auth, target.id, body);
        return { outcome: { itemId: target.id, updateId: update.id }, recorded: false };
      }
    }
  }

  /** The cell value a set_column action writes, or undefined when there is nothing to write. */
  resolveSetValue(action: ActionOf<'set_column'>, ctx: Pick<RunContext, 'rule' | 'occurrence'>, item: ItemState, now = new Date()): unknown {
    if (action.dynamic) {
      switch (action.dynamic.kind) {
        case 'today':
          return { date: addDaysIso(localDateIn(now, ctx.rule.timezone), action.dynamic.offsetDays) };
        case 'trigger_user':
        case 'item_creator': {
          const who = action.dynamic.kind === 'trigger_user' ? ctx.occurrence.triggerUserId : item.createdByUserId;
          if (!who) return undefined;
          return { userIds: action.mode === 'add' ? mergeIds(item.values[action.columnId], [who]) : [who] };
        }
      }
    }
    if (action.mode === 'add') {
      const add = ((action.value as { userIds?: string[] } | null)?.userIds ?? []) as string[];
      return { userIds: mergeIds(item.values[action.columnId], add) };
    }
    return action.value;
  }

  async recipientsOf(action: ActionOf<'notify'>, ctx: Pick<RunContext, 'rule' | 'item' | 'occurrence'>): Promise<string[]> {
    const r = action.recipients;
    const ids: string[] = [...(r.userIds ?? [])];
    for (const columnId of r.peopleColumnIds ?? []) ids.push(...mergeIds(ctx.item?.values[columnId], []));
    if (r.itemCreator && ctx.item?.createdByUserId) ids.push(ctx.item.createdByUserId);
    if (r.triggerUser && ctx.occurrence.triggerUserId) ids.push(ctx.occurrence.triggerUserId);
    return this.context.activeMembers(ctx.rule.accountId, ids);
  }

  async render(template: string, ctx: Pick<RunContext, 'shape' | 'item' | 'boardName' | 'occurrence' | 'updateText'>): Promise<string> {
    const item = ctx.item;
    const names = await this.context.names([...(item ? peopleIn(item.values) : []), ...(ctx.occurrence.triggerUserId ? [ctx.occurrence.triggerUserId] : [])]);
    return renderTemplate(template, {
      item: item
        ? { name: item.name, serial: item.serial, values: item.values, createdAt: item.createdAt.toISOString(), updatedAt: item.updatedAt.toISOString() }
        : null,
      groupName: item ? ctx.shape.groups.find((g) => g.id === item.groupId)?.title : undefined,
      boardName: ctx.boardName,
      columns: ctx.shape.columns,
      memberNames: names,
      triggerUserId: ctx.occurrence.triggerUserId,
      updateText: ctx.updateText,
    });
  }

  /** Ends a run (once) and rolls its outcome into the rule's counters; trims the log. */
  private async finish(ruleId: string, runId: string, status: RunStatus, reason: string | null, error?: string | null, itemId?: string): Promise<void> {
    const [done] = await this.db
      .update(automationRuns)
      .set({ status, reason, error: error ? error.slice(0, 2_000) : null, finishedAt: new Date(), ...(itemId ? { itemId } : {}) })
      .where(and(eq(automationRuns.id, runId), eq(automationRuns.status, 'running')))
      .returning({ id: automationRuns.id });
    if (!done) return;
    await this.db
      .update(automationRules)
      .set({
        runCount: sql`${automationRules.runCount} + 1`,
        successCount: status === 'succeeded' ? sql`${automationRules.successCount} + 1` : automationRules.successCount,
        failureCount: status === 'failed' ? sql`${automationRules.failureCount} + 1` : automationRules.failureCount,
        lastRunAt: new Date(),
        lastRunStatus: status,
      })
      .where(eq(automationRules.id, ruleId));
    await this.trim(ruleId);
  }

  /** Keeps the newest RUN_LOG_LIMIT runs; older ones go once they are past the one-day retry window. */
  private async trim(ruleId: string): Promise<void> {
    await this.db.execute(sql`
      delete from ${automationRuns}
      where id in (
        select id from ${automationRuns} where rule_id = ${ruleId}
        order by started_at desc offset ${RUN_LOG_LIMIT}
      ) and started_at < now() - interval '1 day'`);
  }

  // ---------------------------------------------------------------- maintenance

  /** Turns a rule off with a reason the UI can show. Returns false when it was already off. */
  async disable(rule: Pick<RuleRow, 'id' | 'accountId' | 'boardId'>, reason: string, message: string, actor?: EventActor): Promise<boolean> {
    return this.events.transaction(async (tx) => {
      const [row] = await tx
        .update(automationRules)
        .set({ enabled: false, disabledReason: reason, disabledMessage: message.slice(0, 500), updatedAt: new Date() })
        .where(and(eq(automationRules.id, rule.id), eq(automationRules.enabled, true)))
        .returning({ id: automationRules.id });
      if (!row) return false;
      await this.events.record(tx, actor ?? { accountId: rule.accountId, userId: null }, {
        type: 'automation.changed',
        boardId: rule.boardId,
        payload: { automationId: rule.id, change: 'disabled', enabled: false, disabledReason: reason },
      });
      this.logger.log(`Automation ${rule.id} disabled (${reason}): ${message}`);
      return true;
    });
  }

  /**
   * Re-checks rules after something they may depend on changed: a column,
   * label or group was deleted, board membership or an account member's
   * role/status changed. Broken rules are disabled now rather than at their
   * next run.
   */
  private async maintain(event: DomainEvent): Promise<void> {
    let rules: RuleRow[];
    const live = and(eq(automationRules.accountId, event.accountId), eq(automationRules.enabled, true));
    if (event.type.startsWith('account.')) {
      const userId = (event.payload as { userId?: string }).userId;
      if (!userId) return;
      rules = await this.db.select().from(automationRules).where(and(live, eq(automationRules.createdByUserId, userId)));
    } else {
      if (!event.boardId) return;
      rules = await this.db.select().from(automationRules).where(and(live, eq(automationRules.boardId, event.boardId)));
      const goneId = (event.payload as { groupId?: string; columnId?: string }).groupId ?? (event.payload as { columnId?: string }).columnId;
      if (event.type === 'group.deleted' && goneId) {
        // Move-to-board actions elsewhere may target the deleted group.
        const others = await this.db
          .select()
          .from(automationRules)
          .where(and(live, ne(automationRules.boardId, event.boardId), sql`${automationRules.actions}::text like ${`%${goneId}%`}`));
        rules.push(...others);
      }
    }
    for (const rule of rules) await this.recheck(rule);
  }

  /** Disables `rule` when its creator lost access or its configuration no longer fits the board. */
  async recheck(rule: RuleRow): Promise<{ ok: true } | { ok: false; reason: string; message: string }> {
    const authority = await this.context.authority(rule);
    if ('problem' in authority) {
      await this.disable(rule, 'creator_lost_access', authority.problem);
      return { ok: false, reason: 'creator_lost_access', message: authority.problem };
    }
    try {
      await this.context.revalidate(rule, authority.auth);
    } catch (err) {
      if (!(err instanceof AutomationConfigError)) throw err;
      await this.disable(rule, 'invalid_config', err.message);
      return { ok: false, reason: 'invalid_config', message: err.message };
    }
    return { ok: true };
  }

  private async loadRule(ruleId: string): Promise<RuleRow | null> {
    const [rule] = await this.db.select().from(automationRules).where(eq(automationRules.id, ruleId)).limit(1);
    return rule ?? null;
  }

  /** Recent runs, newest first. */
  async runs(where: { ruleId?: string; boardId?: string }, limit: number, before?: Date) {
    return this.db
      .select()
      .from(automationRuns)
      .where(
        and(
          where.ruleId ? eq(automationRuns.ruleId, where.ruleId) : undefined,
          where.boardId ? eq(automationRuns.boardId, where.boardId) : undefined,
          before ? sql`${automationRuns.startedAt} < ${before}` : undefined,
        ),
      )
      .orderBy(desc(automationRuns.startedAt))
      .limit(limit);
  }
}

/** A refusal raised by the engine itself (no item to act on…), final like a 4xx. */
export class AutomationActionError extends HttpException {
  constructor(message: string) {
    super({ statusCode: 422, message, error: 'Automation Error' }, 422);
  }
}

/** When a date-arrives rule fires for a cell value; null when the cell holds no date. */
export function fireTimeOf(trigger: TriggerOf<'date_arrives'>, cell: unknown, timeZone: string): Date | null {
  const value = cell as { date?: unknown; time?: unknown } | null | undefined;
  if (!value || !isIsoDate(value.date)) return null;
  return dateArrivesAt({ date: value.date, time: typeof value.time === 'string' ? value.time : null }, trigger.config, timeZone);
}

function mergeIds(cell: unknown, add: string[]): string[] {
  const have = (cell as { userIds?: unknown } | null)?.userIds;
  const base = Array.isArray(have) ? have.filter((x): x is string => typeof x === 'string') : [];
  return [...new Set([...base, ...add])];
}

function errorMessage(err: unknown): string {
  if (err instanceof HttpException) {
    const body = err.getResponse();
    if (typeof body === 'object' && body && 'message' in body) {
      const m = (body as { message: unknown }).message;
      return Array.isArray(m) ? m.join('; ') : String(m);
    }
  }
  return err instanceof Error ? err.message : String(err);
}

function positiveInt(raw: string | undefined, fallback: number): number {
  const n = Number(raw);
  return Number.isInteger(n) && n > 0 ? n : fallback;
}
