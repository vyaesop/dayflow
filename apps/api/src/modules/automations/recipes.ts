import { z } from 'zod';
import { AutomationConfigError, type RuleInputRaw } from './automation-config';

/**
 * The recipe catalog: the most common monday automations as fill-in-the-blank
 * sentences. The UI renders `sentence`, replacing each `{field}` with a picker
 * for `fields[field]`, and posts `{ recipe: { key, params } }` to create a
 * rule; `buildFromRecipe` turns the answers into an ordinary rule (validated
 * against the board like any other).
 */

export type RecipeFieldType =
  /** A column id of one of `columnTypes`. */
  | 'column'
  /** A label id of the status column chosen in `dependsOn`. */
  | 'status_label'
  /** A group id of this board. */
  | 'group'
  /** `{ boardId, groupId }` on another board. */
  | 'board_group'
  /** Account member ids. */
  | 'users'
  /** Free text; may use template placeholders. */
  | 'text'
  /** Whole number of days. */
  | 'days'
  /** `HH:MM`. */
  | 'time'
  /** `daily` | `weekly` | `monthly` | `quarterly`. */
  | 'frequency'
  /** Weekday numbers, 0 = Sunday. */
  | 'weekdays'
  /** 1..31 (1..30 for Ethiopian months). */
  | 'day_of_month';

export interface RecipeField {
  key: string;
  type: RecipeFieldType;
  /** What the blank reads as before it is filled, e.g. "status", "someone". */
  placeholder: string;
  columnTypes?: string[];
  dependsOn?: string;
  optional?: boolean;
  default?: unknown;
}

export interface Recipe {
  key: string;
  category: 'status' | 'items' | 'dates' | 'recurring' | 'notifications' | 'assignments';
  sentence: string;
  fields: RecipeField[];
}

type Params = Record<string, unknown>;

interface RecipeDef extends Recipe {
  build: (p: Params) => Omit<RuleInputRaw, 'recipeKey'>;
}

const statusField: RecipeField = { key: 'status', type: 'column', columnTypes: ['status'], placeholder: 'status' };
const labelField = (key = 'label', placeholder = 'something'): RecipeField => ({ key, type: 'status_label', dependsOn: 'status', placeholder });
const peopleField: RecipeField = { key: 'people', type: 'users', placeholder: 'someone' };
const peopleColumnField: RecipeField = { key: 'peopleColumn', type: 'column', columnTypes: ['people'], placeholder: 'person' };
const dateField: RecipeField = { key: 'date', type: 'column', columnTypes: ['date'], placeholder: 'date' };
const groupField: RecipeField = { key: 'group', type: 'group', placeholder: 'group' };
const messageField = (fallback: string): RecipeField => ({ key: 'message', type: 'text', placeholder: 'message', optional: true, default: fallback });

const str = (p: Params, key: string): string => {
  const v = p[key];
  if (typeof v !== 'string' || !v) throw new AutomationConfigError(`recipe parameter "${key}" is required`, `recipe.params.${key}`);
  return v;
};
const strOr = (p: Params, key: string, fallback: string): string => (typeof p[key] === 'string' && p[key] ? (p[key] as string) : fallback);
const users = (p: Params, key: string): string[] => {
  const v = p[key];
  if (!Array.isArray(v) || !v.length || !v.every((x) => typeof x === 'string')) {
    throw new AutomationConfigError(`recipe parameter "${key}" must be a list of user ids`, `recipe.params.${key}`);
  }
  return v as string[];
};
const int = (p: Params, key: string, fallback?: number): number => {
  const v = p[key] ?? fallback;
  if (typeof v !== 'number' || !Number.isInteger(v)) throw new AutomationConfigError(`recipe parameter "${key}" must be a whole number`, `recipe.params.${key}`);
  return v;
};

/**
 * Monthly/quarterly options of a recurring recipe: `dayOfMonth` /
 * `dayOfQuarter`, or `lastDay: true`, and `calendar`
 * (`gregorian` | `ethiopian` | `efy`).
 */
