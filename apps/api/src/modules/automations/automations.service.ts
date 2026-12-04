import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { automationRules, automationRuns } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService } from '../access/board-context.service';
import { matchesRule, type ViewFilters } from '../boards/view-query';
import { EventsService } from '../events/events.service';
import {
  AutomationConfigError,
  parseRuleInput,
  type ActionSpec,
  type BoardShape,
  type RuleConfig,
  type RuleInput,
  type TriggerOf,
  type TriggerSpec,
} from './automation-config';
import { SettingsService } from '../settings/settings.service';
import { AutomationContextService, toQueryItem, type RuleRow } from './automation-context.service';
import { describeAction, describeRule, describeTrigger } from './automation-describe';
import { AutomationEngine, fireTimeOf } from './automation-engine.service';
import { nextRecurrence, type RecurrenceConfig } from './automation-time';
import { buildFromRecipe, RECIPES } from './recipes';

/** Recurring triggers name no column, group or board: their description needs no board shape. */
const EMPTY_SHAPE: BoardShape = { boardId: '', columns: [], groups: [], memberIds: new Set(), boards: new Map() };

export interface AutomationPayload {
  id: string;
  boardId: string;
  name: string;
  trigger: TriggerSpec;
  conditions: ViewFilters | null;
  actions: ActionSpec[];
  timezone: string;
  recipeKey: string | null;
  enabled: boolean;
  disabledReason: string | null;
  disabledMessage: string | null;
  createdBy: { userId: string; fullName: string } | null;
  createdAt: string;
  updatedAt: string;
  lastRunAt: string | null;
  lastRunStatus: string | null;
  runCount: number;
  successCount: number;
  failureCount: number;
  /** Recurring rules: the next scheduled occurrence. */
  nextRunAt: string | null;
  /** Recurring rules: the schedule in words, e.g. "On the last day of every EFY quarter at 17:00". */
  schedule: string | null;
}

export interface RunPayload {
  id: string;
  automationId: string;
  boardId: string;
  status: string;
  reason: string | null;
  error: string | null;
  itemId: string | null;
  eventId: number | null;
  triggerKey: string;
  depth: number;
  actions: unknown;
  startedAt: string;
  finishedAt: string | null;
}

/**
 * Automation rules: CRUD, enable/disable, the recipe catalog, the run log
 * and dry runs. Board editors manage rules; anyone who can see the board can
 * list them. Every change records an `automation.changed` board event.
 */
