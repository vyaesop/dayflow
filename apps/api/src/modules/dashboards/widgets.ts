import { BadRequestException } from '@nestjs/common';
import { z } from 'zod';
import type { CrossBoardItem } from '../query/item-query.service';

/**
 * Dashboard widgets: their stored configuration, and the pure aggregation
 * from cross-board items to what the client draws.
 *
 * Board and column ids are not checked against the database on save: they are
 * inert, because every read filters to what the viewer can see. That also
 * keeps a dashboard editable after one of its boards is deleted.
 */

export const WIDGET_TYPES = ['number', 'chart', 'battery', 'upcoming'] as const;
export const WIDGET_METRICS = ['count', 'done', 'overdue', 'sum', 'average'] as const;
export const WIDGET_GROUPS = ['status', 'person', 'board', 'group'] as const;

export const MAX_WIDGETS = 30;
export const MAX_WIDGET_BOARDS = 20;
const UPCOMING_LIMIT = 10;

const widgetSchema = z
  .object({
    id: z.string().min(1).max(60),
    type: z.enum(WIDGET_TYPES),
    title: z.string().trim().max(120).default(''),
    boardIds: z.array(z.string().uuid()).min(1).max(MAX_WIDGET_BOARDS),
    /** `number` widgets. */
    metric: z.enum(WIDGET_METRICS).optional(),
    /** Number columns to add up (`sum`, `average`); any of the chosen boards. */
    columnIds: z.array(z.string().uuid()).max(100).optional(),
    /** `chart` widgets. */
    groupBy: z.enum(WIDGET_GROUPS).optional(),
    chart: z.enum(['bar', 'pie']).optional(),
    /** Layout hint for wide screens. */
    size: z.enum(['half', 'full']).default('half'),
  })
  .superRefine((w, ctx) => {
    if (w.type === 'number' && !w.metric) ctx.addIssue({ code: 'custom', path: ['metric'], message: 'required for a number widget' });
    if ((w.metric === 'sum' || w.metric === 'average') && !w.columnIds?.length) {
      ctx.addIssue({ code: 'custom', path: ['columnIds'], message: `required for ${w.metric}` });
    }
    if (w.type === 'chart' && !w.groupBy) ctx.addIssue({ code: 'custom', path: ['groupBy'], message: 'required for a chart widget' });
  });

const widgetsSchema = z.array(widgetSchema).max(MAX_WIDGETS);

export type Widget = z.infer<typeof widgetSchema>;

export function parseWidgets(raw: unknown): Widget[] {
  const parsed = widgetsSchema.safeParse(raw);
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    throw new BadRequestException(`Invalid widgets — ${issue.path.length ? `${issue.path.join('.')}: ` : ''}${issue.message}`);
  }
  const ids = parsed.data.map((w) => w.id);
  if (new Set(ids).size !== ids.length) throw new BadRequestException('Invalid widgets — ids must be unique');
  return parsed.data;
}

export interface Slice {
  /** Null is the "none" bucket (no status, unassigned); the client names it. */
  key: string | null;
  label: string | null;
  color: string | null;
  count: number;
}

export interface UpcomingEntry {
  itemId: string;
  name: string;
  date: string;
  boardName: string;
  color: string;
}

export interface WidgetData {
  id: string;
  /** Chosen boards this viewer cannot see (or that no longer exist); they are left out of the numbers. */
  unavailableBoards: number;
  value?: number;
  /** `done`: what the value is out of. */
  total?: number;
  slices?: Slice[];
  items?: UpcomingEntry[];
}

export interface ColumnTotal {
  boardId: string;
  sum: number;
  count: number;
}

export interface WidgetInputs {
  /** Boards the viewer can see. */
  visibleBoardIds: Set<string>;
  items: CrossBoardItem[];
  /** Per number column, only for columns the viewer can see. */
  totals: Map<string, ColumnTotal>;
  names: Map<string, string>;
  /** The viewer's day, `YYYY-MM-DD`. */
  today: string;
}

/** Whether the widget needs the item list (a pure sum does not). */
export function needsItems(w: Widget): boolean {
  return !(w.type === 'number' && (w.metric === 'sum' || w.metric === 'average'));
}

export function computeWidget(w: Widget, input: WidgetInputs): WidgetData {
  const boardIds = new Set(w.boardIds.filter((id) => input.visibleBoardIds.has(id)));
  const base = { id: w.id, unavailableBoards: new Set(w.boardIds).size - boardIds.size };
  const items = needsItems(w) ? input.items.filter((i) => boardIds.has(i.boardId)) : [];

  switch (w.type) {
    case 'number':
      return { ...base, ...numberValue(w, items, boardIds, input) };
    case 'battery':
      return { ...base, slices: slicesBy('status', items, input.names) };
    case 'chart':
      return { ...base, slices: slicesBy(w.groupBy!, items, input.names) };
    case 'upcoming':
      return {
        ...base,
        items: items
          .filter((i) => i.date !== null && i.date >= input.today && !i.status?.isDone)
          .sort((a, b) => (a.date! < b.date! ? -1 : a.date! > b.date! ? 1 : a.name.localeCompare(b.name)))
          .slice(0, UPCOMING_LIMIT)
          .map((i) => ({ itemId: i.id, name: i.name, date: i.date!, boardName: i.boardName, color: i.groupColor })),
      };
  }
}

function numberValue(w: Widget, items: CrossBoardItem[], boardIds: Set<string>, input: WidgetInputs): { value: number; total?: number } {
  switch (w.metric) {
    case 'done':
      return { value: items.filter((i) => i.status?.isDone).length, total: items.length };
    case 'overdue':
      return { value: items.filter((i) => i.date !== null && i.date < input.today && !i.status?.isDone).length };
    case 'sum':
    case 'average': {
      let sum = 0;
      let count = 0;
      for (const id of new Set(w.columnIds)) {
        const total = input.totals.get(id);
        if (!total || !boardIds.has(total.boardId)) continue;
        sum += total.sum;
        count += total.count;
      }
      return { value: w.metric === 'sum' ? sum : count === 0 ? 0 : sum / count };
    }
    default:
      return { value: items.length };
  }
}

/**
 * Counts per bucket, largest first with the "none" bucket last. Statuses and
 * groups on different boards are the same bucket when their names match
 * (ignoring case), since every board has its own label ids. An item with
 * several assignees counts once for each.
 */
function slicesBy(by: (typeof WIDGET_GROUPS)[number], items: CrossBoardItem[], names: Map<string, string>): Slice[] {
  const slices = new Map<string | null, Slice>();
  const add = (key: string | null, label: string | null, color: string | null) => {
    const slice = slices.get(key);
    if (slice) slice.count += 1;
    else slices.set(key, { key, label, color, count: 1 });
  };
  for (const item of items) {
    switch (by) {
      case 'status':
        if (item.status) add(item.status.label.trim().toLowerCase(), item.status.label, item.status.color);
        else add(null, null, null);
        break;
      case 'person':
        if (item.assigneeIds.length === 0) add(null, null, null);
        for (const id of item.assigneeIds) add(id, names.get(id) ?? '', null);
        break;
      case 'board':
        add(item.boardId, item.boardName, null);
        break;
      case 'group':
        add(item.groupTitle.trim().toLowerCase(), item.groupTitle, item.groupColor);
        break;
    }
  }
  return [...slices.values()].sort((a, b) => Number(a.key === null) - Number(b.key === null) || b.count - a.count);
}
