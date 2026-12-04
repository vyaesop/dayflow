import { HttpException } from '@nestjs/common';
import { z } from 'zod';
import { isReadOnlyColumnType, normalizeColumnValue, type ColumnSettings } from '../boards/column-values';
import { validateViewConfig, type QueryColumn, type ViewFilters } from '../boards/view-query';
import { isHhMm, isValidTimeZone, type RecurrenceConfig } from './automation-time';
import { placeholdersIn } from './automation-template';

/**
 * Automation rule configuration: the zod shapes, and validation against the
 * board the rule lives on (columns, labels, groups, members). Pure — the
 * service loads a `BoardShape` and calls `validateRuleConfig`, both when a
 * rule is saved (errors answer 400) and before every run (errors disable the
 * rule), so a rule can never act on a column, label or group that is gone.
 */

export const TRIGGER_TYPES = [
  'item_created',
  'column_changed',
  'status_changed',
  'item_moved_to_group',
  'person_assigned',
  'subitem_created',
  'update_posted',
  'date_arrives',
  'recurring',
  'item_archived',
  'file_version_added',
  // Approval columns (modules/approvals).
  'approval_approved',
  'approval_rejected',
  'approval_step_reached',
] as const;
export type TriggerType = (typeof TRIGGER_TYPES)[number];

export const ACTION_TYPES = [
  'notify',
  'set_column',
  'clear_column',
  'assign_creator',
  'move_to_group',
  'move_to_board',
  'duplicate_item',
  'create_item',
  'create_subitem',
  'archive_item',
  'delete_item',
  'create_update',
  'submit_for_approval',
] as const;
export type ActionType = (typeof ACTION_TYPES)[number];

/** Triggers that fire without an item (actions then need a preceding create_item). */
export const ITEMLESS_TRIGGERS: ReadonlySet<TriggerType> = new Set(['recurring']);
/** Triggers driven by the clock rather than a person — there is no "person who triggered". */
export const SCHEDULED_TRIGGERS: ReadonlySet<TriggerType> = new Set(['recurring', 'date_arrives']);
/** Actions after which the item is gone from the board, so nothing may follow them. */
export const TERMINAL_ACTIONS: ReadonlySet<ActionType> = new Set(['move_to_board', 'archive_item', 'delete_item']);
/** Actions that operate on "the item". */
export const ITEM_ACTIONS: ReadonlySet<ActionType> = new Set([
  'set_column',
  'clear_column',
  'assign_creator',
  'move_to_group',
  'move_to_board',
  'duplicate_item',
  'create_subitem',
  'archive_item',
  'delete_item',
  'create_update',
  'submit_for_approval',
]);
/** An archived item can only be talked about, trashed, or followed by a new item. */
const ARCHIVED_ITEM_ACTIONS: ReadonlySet<ActionType> = new Set(['notify', 'create_item', 'delete_item']);

export const MAX_ACTIONS = 10;
const MAX_TEMPLATE = 2_000;

// ------------------------------------------------------------------ shapes

const id = z.string().min(1).max(100);
const template = z.string().trim().min(1).max(MAX_TEMPLATE);
const hhmm = z.string().refine(isHhMm, 'must be a time formatted HH:MM');