const scheduleParams = (p: Params, frequency: string): Record<string, unknown> => {
  if (frequency === 'weekly') return { weekdays: (p.weekdays as number[]) ?? [1] };
  if (frequency !== 'monthly' && frequency !== 'quarterly') return {};
  const calendar = typeof p.calendar === 'string' && p.calendar !== 'gregorian' ? { calendar: p.calendar } : {};
  if (p.lastDay === true) return { lastDay: true, ...calendar };
  return frequency === 'monthly' ? { dayOfMonth: int(p, 'dayOfMonth', 1), ...calendar } : { dayOfQuarter: int(p, 'dayOfQuarter', 1), ...calendar };
};

const notify = (userIds: string[], message: string) => ({ type: 'notify' as const, recipients: { userIds }, message });
const notifyColumn = (columnId: string, message: string) => ({ type: 'notify' as const, recipients: { peopleColumnIds: [columnId] }, message });
const statusTo = (p: Params) => ({ type: 'status_changed' as const, config: { columnId: str(p, 'status'), toLabelId: str(p, 'label') } });
const setStatus = (p: Params, labelKey = 'label') => ({
  type: 'set_column' as const,
  columnId: str(p, 'status'),
  value: { labelId: str(p, labelKey) },
});

const DEFS: RecipeDef[] = [
  {
    key: 'status_change_notify',
    category: 'notifications',
    sentence: 'When {status} changes to {label}, notify {people}',
    fields: [statusField, labelField(), peopleField, messageField('“{item.name}” changed to {column:<status>} on {board.name}')],
    build: (p) => ({
      trigger: statusTo(p),
      actions: [notify(users(p, 'people'), strOr(p, 'message', `“{item.name}” changed to {column:${str(p, 'status')}} on {board.name}`))],
    }),
  },
  {
    key: 'status_change_move_group',
    category: 'status',
    sentence: 'When {status} changes to {label}, move item to {group}',
    fields: [statusField, labelField(), groupField],
    build: (p) => ({ trigger: statusTo(p), actions: [{ type: 'move_to_group', groupId: str(p, 'group') }] }),
  },
  {
    key: 'status_change_notify_and_move',
    category: 'status',
    sentence: 'When {status} changes to {label}, notify {people} and move item to {group}',
    fields: [statusField, labelField(), peopleField, groupField, messageField('“{item.name}” is {column:<status>}')],
    build: (p) => ({
      trigger: statusTo(p),
      actions: [
        notify(users(p, 'people'), strOr(p, 'message', `“{item.name}” is {column:${str(p, 'status')}}`)),
        { type: 'move_to_group', groupId: str(p, 'group') },
      ],
    }),
  },
  {
    key: 'status_change_archive',
    category: 'status',
    sentence: 'When {status} changes to {label}, archive item',
    fields: [statusField, labelField()],
    build: (p) => ({ trigger: statusTo(p), actions: [{ type: 'archive_item' }] }),
  },
  {
    key: 'status_change_move_board',
    category: 'status',
    sentence: 'When {status} changes to {label}, move item to {target}',
    fields: [statusField, labelField(), { key: 'target', type: 'board_group', placeholder: 'board' }],
    build: (p) => {
      const target = z.object({ boardId: z.string(), groupId: z.string() }).safeParse(p.target);
      if (!target.success) throw new AutomationConfigError('recipe parameter "target" must be { boardId, groupId }', 'recipe.params.target');
      return { trigger: statusTo(p), actions: [{ type: 'move_to_board', boardId: target.data.boardId, groupId: target.data.groupId }] };
    },
  },
  {
    key: 'status_from_to_notify',
    category: 'notifications',
    sentence: 'When {status} changes from {from} to {to}, notify {people}',
    fields: [statusField, labelField('from', 'something'), labelField('to', 'something else'), peopleField, messageField('“{item.name}” moved to {column:<status>}')],
    build: (p) => ({
      trigger: { type: 'status_changed', config: { columnId: str(p, 'status'), fromLabelId: str(p, 'from'), toLabelId: str(p, 'to') } },
      actions: [notify(users(p, 'people'), strOr(p, 'message', `“{item.name}” moved to {column:${str(p, 'status')}}`))],
    }),
  },
  {
    key: 'status_change_create_item',
    category: 'items',
    sentence: 'When {status} changes to {label}, create an item in {group}',
    fields: [statusField, labelField(), groupField, { key: 'name', type: 'text', placeholder: 'name', optional: true, default: 'Follow up: {item.name}' }],
    build: (p) => ({
      trigger: statusTo(p),
      actions: [{ type: 'create_item', groupId: str(p, 'group'), name: strOr(p, 'name', 'Follow up: {item.name}') }],
    }),
  },
  {
    key: 'status_change_duplicate',
    category: 'items',
    sentence: 'When {status} changes to {label}, duplicate the item',
    fields: [statusField, labelField()],
    build: (p) => ({ trigger: statusTo(p), actions: [{ type: 'duplicate_item' }] }),
  },
  {
    key: 'item_created_assign_creator',
    category: 'assignments',
    sentence: 'When an item is created, assign creator as {peopleColumn}',
    fields: [peopleColumnField],
    build: (p) => ({ trigger: { type: 'item_created', config: {} }, actions: [{ type: 'assign_creator', columnId: str(p, 'peopleColumn') }] }),
  },
  {
    key: 'item_created_notify',
    category: 'notifications',
    sentence: 'When an item is created, notify {people}',
    fields: [peopleField, messageField('New item “{item.name}” on {board.name}')],
    build: (p) => ({
      trigger: { type: 'item_created', config: {} },
      actions: [notify(users(p, 'people'), strOr(p, 'message', 'New item “{item.name}” on {board.name}'))],
    }),
  },
  {
    key: 'item_created_set_status',
    category: 'items',
    sentence: 'When an item is created, set {status} to {label}',
    fields: [statusField, labelField()],
    build: (p) => ({ trigger: { type: 'item_created', config: {} }, actions: [setStatus(p)] }),
  },
  {
    key: 'item_created_set_date',
    category: 'dates',
    sentence: 'When an item is created, set {date} to today plus {days} days',
    fields: [dateField, { key: 'days', type: 'days', placeholder: '0', optional: true, default: 0 }],
    build: (p) => ({
      trigger: { type: 'item_created', config: {} },
      actions: [{ type: 'set_column', columnId: str(p, 'date'), dynamic: { kind: 'today', offsetDays: int(p, 'days', 0) } }],
    }),
  },
  {
    key: 'person_assigned_notify',
    category: 'assignments',
    sentence: 'When a person is assigned in {peopleColumn}, notify them',
    fields: [peopleColumnField, messageField('You were assigned to “{item.name}” on {board.name}')],
    build: (p) => ({
      trigger: { type: 'person_assigned', config: { columnId: str(p, 'peopleColumn') } },
      actions: [notifyColumn(str(p, 'peopleColumn'), strOr(p, 'message', 'You were assigned to “{item.name}” on {board.name}'))],
    }),
  },
  {
    key: 'date_arrives_notify',
    category: 'dates',
    sentence: 'When {date} arrives, notify {peopleColumn}',
    fields: [dateField, peopleColumnField, { key: 'time', type: 'time', placeholder: '09:00', optional: true, default: '09:00' }, messageField('“{item.name}” is due today')],
    build: (p) => ({
      trigger: { type: 'date_arrives', config: { columnId: str(p, 'date'), offsetDays: 0, time: strOr(p, 'time', '09:00') } },
      actions: [notifyColumn(str(p, 'peopleColumn'), strOr(p, 'message', '“{item.name}” is due today'))],
    }),
  },
  {
    key: 'date_before_notify',
    category: 'dates',
    sentence: '{days} days before {date} at {time}, notify {peopleColumn}',
    fields: [
      { key: 'days', type: 'days', placeholder: '1', default: 1 },
      dateField,
      { key: 'time', type: 'time', placeholder: '09:00', optional: true, default: '09:00' },
      peopleColumnField,
      messageField('“{item.name}” is due {column:<date>}'),
    ],
    build: (p) => ({
      trigger: { type: 'date_arrives', config: { columnId: str(p, 'date'), offsetDays: -Math.abs(int(p, 'days', 1)), time: strOr(p, 'time', '09:00') } },
      actions: [notifyColumn(str(p, 'peopleColumn'), strOr(p, 'message', `“{item.name}” is due {column:${str(p, 'date')}}`))],
    }),
  },
  {
    key: 'date_passed_not_done_notify',
    category: 'dates',
    sentence: 'When {date} has passed and {status} is not {label}, notify {peopleColumn}',
    fields: [dateField, statusField, labelField('label', 'Done'), peopleColumnField, messageField('“{item.name}” is overdue')],
    build: (p) => ({
      trigger: { type: 'date_arrives', config: { columnId: str(p, 'date'), offsetDays: 1, time: '09:00' } },
      conditions: { conjunction: 'and', rules: [{ id: 'not-done', field: str(p, 'status'), operator: 'is_none_of', value: [str(p, 'label')] }] },
      actions: [notifyColumn(str(p, 'peopleColumn'), strOr(p, 'message', '“{item.name}” is overdue'))],
    }),
  },
  {
    key: 'date_arrives_set_status',
    category: 'dates',
    sentence: 'When {date} arrives, set {status} to {label}',
    fields: [dateField, statusField, labelField()],
    build: (p) => ({
      trigger: { type: 'date_arrives', config: { columnId: str(p, 'date'), offsetDays: 0 } },
      actions: [setStatus(p)],
    }),
  },
  {
    key: 'recurring_create_item',
    category: 'recurring',
    sentence: 'Every {frequency} at {time}, create an item in {group} named {name}',
    fields: [
      { key: 'frequency', type: 'frequency', placeholder: 'day', default: 'daily' },
      { key: 'weekdays', type: 'weekdays', placeholder: 'Monday', optional: true },
      { key: 'dayOfMonth', type: 'day_of_month', placeholder: '1', optional: true },
      { key: 'time', type: 'time', placeholder: '09:00', default: '09:00' },
      groupField,
      { key: 'name', type: 'text', placeholder: 'name' },
    ],
    build: (p) => {
      const frequency = strOr(p, 'frequency', 'daily') as 'daily' | 'weekly' | 'monthly' | 'quarterly';
      return {
        trigger: { type: 'recurring', config: { frequency, time: strOr(p, 'time', '09:00'), ...scheduleParams(p, frequency) } },
        actions: [{ type: 'create_item', groupId: str(p, 'group'), name: str(p, 'name') }],
      };
    },
  },
  {
    key: 'recurring_ec_month_create_item',
    category: 'recurring',
    sentence: 'On day {dayOfMonth} of every Ethiopian month at {time}, create an item in {group} named {name}',
    fields: [
      { key: 'dayOfMonth', type: 'day_of_month', placeholder: '1', default: 1 },
      { key: 'time', type: 'time', placeholder: '09:00', default: '09:00' },
      groupField,
      { key: 'name', type: 'text', placeholder: 'name' },
    ],
    build: (p) => ({
      trigger: { type: 'recurring', config: { frequency: 'monthly', calendar: 'ethiopian', time: strOr(p, 'time', '09:00'), dayOfMonth: int(p, 'dayOfMonth', 1) } },
      actions: [{ type: 'create_item', groupId: str(p, 'group'), name: str(p, 'name') }],
    }),
  },
  {
    key: 'efy_quarter_end_notify',
    category: 'recurring',
    sentence: 'On the last day of every EFY quarter at {time}, notify {people}',
    fields: [{ key: 'time', type: 'time', placeholder: '09:00', default: '09:00' }, peopleField, messageField('The EFY quarter ends today: quarterly reports are due')],
    build: (p) => ({
      trigger: { type: 'recurring', config: { frequency: 'quarterly', calendar: 'efy', lastDay: true, time: strOr(p, 'time', '09:00') } },
      actions: [notify(users(p, 'people'), strOr(p, 'message', 'The EFY quarter ends today: quarterly reports are due'))],
    }),
  },
  {
    key: 'moved_to_group_set_status',
    category: 'status',
    sentence: 'When an item is moved to {group}, set {status} to {label}',
    fields: [groupField, statusField, labelField()],
    build: (p) => ({ trigger: { type: 'item_moved_to_group', config: { groupId: str(p, 'group') } }, actions: [setStatus(p)] }),
  },
  {
    key: 'moved_to_group_notify',
    category: 'notifications',
    sentence: 'When an item is moved to {group}, notify {people}',
    fields: [groupField, peopleField, messageField('“{item.name}” moved to {group.name}')],
    build: (p) => ({
      trigger: { type: 'item_moved_to_group', config: { groupId: str(p, 'group') } },
      actions: [notify(users(p, 'people'), strOr(p, 'message', '“{item.name}” moved to {group.name}'))],
    }),
  },
  {
    key: 'subitem_created_notify',
    category: 'notifications',
    sentence: 'When a subitem is created, notify {people}',
    fields: [peopleField, messageField('New subitem “{item.name}” on {board.name}')],
    build: (p) => ({
      trigger: { type: 'subitem_created', config: {} },
      actions: [notify(users(p, 'people'), strOr(p, 'message', 'New subitem “{item.name}” on {board.name}'))],
    }),
  },
  {
    key: 'update_posted_notify',
    category: 'notifications',
    sentence: 'When an update is posted, notify {peopleColumn}',
    fields: [peopleColumnField, messageField('{user.name} on “{item.name}”: {update.text}')],
    build: (p) => ({
      trigger: { type: 'update_posted', config: {} },
      actions: [notifyColumn(str(p, 'peopleColumn'), strOr(p, 'message', '{user.name} on “{item.name}”: {update.text}'))],
    }),
  },
  {
    key: 'column_change_notify',
    category: 'notifications',
    sentence: 'When {column} changes, notify {people}',
    fields: [
      { key: 'column', type: 'column', columnTypes: ['status', 'people', 'date', 'text', 'number', 'checkbox', 'dropdown', 'tags', 'timeline', 'long_text', 'rating', 'link', 'email', 'phone', 'location'], placeholder: 'column' },
      peopleField,
      messageField('“{item.name}”: {column:<column>}'),
    ],
    build: (p) => ({
      trigger: { type: 'column_changed', config: { columnId: str(p, 'column') } },
      actions: [notify(users(p, 'people'), strOr(p, 'message', `“{item.name}”: {column:${str(p, 'column')}}`))],
    }),
  },
  {
    key: 'checkbox_checked_set_status',
    category: 'status',
    sentence: 'When {checkbox} is checked, set {status} to {label}',
    fields: [{ key: 'checkbox', type: 'column', columnTypes: ['checkbox'], placeholder: 'checkbox' }, statusField, labelField()],
    build: (p) => ({
      trigger: { type: 'column_changed', config: { columnId: str(p, 'checkbox'), value: { checked: true } } },
      actions: [setStatus(p)],
    }),
  },
  {
    key: 'item_archived_notify',
    category: 'notifications',
    sentence: 'When an item is archived, notify {people}',
    fields: [peopleField, messageField('“{item.name}” was archived on {board.name}')],
    build: (p) => ({
      trigger: { type: 'item_archived', config: {} },
      actions: [notify(users(p, 'people'), strOr(p, 'message', '“{item.name}” was archived on {board.name}'))],
    }),
  },
];