@Injectable()
export class AutomationsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
    private readonly context: AutomationContextService,
    private readonly engine: AutomationEngine,
    private readonly settings: SettingsService,
  ) {}

  recipes() {
    return RECIPES;
  }

  async list(auth: AuthContext, boardId: string): Promise<AutomationPayload[]> {
    await this.ctx.visibleBoard(auth, boardId);
    const rows = await this.db.select().from(automationRules).where(eq(automationRules.boardId, boardId)).orderBy(asc(automationRules.createdAt));
    return this.present(rows);
  }

  async get(auth: AuthContext, id: string): Promise<AutomationPayload> {
    const rule = await this.visibleRule(auth, id);
    return (await this.present([rule]))[0];
  }

  async create(auth: AuthContext, boardId: string, body: unknown): Promise<AutomationPayload> {
    await this.ctx.writableBoard(auth, boardId);
    const input = this.parse(this.fromRecipe(body));
    const { config, shape } = await this.validate(auth, boardId, input);
    const name = input.name ?? describeRule(config, shape);

    const rule = await this.events.transaction(async (tx) => {
      const [row] = await tx
        .insert(automationRules)
        .values({
          accountId: auth.accountId,
          boardId,
          name,
          triggerType: config.trigger.type,
          trigger: config.trigger,
          conditions: config.conditions,
          actions: config.actions,
          timezone: config.timezone,
          recipeKey: input.recipeKey ?? null,
          enabled: input.enabled ?? true,
          createdByUserId: auth.userId,
          updatedByUserId: auth.userId,
        })
        .returning();
      await this.recordChange(tx, auth, row, 'created');
      return row;
    });
    await this.engine.reschedule(rule);
    return (await this.present([rule]))[0];
  }

  /** Partial update: any of name, trigger, conditions, actions, timezone, enabled. The result is revalidated as a whole. */
  async update(auth: AuthContext, id: string, body: unknown): Promise<AutomationPayload> {
    const rule = await this.writableRule(auth, id);
    const patch = (typeof body === 'object' && body !== null && !Array.isArray(body) ? body : {}) as Record<string, unknown>;
    const input = this.parse({
      name: patch.name ?? rule.name,
      trigger: patch.trigger ?? rule.trigger,
      conditions: 'conditions' in patch ? patch.conditions : rule.conditions,
      actions: patch.actions ?? rule.actions,
      timezone: patch.timezone ?? rule.timezone,
      ...(patch.enabled !== undefined ? { enabled: patch.enabled } : {}),
      ...(rule.recipeKey && patch.recipeKey === undefined ? { recipeKey: rule.recipeKey } : patch.recipeKey ? { recipeKey: patch.recipeKey } : {}),
    });
    const { config } = await this.validate(auth, rule.boardId, input);
    const enabling = input.enabled === true && !rule.enabled;
    if (enabling) await this.assertCanRun(auth, rule);
    const enabled = input.enabled ?? rule.enabled;

    const updated = await this.events.transaction(async (tx) => {
      const [row] = await tx
        .update(automationRules)
        .set({
          name: input.name ?? rule.name,
          triggerType: config.trigger.type,
          trigger: config.trigger,
          conditions: config.conditions,
          actions: config.actions,
          timezone: config.timezone,
          recipeKey: input.recipeKey ?? null,
          enabled,
          ...(enabled ? { disabledReason: null, disabledMessage: null } : {}),
          ...(enabling ? this.takeOverIfOrphaned(auth, rule) : {}),
          updatedByUserId: auth.userId,
          updatedAt: new Date(),
        })
        .where(eq(automationRules.id, id))
        .returning();
      await this.recordChange(tx, auth, row, enabling ? 'enabled' : !enabled && rule.enabled ? 'disabled' : 'updated');
      return row;
    });
    await this.engine.reschedule(updated);
    return (await this.present([updated]))[0];
  }

  async setEnabled(auth: AuthContext, id: string, enabled: boolean): Promise<AutomationPayload> {
    const rule = await this.writableRule(auth, id);
    if (rule.enabled === enabled) return (await this.present([rule]))[0];
    if (enabled) {
      // Revalidate against the board as it is now; a rule disabled for a
      // deleted column cannot come back until it is edited.
      try {
        await this.context.revalidate(rule, auth);
      } catch (err) {
        throw this.toHttp(err);
      }
      await this.assertCanRun(auth, rule);
    }
    const updated = await this.events.transaction(async (tx) => {
      const [row] = await tx
        .update(automationRules)
        .set({
          enabled,
          disabledReason: null,
          disabledMessage: null,
          ...(enabled ? this.takeOverIfOrphaned(auth, rule) : {}),
          updatedByUserId: auth.userId,
          updatedAt: new Date(),
        })
        .where(eq(automationRules.id, id))
        .returning();
      await this.recordChange(tx, auth, row, enabled ? 'enabled' : 'disabled');
      return row;
    });
    await this.engine.reschedule(updated);
    return (await this.present([updated]))[0];
  }

  async remove(auth: AuthContext, id: string): Promise<{ ok: true }> {
    const rule = await this.writableRule(auth, id);
    await this.events.transaction(async (tx) => {
      await tx.delete(automationRules).where(eq(automationRules.id, id));
      await this.recordChange(tx, auth, { ...rule, enabled: false }, 'deleted');
    });
    return { ok: true };
  }

  async runs(auth: AuthContext, id: string, query: { limit?: string; before?: string }): Promise<RunPayload[]> {
    const rule = await this.visibleRule(auth, id);
    return (await this.engine.runs({ ruleId: rule.id }, clampLimit(query.limit), parseBefore(query.before))).map(presentRun);
  }

  async boardRuns(auth: AuthContext, boardId: string, query: { limit?: string; before?: string }): Promise<RunPayload[]> {
    await this.ctx.visibleBoard(auth, boardId);
    return (await this.engine.runs({ boardId }, clampLimit(query.limit), parseBefore(query.before))).map(presentRun);
  }

  /**
   * Dry run: evaluates a saved rule (or an unsaved config) against one item
   * and reports whether the conditions hold and what each action would do —
   * without writing anything. The caller plays the "person who triggered".
   */
  async test(auth: AuthContext, target: { ruleId: string } | { boardId: string; rule: unknown }, itemId: unknown) {
    let boardId: string;
    let input: RuleInput;
    let ruleRow: RuleRow | null = null;
    if ('ruleId' in target) {
      ruleRow = await this.visibleRule(auth, target.ruleId);
      boardId = ruleRow.boardId;
      input = this.parse({ trigger: ruleRow.trigger, conditions: ruleRow.conditions, actions: ruleRow.actions, timezone: ruleRow.timezone });
    } else {
      boardId = target.boardId;
      await this.ctx.visibleBoard(auth, boardId);
      input = this.parse(this.fromRecipe(target.rule));
    }
    if (typeof itemId !== 'string') throw new BadRequestException('itemId is required');
    const item = await this.context.loadItem(itemId);
    if (!item || item.boardId !== boardId) throw new NotFoundException('Item not found on this board');
    await this.ctx.visibleItem(auth, itemId, { includeInactive: true });
    const { config, shape } = await this.validate(auth, boardId, input);

    const warnings: string[] = [];
    if (ruleRow) {
      if (!ruleRow.enabled) warnings.push(`The rule is disabled${ruleRow.disabledMessage ? `: ${ruleRow.disabledMessage}` : ''}`);
      const authority = await this.context.authority(ruleRow);
      if ('problem' in authority) warnings.push(authority.problem);
    }
    if (item.archivedAt && config.trigger.type !== 'item_archived') warnings.push('The item is archived');
    if (item.trashedAt) warnings.push('The item is in the trash');

    const queryItem = toQueryItem(item);
    const now = new Date();
    const presets = await this.engine.presetOptionsFor({ accountId: auth.accountId, timezone: config.timezone });
    const conditionResults = (config.conditions?.rules ?? []).map((r) => ({
      id: r.id,
      field: r.field,
      operator: r.operator,
      matched: matchesRule(queryItem, r, shape.columns, { userId: ruleRow?.createdByUserId ?? auth.userId, now, ...presets }),
    }));
    const conditionsMet =
      !config.conditions || !conditionResults.length
        ? true
        : config.conditions.conjunction === 'or'
          ? conditionResults.some((c) => c.matched)
          : conditionResults.every((c) => c.matched);

    const occurrence = { key: 'dry-run', itemId, depth: 0, triggerUserId: auth.userId };
    const fakeRule = (ruleRow ?? { id: 'dry-run', accountId: auth.accountId, boardId, timezone: config.timezone, createdByUserId: auth.userId, name: 'Dry run' }) as RuleRow;
    const runCtx = { rule: { ...fakeRule, timezone: config.timezone }, shape, item, boardName: await this.context.boardName(boardId), occurrence };
    const actions = [];
    for (const [index, action] of config.actions.entries()) {
      const preview: Record<string, unknown> = {};
      if (action.type === 'notify') {
        preview.recipients = await this.engine.recipientsOf(action, runCtx);
        preview.message = await this.engine.render(action.message, runCtx);
      } else if (action.type === 'set_column') {
        preview.value = this.engine.resolveSetValue(action, runCtx, item, now) ?? null;
      } else if (action.type === 'create_item' || action.type === 'create_subitem') {
        preview.name = await this.engine.render(action.name, runCtx);
      } else if (action.type === 'create_update') {
        preview.body = await this.engine.render(action.body, runCtx);
      }
      actions.push({ index, type: action.type, summary: describeAction(action, shape), preview });
    }

    let fireAt: string | null = null;
    if (config.trigger.type === 'date_arrives') {
      const cell = item.values[(config.trigger as TriggerOf<'date_arrives'>).config.columnId];
      fireAt = fireTimeOf(config.trigger as TriggerOf<'date_arrives'>, cell, config.timezone)?.toISOString() ?? null;
      if (!fireAt) warnings.push('The item has no date in the trigger column, so the rule would not fire for it');
    }

    return { itemId, conditionsMet, conditions: conditionResults, actions, fireAt, warnings };
  }

  // ------------------------------------------------------------------ helpers

  /** `{ recipe: { key, params }, name?, … }` → an ordinary rule body. */
  private fromRecipe(body: unknown): unknown {
    if (typeof body !== 'object' || body === null || !('recipe' in body)) return body;
    const { recipe, ...rest } = body as { recipe: unknown } & Record<string, unknown>;
    const r = recipe as { key?: unknown; params?: unknown } | null;
    if (!r || typeof r.key !== 'string') throw new BadRequestException({ statusCode: 400, code: 'invalid_automation', message: 'recipe.key is required', path: 'recipe.key' });
    try {
      const built = buildFromRecipe(r.key, r.params, typeof rest.name === 'string' ? rest.name : undefined);
      return { ...built, ...rest };
    } catch (err) {
      throw this.toHttp(err);
    }
  }

  private parse(raw: unknown): RuleInput {
    try {
      return parseRuleInput(raw);
    } catch (err) {
      throw this.toHttp(err);
    }
  }

  private async validate(auth: AuthContext, boardId: string, input: RuleInput): Promise<{ config: RuleConfig; shape: Awaited<ReturnType<AutomationContextService['loadShape']>> }> {
    // A rule without its own time zone runs on the organisation's (Settings → Locale).
    if (input.timezone === undefined) input = { ...input, timezone: await this.settings.timezoneFor(auth.accountId) };
    try {
      return await this.context.validate(auth.accountId, boardId, input, auth);
    } catch (err) {
      throw this.toHttp(err);
    }
  }

  private toHttp(err: unknown): Error {
    if (err instanceof AutomationConfigError) {
      return new BadRequestException({ statusCode: 400, error: 'Bad Request', code: 'invalid_automation', message: err.message, path: err.path ?? null });
    }
    return err as Error;
  }

  /** Re-enabling a rule whose creator lost access hands its authority to the person enabling it. */
  private takeOverIfOrphaned(auth: AuthContext, rule: RuleRow): { createdByUserId?: string } {
    return rule.disabledReason === 'creator_lost_access' || !rule.createdByUserId ? { createdByUserId: auth.userId } : {};
  }

  /** Enabling must leave a rule that can actually run: its authority (after any takeover) must hold. */
  private async assertCanRun(auth: AuthContext, rule: RuleRow): Promise<void> {
    const owner = this.takeOverIfOrphaned(auth, rule).createdByUserId ?? rule.createdByUserId;
    const authority = await this.context.authority({ ...rule, createdByUserId: owner });
    if ('problem' in authority) {
      throw new BadRequestException({ statusCode: 400, error: 'Bad Request', code: 'automation_creator_lost_access', message: authority.problem });
    }
  }

  private async visibleRule(auth: AuthContext, id: string): Promise<RuleRow> {
    const [rule] = await this.db
      .select()
      .from(automationRules)
      .where(and(eq(automationRules.id, id), eq(automationRules.accountId, auth.accountId)))
      .limit(1);
    if (!rule) throw new NotFoundException('Automation not found');
    try {
      await this.ctx.visibleBoard(auth, rule.boardId);
    } catch {
      throw new NotFoundException('Automation not found');
    }
    return rule;
  }

  private async writableRule(auth: AuthContext, id: string): Promise<RuleRow> {
    const rule = await this.visibleRule(auth, id);
    await this.ctx.writableBoard(auth, rule.boardId);
    return rule;
  }

  private recordChange(tx: Parameters<Parameters<EventsService['transaction']>[0]>[0], auth: AuthContext, rule: RuleRow, change: 'created' | 'updated' | 'deleted' | 'enabled' | 'disabled') {
    return this.events.record(tx, auth, {
      type: 'automation.changed',
      boardId: rule.boardId,
      payload: { automationId: rule.id, change, enabled: rule.enabled, disabledReason: rule.disabledReason ?? null },
    });
  }

  private async present(rows: RuleRow[]): Promise<AutomationPayload[]> {
    const creatorIds = [...new Set(rows.map((r) => r.createdByUserId).filter((x): x is string => !!x))];
    const names = creatorIds.length ? await this.context.names(creatorIds) : {};
    const now = new Date();
    return rows.map((r) => {
      let nextRunAt: string | null = null;
      const schedule = r.triggerType === 'recurring' ? describeTrigger(r.trigger as TriggerSpec, EMPTY_SHAPE) : null;
      if (r.enabled && r.triggerType === 'recurring') {
        try {
          nextRunAt = nextRecurrence((r.trigger as TriggerOf<'recurring'>).config as RecurrenceConfig, r.timezone, now)?.toISOString() ?? null;
        } catch {
          nextRunAt = null;
        }
      }
      return {
        id: r.id,
        boardId: r.boardId,
        name: r.name,
        trigger: r.trigger as TriggerSpec,
        conditions: (r.conditions as ViewFilters | null) ?? null,
        actions: r.actions as ActionSpec[],
        timezone: r.timezone,
        recipeKey: r.recipeKey,
        enabled: r.enabled,
        disabledReason: r.disabledReason,
        disabledMessage: r.disabledMessage,
        createdBy: r.createdByUserId ? { userId: r.createdByUserId, fullName: names[r.createdByUserId] ?? '' } : null,
        createdAt: r.createdAt.toISOString(),
        updatedAt: r.updatedAt.toISOString(),
        lastRunAt: r.lastRunAt?.toISOString() ?? null,
        lastRunStatus: r.lastRunStatus,
        runCount: r.runCount,
        successCount: r.successCount,
        failureCount: r.failureCount,
        nextRunAt,
        schedule,
      };
    });
  }
}

function presentRun(r: typeof automationRuns.$inferSelect): RunPayload {
  return {
    id: r.id,
    automationId: r.ruleId,
    boardId: r.boardId,
    status: r.status,
    reason: r.reason,
    error: r.error,
    itemId: r.itemId,
    eventId: r.eventId,
    triggerKey: r.triggerKey,
    depth: r.depth,
    actions: r.results,
    startedAt: r.startedAt.toISOString(),
    finishedAt: r.finishedAt?.toISOString() ?? null,
  };
}

function clampLimit(raw: string | undefined): number {
  const n = Number(raw ?? 50);
  return Number.isInteger(n) && n > 0 ? Math.min(n, 200) : 50;
}

function parseBefore(raw: string | undefined): Date | undefined {
  if (!raw) return undefined;
  const d = new Date(raw);
  if (Number.isNaN(d.getTime())) throw new BadRequestException('before must be an ISO timestamp');
  return d;
}