const triggerSchema = z.discriminatedUnion('type', [
  z.object({ type: z.literal('item_created'), config: z.object({}).strict().default({}) }),
  z.object({
    type: z.literal('column_changed'),
    config: z.object({ columnId: id, value: z.unknown().optional() }).strict(),
  }),
  z.object({
    type: z.literal('status_changed'),
    config: z.object({ columnId: id, fromLabelId: id.optional(), toLabelId: id.optional() }).strict(),
  }),
  z.object({ type: z.literal('item_moved_to_group'), config: z.object({ groupId: id.optional() }).strict().default({}) }),
  z.object({
    type: z.literal('person_assigned'),
    config: z.object({ columnId: id, userId: z.string().uuid().optional() }).strict(),
  }),
  z.object({ type: z.literal('subitem_created'), config: z.object({}).strict().default({}) }),
  z.object({ type: z.literal('update_posted'), config: z.object({}).strict().default({}) }),
  z.object({
    type: z.literal('date_arrives'),
    config: z.object({ columnId: id, offsetDays: z.number().int().min(-365).max(365).default(0), time: hhmm.optional() }).strict(),
  }),
  z.object({
    type: z.literal('recurring'),
    config: z
      .object({
        frequency: z.enum(['daily', 'weekly', 'monthly', 'quarterly']),
        time: hhmm,
        weekdays: z.array(z.number().int().min(0).max(6)).min(1).max(7).optional(),
        dayOfMonth: z.number().int().min(1).max(31).optional(),
        /** Quarterly: day of the quarter (1 = its first day). */
        dayOfQuarter: z.number().int().min(1).max(92).optional(),
        /** Monthly/quarterly: run on the last day of each month/quarter. */
        lastDay: z.boolean().optional(),
        /** Monthly/quarterly: Gregorian (default), Ethiopian months/quarters, or EFY quarters. */
        calendar: z.enum(['gregorian', 'ethiopian', 'efy']).optional(),
      })
      .strict(),
  }),
  z.object({ type: z.literal('item_archived'), config: z.object({}).strict().default({}) }),
  // A new version of a file on the item (uploaded or restored); optionally only in one Files column.
  z.object({ type: z.literal('file_version_added'), config: z.object({ columnId: id.optional() }).strict().default({}) }),
  z.object({ type: z.literal('approval_approved'), config: z.object({ columnId: id }).strict() }),
  z.object({ type: z.literal('approval_rejected'), config: z.object({ columnId: id }).strict() }),
  z.object({
    type: z.literal('approval_step_reached'),
    /** `step`: 0-based step index; omitted = any step. */
    config: z.object({ columnId: id, step: z.number().int().min(0).max(99).optional() }).strict(),
  }),
]);

const dynamicSchema = z.discriminatedUnion('kind', [
  z.object({ kind: z.literal('today'), offsetDays: z.number().int().min(-3650).max(3650).default(0) }).strict(),
  z.object({ kind: z.literal('trigger_user') }).strict(),
  z.object({ kind: z.literal('item_creator') }).strict(),
]);

const valuesSchema = z.record(id, z.unknown()).refine((v) => Object.keys(v).length <= 30, 'at most 30 values');

const actionSchema = z.discriminatedUnion('type', [
  z
    .object({
      type: z.literal('notify'),
      recipients: z
        .object({
          userIds: z.array(z.string().uuid()).max(50).optional(),
          peopleColumnIds: z.array(id).max(10).optional(),
          itemCreator: z.boolean().optional(),
          triggerUser: z.boolean().optional(),
        })
        .strict(),
      message: template,
    })
    .strict(),
  z
    .object({
      type: z.literal('set_column'),
      columnId: id,
      value: z.unknown().optional(),
      dynamic: dynamicSchema.optional(),
      /** People columns: replace the assignees (default) or add to them. */
      mode: z.enum(['replace', 'add']).optional(),
    })
    .strict(),
  z.object({ type: z.literal('clear_column'), columnId: id }).strict(),
  z.object({ type: z.literal('assign_creator'), columnId: id }).strict(),
  z.object({ type: z.literal('move_to_group'), groupId: id }).strict(),
  z.object({ type: z.literal('move_to_board'), boardId: z.string().uuid(), groupId: id }).strict(),
  z.object({ type: z.literal('duplicate_item') }).strict(),
  z
    .object({ type: z.literal('create_item'), groupId: id, name: template.refine((s) => s.length <= 500), values: valuesSchema.optional() })
    .strict(),
  z.object({ type: z.literal('create_subitem'), name: template.refine((s) => s.length <= 500), values: valuesSchema.optional() }).strict(),
  z.object({ type: z.literal('archive_item') }).strict(),
  z.object({ type: z.literal('delete_item') }).strict(),
  z.object({ type: z.literal('create_update'), body: template }).strict(),
  z.object({ type: z.literal('submit_for_approval'), columnId: id }).strict(),
]);

const conditionsSchema = z
  .object({
    conjunction: z.enum(['and', 'or']).default('and'),
    rules: z.array(z.object({ id: z.string().min(1), field: z.string().min(1), operator: z.string().min(1), value: z.unknown().optional() })).max(20),
  })
  .strict();

export const ruleInputSchema = z
  .object({
    name: z.string().trim().min(1).max(200).optional(),
    trigger: triggerSchema,
    conditions: conditionsSchema.nullish(),
    actions: z.array(actionSchema).min(1).max(MAX_ACTIONS),
    timezone: z.string().optional(),
    enabled: z.boolean().optional(),
    recipeKey: z.string().max(80).optional(),
  })
  .strict();

