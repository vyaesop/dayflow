import type { ColumnSettings } from '../boards/column-values';
import type { ActionSpec, BoardShape, TriggerSpec } from './automation-config';

/**
 * Plain-English summaries of triggers and actions, used for default rule
 * names and dry-run output. The UI renders its own localized sentences from
 * the structured config; these are for logs, emails and fallbacks.
 */

function columnTitle(shape: BoardShape, columnId: string): string {
  return shape.columns.find((c) => c.id === columnId)?.title ?? 'a column';
}

function labelName(shape: BoardShape, columnId: string, labelId: string | undefined): string {
  const column = shape.columns.find((c) => c.id === columnId);
  const labels = (column?.settings as ColumnSettings | null)?.labels ?? [];
  return labels.find((l) => l.id === labelId)?.label ?? labelId ?? 'anything';
}

function groupTitle(shape: BoardShape, groupId: string | undefined): string {
  return shape.groups.find((g) => g.id === groupId)?.title ?? 'a group';
}

function plural(n: number, one: string): string {
  return `${n} ${one}${n === 1 ? '' : 's'}`;
}

/**
 * Monthly and quarterly schedules: "Every month on day 5 at 09:00", "On day 1
 * of every Ethiopian month at 09:00", "On the last day of every EFY quarter at
 * 17:00".
 */
export function describeSchedule(c: { frequency: string; time: string; dayOfMonth?: number; dayOfQuarter?: number; lastDay?: boolean; calendar?: string }): string {
  if (c.frequency === 'quarterly') {
    const period = c.calendar === 'efy' ? 'EFY quarter' : c.calendar === 'ethiopian' ? 'Ethiopian quarter' : 'quarter';
    return c.lastDay ? `On the last day of every ${period} at ${c.time}` : `On day ${c.dayOfQuarter ?? 1} of every ${period} at ${c.time}`;
  }
  if (c.calendar === 'ethiopian') {
    return c.lastDay ? `On the last day of every Ethiopian month at ${c.time}` : `On day ${c.dayOfMonth ?? 1} of every Ethiopian month at ${c.time}`;
  }
  return c.lastDay ? `On the last day of every month at ${c.time}` : `Every month on day ${c.dayOfMonth ?? 1} at ${c.time}`;
}

export function describeTrigger(trigger: TriggerSpec, shape: BoardShape): string {
  switch (trigger.type) {
    case 'item_created':
      return 'When an item is created';
    case 'subitem_created':
      return 'When a subitem is created';
    case 'column_changed': {
      const title = columnTitle(shape, trigger.config.columnId);
      if (!('value' in trigger.config)) return `When ${title} changes`;
      if (trigger.config.value === null) return `When ${title} is cleared`;
      const v = trigger.config.value as Record<string, unknown>;
      if (typeof v.labelId === 'string') return `When ${title} changes to ${labelName(shape, trigger.config.columnId, v.labelId)}`;
      if (v.checked === true) return `When ${title} is checked`;
      return `When ${title} changes to a value`;
    }
    case 'status_changed': {
      const { columnId, fromLabelId, toLabelId } = trigger.config;
      const title = columnTitle(shape, columnId);
      if (fromLabelId && toLabelId) return `When ${title} changes from ${labelName(shape, columnId, fromLabelId)} to ${labelName(shape, columnId, toLabelId)}`;
      if (toLabelId) return `When ${title} changes to ${labelName(shape, columnId, toLabelId)}`;
      if (fromLabelId) return `When ${title} changes from ${labelName(shape, columnId, fromLabelId)}`;
      return `When ${title} changes`;
    }
    case 'item_moved_to_group':
      return trigger.config.groupId ? `When an item is moved to ${groupTitle(shape, trigger.config.groupId)}` : 'When an item is moved to another group';
    case 'person_assigned':
      return `When a person is assigned in ${columnTitle(shape, trigger.config.columnId)}`;
    case 'update_posted':
      return 'When an update is posted';
    case 'file_version_added':
      return trigger.config.columnId
        ? `When a new file version is uploaded in ${columnTitle(shape, trigger.config.columnId)}`
        : 'When a new file version is uploaded';
    case 'date_arrives': {
      const { columnId, offsetDays, time } = trigger.config;
      const when = offsetDays === 0 ? 'When' : offsetDays < 0 ? `${plural(-offsetDays, 'day')} before` : `${plural(offsetDays, 'day')} after`;
      const at = time ? ` at ${time}` : '';
      return offsetDays === 0 ? `When ${columnTitle(shape, columnId)} arrives${at}` : `${when} ${columnTitle(shape, columnId)}${at}`;
    }
    case 'recurring': {
      const c = trigger.config;
      const days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
      if (c.frequency === 'daily') return `Every day at ${c.time}`;
      if (c.frequency === 'weekly') return `Every ${(c.weekdays ?? []).map((d) => days[d]).join(', ')} at ${c.time}`;
      return describeSchedule(c);
    }
    case 'item_archived':
      return 'When an item is archived';
    case 'approval_approved':
      return `When ${columnTitle(shape, trigger.config.columnId)} is approved`;
    case 'approval_rejected':
      return `When ${columnTitle(shape, trigger.config.columnId)} is rejected`;
    case 'approval_step_reached':
      return trigger.config.step === undefined
        ? `When ${columnTitle(shape, trigger.config.columnId)} reaches a new step`
        : `When ${columnTitle(shape, trigger.config.columnId)} reaches step ${trigger.config.step + 1}`;
  }
}

export function describeAction(action: ActionSpec, shape: BoardShape): string {
  switch (action.type) {
    case 'notify':
      return 'notify';
    case 'set_column':
      if (action.dynamic?.kind === 'today') {
        const n = action.dynamic.offsetDays;
        return `set ${columnTitle(shape, action.columnId)} to today${n ? `${n > 0 ? ' +' : ' '}${n} days` : ''}`;
      }
      if (action.dynamic?.kind === 'trigger_user') return `assign the person who triggered in ${columnTitle(shape, action.columnId)}`;
      if (action.dynamic?.kind === 'item_creator') return `assign the item creator in ${columnTitle(shape, action.columnId)}`;
      if (typeof (action.value as { labelId?: unknown } | null)?.labelId === 'string') {
        return `set ${columnTitle(shape, action.columnId)} to ${labelName(shape, action.columnId, (action.value as { labelId: string }).labelId)}`;
      }
      return `set ${columnTitle(shape, action.columnId)}`;
    case 'clear_column':
      return `clear ${columnTitle(shape, action.columnId)}`;
    case 'assign_creator':
      return `assign creator in ${columnTitle(shape, action.columnId)}`;
    case 'move_to_group':
      return `move item to ${groupTitle(shape, action.groupId)}`;
    case 'move_to_board':
      return `move item to ${shape.boards.get(action.boardId)?.name ?? 'another board'}`;
    case 'duplicate_item':
      return 'duplicate the item';
    case 'create_item':
      return `create an item in ${groupTitle(shape, action.groupId)}`;
    case 'create_subitem':
      return 'create a subitem';
    case 'archive_item':
      return 'archive the item';
    case 'delete_item':
      return 'delete the item';
    case 'create_update':
      return 'post an update';
    case 'submit_for_approval':
      return `submit ${columnTitle(shape, action.columnId)} for approval`;
  }
}

export function describeRule(rule: { trigger: TriggerSpec; actions: ActionSpec[] }, shape: BoardShape): string {
  const text = `${describeTrigger(rule.trigger, shape)}, ${rule.actions.map((a) => describeAction(a, shape)).join(' and ')}`;
  return text.length > 200 ? `${text.slice(0, 199)}…` : text;
}