/** The public catalog (no builders). */
export const RECIPES: Recipe[] = DEFS.map(({ key, category, sentence, fields }) => ({ key, category, sentence, fields }));

/**
 * Builds a rule from a recipe and its parameters. Placeholders written as
 * `{column:<key>}` in a recipe default message are filled with the chosen
 * column. The result is validated against the board by the caller.
 */
export function buildFromRecipe(key: string, params: unknown, name?: string): RuleInputFromRecipe {
  const def = DEFS.find((d) => d.key === key);
  if (!def) throw new AutomationConfigError(`unknown recipe "${key}"`, 'recipe.key');
  const raw = (typeof params === 'object' && params !== null && !Array.isArray(params) ? params : {}) as Params;
  // Text answers may keep the default's `{column:<field>}` markers: point them at the chosen column.
  const p: Params = Object.fromEntries(
    Object.entries(raw).map(([k, v]) => [
      k,
      typeof v === 'string' ? v.replace(/\{column:<(\w+)>\}/g, (m, field: string) => (typeof raw[field] === 'string' ? `{column:${raw[field]}}` : m)) : v,
    ]),
  );
  const built = def.build(p);
  return { ...built, recipeKey: key, name: name ?? fillSentence(def, p) };
}

export type RuleInputFromRecipe = Omit<RuleInputRaw, 'recipeKey' | 'name'> & { recipeKey: string; name: string };

/** A readable default name: the sentence with its blanks named by their placeholders. */
function fillSentence(def: RecipeDef, _params: Params): string {
  return def.sentence.replace(/\{(\w+)\}/g, (_m, key: string) => def.fields.find((f) => f.key === key)?.placeholder ?? key).slice(0, 200);
}