export type TriggerSpec = z.infer<typeof triggerSchema>;
export type ActionSpec = z.infer<typeof actionSchema>;
export type DynamicValue = z.infer<typeof dynamicSchema>;
export type RuleInput = z.infer<typeof ruleInputSchema>;
/** The JSON a client (or a recipe) sends, before defaults are applied. */
export type RuleInputRaw = z.input<typeof ruleInputSchema>;

export type TriggerOf<T extends TriggerType> = Extract<TriggerSpec, { type: T }>;
export type ActionOf<T extends ActionType> = Extract<ActionSpec, { type: T }>;

/** A rule after validation: what is stored. */
export interface RuleConfig {
  trigger: TriggerSpec;
  conditions: ViewFilters | null;
  actions: ActionSpec[];
  timezone: string;
}

// ------------------------------------------------------------- board shape

export interface ShapeColumn extends QueryColumn {
  scope: 'items' | 'subitems';
}

/** Everything validation needs to know about the rule's board and account. */
export interface BoardShape {
  boardId: string;
  columns: ShapeColumn[];
  groups: Array<{ id: string; title: string }>;
  /** Active account members (the only valid notification recipients and assignees). */
  memberIds: ReadonlySet<string>;
  /** Other live boards of the account the move-to-board action may target, with their groups. */
  boards: ReadonlyMap<string, { name: string; groupIds: string[] }>;
}

/** A configuration problem, reported as 400 on save or as the reason a rule was disabled. */
export class AutomationConfigError extends Error {
  constructor(
    message: string,
    readonly path?: string,
  ) {
    super(message);
  }
}

function fail(message: string, path?: string): never {
  throw new AutomationConfigError(path ? `${path}: ${message}` : message, path);
}

function zodMessage(error: z.ZodError): string {
  const issue = error.issues[0];
  const path = issue.path.length ? `${issue.path.join('.')}: ` : '';
  return `${path}${issue.message}`;
}

/** Parses untrusted JSON into the rule input shape (structure only). */
export function parseRuleInput(raw: unknown): RuleInput {
  const parsed = ruleInputSchema.safeParse(raw);
  if (!parsed.success) fail(zodMessage(parsed.error));
  return parsed.data;
}

/** Parses a stored trigger/actions pair (used at run time and for revalidation). */
export function parseStoredRule(stored: { trigger: unknown; conditions: unknown; actions: unknown; timezone: string }): RuleInput {
  return parseRuleInput({
    trigger: stored.trigger,
    conditions: stored.conditions ?? null,
    actions: stored.actions,
    timezone: stored.timezone,
  });
}

function columnIn(shape: BoardShape, columnId: string, path: string, scope: 'items' | 'subitems' = 'items'): ShapeColumn {
  const column = shape.columns.find((c) => c.id === columnId);
  if (!column) fail(`unknown column "${columnId}"`, path);
  if (column.scope !== scope) fail(`column "${column.title}" belongs to the board's ${column.scope}, not its ${scope}`, path);
  return column;
}

function requireType(column: ShapeColumn, types: string[], path: string): void {
  if (!types.includes(column.type)) fail(`column "${column.title}" must be a ${types.join(' or ')} column`, path);
}

function labelsOf(column: ShapeColumn): string[] {
  return ((column.settings as ColumnSettings | null)?.labels ?? []).map((l) => l.id);
}

function requireLabel(column: ShapeColumn, labelId: string, path: string): void {
  if (!labelsOf(column).includes(labelId)) fail(`unknown label "${labelId}" on column "${column.title}"`, path);
}

function requireGroup(shape: BoardShape, groupId: string, path: string): void {
  if (!shape.groups.some((g) => g.id === groupId)) fail(`unknown group "${groupId}"`, path);
}

function requireMembers(shape: BoardShape, ids: string[], path: string): void {
  const stranger = ids.find((u) => !shape.memberIds.has(u));
  if (stranger) fail(`"${stranger}" is not an active member of this account`, path);
}

/** Normalises a literal cell value through the column-type registry. */
function literalValue(
  shape: BoardShape,
  column: ShapeColumn,
  raw: unknown,
  path: string,
  allowNull: boolean,
): Record<string, unknown> | null {
  if (isReadOnlyColumnType(column.type) || column.type === 'files') fail(`column "${column.title}" cannot be set by an automation`, path);
  let value: Record<string, unknown> | null;
  try {
    value = normalizeColumnValue(column.type, (column.settings ?? {}) as ColumnSettings, raw);
  } catch (err) {
    fail(err instanceof HttpException || err instanceof Error ? err.message : String(err), path);
  }
  if (value === null && !allowNull) fail('a value is required (use clear_column to empty a cell)', path);
  if (value && (column.type === 'people' || column.type === 'vote')) requireMembers(shape, value.userIds as string[], path);
  return value;
}

function validateTemplate(text: string, shape: BoardShape, path: string): void {
  for (const ph of placeholdersIn(text)) {
    if (ph.kind === 'column' && !shape.columns.some((c) => c.id === ph.columnId)) fail(`unknown column "${ph.columnId}" in template`, path);
  }
}

function validateValues(
  values: Record<string, unknown> | undefined,
  shape: BoardShape,
  scope: 'items' | 'subitems',
  path: string,
): Record<string, Record<string, unknown>> | undefined {
  if (!values) return undefined;
  const out: Record<string, Record<string, unknown>> = {};
  for (const [columnId, raw] of Object.entries(values)) {
    const column = columnIn(shape, columnId, `${path}.values.${columnId}`, scope);
    const value = literalValue(shape, column, raw, `${path}.values.${columnId}`, true);
    if (value) out[columnId] = value;
  }
  return out;
}

function validateTrigger(trigger: TriggerSpec, shape: BoardShape): TriggerSpec {
  const path = 'trigger';
  switch (trigger.type) {
    case 'column_changed': {
      const column = columnIn(shape, trigger.config.columnId, `${path}.columnId`);
      if (isReadOnlyColumnType(column.type)) fail(`column "${column.title}" never changes by itself`, `${path}.columnId`);
      if (trigger.config.value === undefined) return { type: trigger.type, config: { columnId: column.id } };
      const value = literalValue(shape, column, trigger.config.value, `${path}.value`, true);
      return { type: trigger.type, config: { columnId: column.id, value } };
    }
    case 'status_changed': {
      const column = columnIn(shape, trigger.config.columnId, `${path}.columnId`);
      requireType(column, ['status'], `${path}.columnId`);
      if (trigger.config.fromLabelId) requireLabel(column, trigger.config.fromLabelId, `${path}.fromLabelId`);
      if (trigger.config.toLabelId) requireLabel(column, trigger.config.toLabelId, `${path}.toLabelId`);
      return trigger;
    }
    case 'item_moved_to_group':
      if (trigger.config.groupId) requireGroup(shape, trigger.config.groupId, `${path}.groupId`);
      return trigger;
    case 'person_assigned': {
      const column = columnIn(shape, trigger.config.columnId, `${path}.columnId`);
      requireType(column, ['people'], `${path}.columnId`);
      if (trigger.config.userId) requireMembers(shape, [trigger.config.userId], `${path}.userId`);
      return trigger;
    }
    case 'date_arrives': {
      const column = columnIn(shape, trigger.config.columnId, `${path}.columnId`);
      requireType(column, ['date'], `${path}.columnId`);
      return trigger;
    }
    case 'file_version_added': {
      if (!trigger.config.columnId) return trigger;
      const column = columnIn(shape, trigger.config.columnId, `${path}.columnId`);
      requireType(column, ['files'], `${path}.columnId`);
      return trigger;
    }
    case 'approval_approved':
    case 'approval_rejected':
      requireType(columnIn(shape, trigger.config.columnId, `${path}.columnId`), ['approval'], `${path}.columnId`);
      return trigger;
    case 'approval_step_reached': {
      const column = columnIn(shape, trigger.config.columnId, `${path}.columnId`);
      requireType(column, ['approval'], `${path}.columnId`);
      const steps = ((column.settings as { steps?: unknown[] } | null)?.steps ?? []).length;
      if (trigger.config.step !== undefined && trigger.config.step >= steps) fail(`column "${column.title}" has no step ${trigger.config.step + 1}`, `${path}.step`);
      return trigger;
    }
    case 'recurring': {
      const c = trigger.config;
      if (c.frequency === 'weekly' && !c.weekdays?.length) fail('a weekly schedule needs at least one weekday', `${path}.weekdays`);
      const calendar = c.calendar ?? 'gregorian';
      if (c.frequency === 'monthly') {
        if (!c.lastDay && !c.dayOfMonth) fail('a monthly schedule needs dayOfMonth (or lastDay)', `${path}.dayOfMonth`);
        if (calendar === 'efy') fail('EFY months are Ethiopian months: use calendar "ethiopian" for a monthly schedule', `${path}.calendar`);
        if (calendar === 'ethiopian' && !c.lastDay && c.dayOfMonth! > 30) {
          fail('Ethiopian months have 30 days (Pagume 5 or 6): dayOfMonth must be 1–30, or use lastDay', `${path}.dayOfMonth`);
        }
      }
      if (c.frequency === 'quarterly' && !c.lastDay && !c.dayOfQuarter) fail('a quarterly schedule needs dayOfQuarter (or lastDay)', `${path}.dayOfQuarter`);
      if ((c.frequency === 'daily' || c.frequency === 'weekly') && (c.calendar || c.lastDay)) {
        fail('calendar and lastDay apply to monthly and quarterly schedules only', `${path}.calendar`);
      }
      const config: RecurrenceConfig = { frequency: c.frequency, time: c.time };
      if (c.frequency === 'weekly') config.weekdays = [...new Set(c.weekdays)].sort();
      if (c.frequency === 'monthly' || c.frequency === 'quarterly') {
        if (c.lastDay) config.lastDay = true;
        else if (c.frequency === 'monthly') config.dayOfMonth = c.dayOfMonth;
        else config.dayOfQuarter = c.dayOfQuarter;
        // Gregorian stays implicit so existing rules keep their stored shape.
        if (calendar !== 'gregorian') config.calendar = calendar;
      }
      return { type: 'recurring', config };
    }
    default:
      return trigger;
  }
}

function validateAction(action: ActionSpec, index: number, trigger: TriggerSpec, shape: BoardShape): ActionSpec {
  const path = `actions.${index}`;
  const scheduled = SCHEDULED_TRIGGERS.has(trigger.type);
  // Actions act on the triggering item: a subitem when the trigger is "subitem created".
  const itemScope = trigger.type === 'subitem_created' ? 'subitems' : 'items';
  switch (action.type) {
    case 'notify': {
      const r = action.recipients;
      if (r.userIds?.length) requireMembers(shape, r.userIds, `${path}.recipients.userIds`);
      for (const [i, columnId] of (r.peopleColumnIds ?? []).entries()) {
        requireType(columnIn(shape, columnId, `${path}.recipients.peopleColumnIds.${i}`, itemScope), ['people'], `${path}.recipients.peopleColumnIds.${i}`);
      }
      if (r.triggerUser && scheduled) fail('scheduled triggers have no "person who triggered"', `${path}.recipients.triggerUser`);
      if (!r.userIds?.length && !r.peopleColumnIds?.length && !r.itemCreator && !r.triggerUser) fail('choose at least one recipient', `${path}.recipients`);
      validateTemplate(action.message, shape, `${path}.message`);
      return {
        type: 'notify',
        recipients: {
          ...(r.userIds?.length ? { userIds: [...new Set(r.userIds)] } : {}),
          ...(r.peopleColumnIds?.length ? { peopleColumnIds: [...new Set(r.peopleColumnIds)] } : {}),
          ...(r.itemCreator ? { itemCreator: true } : {}),
          ...(r.triggerUser ? { triggerUser: true } : {}),
        },
        message: action.message,
      };
    }
    case 'set_column': {
      const column = columnIn(shape, action.columnId, `${path}.columnId`, itemScope);
      if (action.dynamic && action.value !== undefined) fail('give either value or dynamic, not both', path);
      if (action.dynamic) {
        const kind = action.dynamic.kind;
        if (kind === 'today') requireType(column, ['date'], `${path}.columnId`);
        else requireType(column, ['people'], `${path}.columnId`);
        if (kind === 'trigger_user' && scheduled) fail('scheduled triggers have no "person who triggered"', `${path}.dynamic`);
        return { type: 'set_column', columnId: column.id, dynamic: action.dynamic, ...(action.mode ? { mode: action.mode } : {}) };
      }
      if (action.value === undefined) fail('value or dynamic is required', path);
      const value = literalValue(shape, column, action.value, `${path}.value`, false);
      if (action.mode && column.type !== 'people') fail('mode only applies to people columns', `${path}.mode`);
      return { type: 'set_column', columnId: column.id, value, ...(action.mode ? { mode: action.mode } : {}) };
    }
    case 'clear_column': {
      const column = columnIn(shape, action.columnId, `${path}.columnId`, itemScope);
      if (isReadOnlyColumnType(column.type)) fail(`column "${column.title}" cannot be cleared`, `${path}.columnId`);
      return action;
    }
    case 'assign_creator':
      requireType(columnIn(shape, action.columnId, `${path}.columnId`, itemScope), ['people'], `${path}.columnId`);
      return action;
    case 'move_to_group':
      if (itemScope === 'subitems') fail('subitems move with their parent', path);
      requireGroup(shape, action.groupId, `${path}.groupId`);
      return action;
    case 'move_to_board': {
      if (itemScope === 'subitems') fail('subitems move with their parent', path);
      if (action.boardId === shape.boardId) fail('the item is already on this board — use move_to_group', `${path}.boardId`);
      const target = shape.boards.get(action.boardId);
      if (!target) fail('unknown or inaccessible board', `${path}.boardId`);
      if (!target.groupIds.includes(action.groupId)) fail(`unknown group "${action.groupId}" on "${target.name}"`, `${path}.groupId`);
      return action;
    }
    case 'create_item': {
      requireGroup(shape, action.groupId, `${path}.groupId`);
      validateTemplate(action.name, shape, `${path}.name`);
      const values = validateValues(action.values, shape, 'items', path);
      return { type: 'create_item', groupId: action.groupId, name: action.name, ...(values && Object.keys(values).length ? { values } : {}) };
    }
    case 'create_subitem': {
      if (itemScope === 'subitems') fail('subitems cannot have subitems', path);
      validateTemplate(action.name, shape, `${path}.name`);
      const values = validateValues(action.values, shape, 'subitems', path);
      return { type: 'create_subitem', name: action.name, ...(values && Object.keys(values).length ? { values } : {}) };
    }
    case 'create_update':
      validateTemplate(action.body, shape, `${path}.body`);
      return action;
    case 'submit_for_approval':
      requireType(columnIn(shape, action.columnId, `${path}.columnId`, itemScope), ['approval'], `${path}.columnId`);
      return action;
    default:
      return action;
  }
}

/**
 * Validates a parsed rule against the board and returns the canonical
 * config to store. Throws `AutomationConfigError` with a path-prefixed
 * message on the first problem.
 */
export function validateRuleConfig(input: Pick<RuleInput, 'trigger' | 'conditions' | 'actions' | 'timezone'>, shape: BoardShape): RuleConfig {
  const timezone = input.timezone ?? 'UTC';
  if (!isValidTimeZone(timezone)) fail(`unknown time zone "${timezone}"`, 'timezone');

  const trigger = validateTrigger(input.trigger, shape);

  let conditions: ViewFilters | null = null;
  if (input.conditions && input.conditions.rules.length) {
    if (ITEMLESS_TRIGGERS.has(trigger.type)) fail('scheduled rules without an item cannot have conditions', 'conditions');
    try {
      conditions =
        validateViewConfig({ filters: input.conditions }, shape.columns, shape.groups.map((g) => g.id)).filters ?? null;
    } catch (err) {
      fail(err instanceof Error ? err.message.replace(/^Filter/, 'Condition') : String(err), 'conditions');
    }
  }

  const actions: ActionSpec[] = [];
  // Item-less rules get an item once they create one.
  let hasItem = !ITEMLESS_TRIGGERS.has(trigger.type);
  for (const [index, raw] of input.actions.entries()) {
    const path = `actions.${index}`;
    if (actions.length && TERMINAL_ACTIONS.has(actions[actions.length - 1].type)) {
      fail(`nothing can follow "${actions[actions.length - 1].type}" — the item has left the board`, path);
    }
    if (ITEM_ACTIONS.has(raw.type) && !hasItem) fail(`"${raw.type}" needs an item — add a create_item action before it`, path);
    if (trigger.type === 'item_archived' && !ARCHIVED_ITEM_ACTIONS.has(raw.type)) {
      fail(`"${raw.type}" cannot act on an archived item`, path);
    }
    if (!hasItem && raw.type === 'notify') {
      const r = raw.recipients;
      if (r.peopleColumnIds?.length || r.itemCreator) fail('there is no item to take recipients from yet', `${path}.recipients`);
    }
    actions.push(validateAction(raw, index, trigger, shape));
    if (raw.type === 'create_item') hasItem = true;
  }

  return { trigger, conditions, actions, timezone };
}
