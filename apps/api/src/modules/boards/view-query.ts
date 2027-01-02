import { BadRequestException } from '@nestjs/common';
import { z } from 'zod';
import type { FieldKind, FilterCell, QueryColumn, QueryContext, QueryItem } from '../columns/column-type';
import { bboxWithin, parseBBox, type BBox } from '../columns/geo';
import { num, rec as record, strArray } from '../columns/helpers';
import { columnTypes } from '../columns/registry';
import {
  ecMonthRange,
  ecQuarterRange,
  ecYearRange,
  efyOfJdn,
  efyQuarterRangeOf,
  efyRange,
  gcToJdn,
  isoToJdn,
  type JdnRange,
  jdnToGc,
  jdnToIso,
  weekRange,
} from '../../common/ethiopian-calendar';

/**
 * The saved-view query engine: filters, sorting, column visibility and
 * conditional colours over the board payload (contract §3).
 *
 * Everything here is pure. `now` and the current user come in through
 * `QueryContext` so the same code runs identically in tests, in the CSV
 * export and (mirrored in Dart) on the client.
 *
 * Decisions the contract leaves open, resolved here:
 * - Negative operators (`not_contains`, `is_not`, `neq`, `is_none_of`) are
 *   true for an empty cell — an empty cell is "not X". Positive comparisons
 *   are false for an empty cell.
 * - `auto_number` is positional. `applyView` stamps `item.autoNumber` (the
 *   1-based index in board order, before filtering) so it can be filtered and
 *   sorted like a number; outside `applyView` the cell is missing.
 * - `creation_log`/`last_updated` compare on the item's timestamp reduced to
 *   the local calendar day, like every other date.
 * - Filtering a `link` matches the url, `location` the address.
 * - Unknown ids in `hiddenColumnIds`/`columnOrder` are dropped silently by
 *   `validateViewConfig` rather than rejected, because a column deletion must
 *   not make every saved view on the board unsaveable.
 * - Group filter values are checked against the board's group ids; label,
 *   option and user ids are not (they simply never match once removed).
 * - Relation and computed columns (see docs/api/relations.md) filter on the
 *   value the board payload carries: formula by its result type (number,
 *   date, checkbox for booleans, text otherwise — errors count as empty),
 *   mirror by its aggregated value (number, date range start, people, or
 *   the display text for status/text), connect boards and dependency by the
 *   linked items' names (`relation` kind; restricted links count towards
 *   "not empty" but never match a name), time tracking by total seconds,
 *   progress by percent.
 *
 * Per-type behaviour (filter kind, the comparable value, sort overrides,
 * display) comes from the column type registry (modules/columns); this file
 * owns only the kind-generic operator semantics.
 */

export type { FieldKind, QueryColumn, QueryContext, QueryItem } from '../columns/column-type';
export { formatDuration, formatLocalDay } from '../columns/helpers';

export interface FilterRule {
  id: string;
  field: string;
  operator: string;
  value?: unknown;
}

export interface SortRule {
  field: string;
  direction: 'asc' | 'desc';
}

export interface ConditionalColor {
  id: string;
  field: string;
  operator: string;
  value?: unknown;
  color: string;
  applyTo: 'cell' | 'row';
}

export interface ViewFilters {
  conjunction: 'and' | 'or';
  rules: FilterRule[];
}

export interface ViewConfig {
  filters?: ViewFilters;
  sort?: SortRule[];
  hiddenColumnIds?: string[];
  columnOrder?: string[];
  conditionalColors?: ConditionalColor[];
  laneColumnId?: string;
  dateColumnId?: string;
  /** Map views: geo/location columns shown as layers (absent = all). */
  geoColumnIds?: string[];
  /** Map views: status/dropdown column whose label colours the shapes. */
  colorColumnId?: string;
  /** Workload views: whose load is counted, and the number column that weighs an item (absent = 1 each). */
  peopleColumnId?: string;
  effortColumnId?: string;
  /** Workload views: what one person can carry per week, in effort units. */
  capacity?: number;
  /** Timeline views: the scale. */
  zoom?: 'day' | 'week' | 'month';
}

export interface QueryGroup {
  id: string;
  title: string;
  position: number;
  items: QueryItem[];
}

export const COLOR_PALETTE = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo', 'grey'] as const;

export const DATE_PRESETS = [
  'today',
  'yesterday',
  'tomorrow',
  'this_week',
  'last_week',
  'next_week',
  'this_month',
  'last_month',
  'next_month',
  'this_quarter',
  'last_quarter',
  'next_quarter',
  'this_year',
  'last_year',
  'next_year',
  'this_efy',
  'last_efy',
  'next_efy',
  'this_efy_quarter',
  'last_efy_quarter',
  'next_efy_quarter',
  'past',
  'future',
] as const;
export type DatePreset = (typeof DATE_PRESETS)[number];

export const SORT_META_FIELDS = ['name', 'created_at', 'updated_at', 'serial'] as const;

function kindOfColumn(column: QueryColumn): FieldKind | null {
  return columnTypes.find(column.type)?.filter?.kind(column) ?? null;
}

const OPERATORS: Record<FieldKind, string[]> = {
  text: ['contains', 'not_contains', 'is', 'is_not', 'is_empty', 'is_not_empty'],
  choice: ['is_any_of', 'is_none_of', 'is_empty', 'is_not_empty'],
  people: ['is_any_of', 'is_none_of', 'is_empty', 'is_not_empty'],
  date: ['is', 'is_before', 'is_after', 'is_between', 'is_empty', 'is_not_empty'],
  number: ['eq', 'neq', 'gt', 'gte', 'lt', 'lte', 'is_empty', 'is_not_empty'],
  checkbox: ['is_checked', 'is_not_checked'],
  group: ['is_any_of', 'is_none_of'],
  files: ['is_empty', 'is_not_empty'],
  relation: ['contains', 'not_contains', 'is_empty', 'is_not_empty'],
  geo: ['is_empty', 'is_not_empty', 'within_bbox'],
};

const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

function columnById(field: string, columns: QueryColumn[]): QueryColumn | undefined {
  return columns.find((c) => c.id === field);
}

/** The filter/sort kind of a field (`name`, `group` or a column id); null when unknown. */
export function fieldKind(field: string, columns: QueryColumn[]): FieldKind | null {
  if (field === 'name') return 'text';
  if (field === 'group') return 'group';
  const column = columnById(field, columns);
  if (!column) return null;
  return kindOfColumn(column);
}

export function operatorsFor(kind: FieldKind): string[] {
  return [...OPERATORS[kind]];
}

export function isDatePreset(value: unknown): value is DatePreset {
  return typeof value === 'string' && (DATE_PRESETS as readonly string[]).includes(value);
}

// ---------------------------------------------------------------------------
// Dates
// ---------------------------------------------------------------------------

/** How presets resolve: the requester's calendar, week start and time zone. */
export type PresetOptions = Pick<QueryContext, 'calendar' | 'weekStart' | 'timeZone'>;

/** Today's Julian Day Number in `timeZone` (or the process's local day). */
function todayJdn(now: Date, timeZone?: string): number {
  if (timeZone) {
    try {
      const parts = new Intl.DateTimeFormat('en-CA', { timeZone, year: 'numeric', month: '2-digit', day: '2-digit' }).format(now);
      const jdn = isoToJdn(parts);
      if (jdn !== null) return jdn;
    } catch {
      // Unknown zone: fall back to the local day.
    }
  }
  return gcToJdn({ year: now.getFullYear(), month: now.getMonth() + 1, day: now.getDate() });
}

function gcMonthRange(jdn: number, delta: number, months = 1): JdnRange {
  const gc = jdnToGc(jdn);
  const index = gc.year * 12 + Math.floor((gc.month - 1) / months) * months + delta * months;
  const year = Math.floor(index / 12);
  const month = index - year * 12 + 1;
  const from = gcToJdn({ year, month, day: 1 });
  const nextIndex = index + months;
  const nextYear = Math.floor(nextIndex / 12);
  return { from, to: gcToJdn({ year: nextYear, month: nextIndex - nextYear * 12 + 1, day: 1 }) - 1 };
}

/**
 * Inclusive `YYYY-MM-DD` bounds for a preset. Weeks follow `weekStart`
 * (default Monday). With `calendar: 'ethiopian'` months, quarters and years
 * are Ethiopian ones (Pagume is its own month; Q4 = Sene–Pagume). The
 * `*_efy*` presets are Ethiopian fiscal years/quarters for every calendar.
 * Either way the result is a Gregorian range: storage stays Gregorian.
 */
export function resolveDateRange(preset: string, now: Date, options: PresetOptions = {}): { from: string; to: string } {
  const today = todayJdn(now, options.timeZone);
  const ec = options.calendar === 'ethiopian';
  const week = (delta: number) => {
    const w = weekRange(today, options.weekStart ?? 'monday');
    return { from: w.from + 7 * delta, to: w.to + 7 * delta };
  };
  const month = (delta: number) => (ec ? ecMonthRange(today, delta) : gcMonthRange(today, delta));
  const quarter = (delta: number) => (ec ? ecQuarterRange(today, delta) : gcMonthRange(today, delta, 3));
  const year = (delta: number) => (ec ? ecYearRange(today, delta) : gcMonthRange(today, delta, 12));
  const efy = (delta: number) => efyRange(efyOfJdn(today) + delta);
  const r = (range: JdnRange) => ({ from: jdnToIso(range.from), to: jdnToIso(range.to) });

  switch (preset) {
    case 'today':
      return r({ from: today, to: today });
    case 'yesterday':
      return r({ from: today - 1, to: today - 1 });
    case 'tomorrow':
      return r({ from: today + 1, to: today + 1 });
    case 'this_week':
      return r(week(0));
    case 'last_week':
      return r(week(-1));
    case 'next_week':
      return r(week(1));
    case 'this_month':
      return r(month(0));
    case 'last_month':
      return r(month(-1));
    case 'next_month':
      return r(month(1));
    case 'this_quarter':
      return r(quarter(0));
    case 'last_quarter':
      return r(quarter(-1));
    case 'next_quarter':
      return r(quarter(1));
    case 'this_year':
      return r(year(0));
    case 'last_year':
      return r(year(-1));
    case 'next_year':
      return r(year(1));
    case 'this_efy':
      return r(efy(0));
    case 'last_efy':
      return r(efy(-1));
    case 'next_efy':
      return r(efy(1));
    case 'this_efy_quarter':
      return r(efyQuarterRangeOf(today, 0));
    case 'last_efy_quarter':
      return r(efyQuarterRangeOf(today, -1));
    case 'next_efy_quarter':
      return r(efyQuarterRangeOf(today, 1));
    case 'past':
      return { from: '0001-01-01', to: jdnToIso(today - 1) };
    case 'future':
      return { from: jdnToIso(today + 1), to: '9999-12-31' };
    default:
      throw new Error(`Unknown date preset "${preset}"`);
  }
}

/** A preset or a literal `YYYY-MM-DD` as an inclusive range; null for anything else. */
function dateTarget(value: unknown, ctx: QueryContext): { from: string; to: string } | null {
  if (isDatePreset(value)) return resolveDateRange(value, ctx.now, ctx);
  if (typeof value === 'string' && ISO_DATE.test(value)) return { from: value, to: value };
  return null;
}

// ---------------------------------------------------------------------------
// Cell reading
// ---------------------------------------------------------------------------

type Cell = FilterCell;

/** The comparable value of a field on an item, normalised per kind. */
function cellValue(field: string, columns: QueryColumn[], item: QueryItem): Cell {
  if (field === 'name') return item.name;
  if (field === 'group') return item.groupId ? [item.groupId] : [];

  const column = columnById(field, columns);
  if (!column) return null;
  const filter = columnTypes.find(column.type)?.filter;
  const kind = filter?.kind(column);
  if (!filter || !kind) return null;
  return filter.value(record(item.values[column.id]), item, column, kind);
}

function isEmptyCell(value: Cell): boolean {
  if (value === null || value === undefined) return true;
  if (typeof value === 'string') return value === '';
  if (Array.isArray(value)) return value.length === 0;
  return false;
}

// ---------------------------------------------------------------------------
// Filtering
// ---------------------------------------------------------------------------

function resolvePeople(ids: string[], ctx: QueryContext): string[] {
  const out: string[] = [];
  for (const id of ids) {
    if (id === 'me') {
      if (ctx.userId) out.push(ctx.userId);
      if (ctx.teamIds) out.push(...ctx.teamIds);
    } else {
      out.push(id);
    }
  }
  return out;
}

export function matchesRule(
  item: QueryItem,
  rule: Pick<FilterRule, 'field' | 'operator' | 'value'>,
  columns: QueryColumn[],
  ctx: QueryContext,
): boolean {
  const kind = fieldKind(rule.field, columns);
  if (!kind) return false;
  if (!OPERATORS[kind].includes(rule.operator)) return false;

  const value = cellValue(rule.field, columns, item);
  const empty = isEmptyCell(value);
  const op = rule.operator;

  if (op === 'is_empty') return empty;
  if (op === 'is_not_empty') return !empty;

  switch (kind) {
    case 'text': {
      const needle = typeof rule.value === 'string' ? rule.value.toLowerCase() : null;
      if (needle === null) return false;
      const hay = empty ? '' : String(value).toLowerCase();
      switch (op) {
        case 'contains':
          return !empty && hay.includes(needle);
        case 'not_contains':
          return empty || !hay.includes(needle);
        case 'is':
          return !empty && hay === needle;
        case 'is_not':
          return empty || hay !== needle;
        default:
          return false;
      }
    }

    case 'choice':
    case 'people':
    case 'group': {
      if (!Array.isArray(rule.value)) return false;
      const expandsMe = kind === 'people' || !!columnTypes.find(columnById(rule.field, columns)?.type ?? '')?.filter?.resolvesMe;
      const wanted = expandsMe ? resolvePeople(strArray(rule.value), ctx) : strArray(rule.value);
      const have = Array.isArray(value) ? value : [];
      const overlap = have.some((id) => wanted.includes(id));
      if (op === 'is_any_of') return overlap;
      if (op === 'is_none_of') return !overlap;
      return false;
    }

    case 'date': {
      if (empty || typeof value !== 'string') return false;
      if (op === 'is_between') {
        if (!Array.isArray(rule.value) || rule.value.length !== 2) return false;
        const [from, to] = rule.value;
        if (typeof from !== 'string' || typeof to !== 'string') return false;
        return value >= from && value <= to;
      }
      const target = dateTarget(rule.value, ctx);
      if (!target) return false;
      switch (op) {
        case 'is':
          return value >= target.from && value <= target.to;
        case 'is_before':
          return value < target.from;
        case 'is_after':
          return value > target.to;
        default:
          return false;
      }
    }

    case 'number': {
      const expected = num(rule.value);
      if (expected === null) return false;
      if (empty || typeof value !== 'number') return op === 'neq';
      switch (op) {
        case 'eq':
          return value === expected;
        case 'neq':
          return value !== expected;
        case 'gt':
          return value > expected;
        case 'gte':
          return value >= expected;
        case 'lt':
          return value < expected;
        case 'lte':
          return value <= expected;
        default:
          return false;
      }
    }

    case 'checkbox':
      if (op === 'is_checked') return value === true;
      if (op === 'is_not_checked') return value !== true;
      return false;

    case 'files':
      // Only the emptiness operators exist for files; handled above.
      return false;

    case 'geo': {
      // within_bbox: the geometry's bbox lies inside [minLng, minLat, maxLng, maxLat].
      const box = parseBBox(rule.value);
      if (!box || op !== 'within_bbox' || !Array.isArray(value) || value.length !== 4) return false;
      return bboxWithin(value.map(Number) as BBox, box);
    }

    case 'relation': {
      const needle = typeof rule.value === 'string' ? rule.value.toLowerCase() : null;
      if (needle === null) return false;
      const names = (Array.isArray(value) ? value : []).filter((n) => n !== '').map((n) => n.toLowerCase());
      const hit = names.some((n) => n.includes(needle));
      if (op === 'contains') return hit;
      if (op === 'not_contains') return !hit;
      return false;
    }

    default:
      return false;
  }
}

export function matchesFilters(
  item: QueryItem,
  filters: ViewFilters | undefined,
  columns: QueryColumn[],
  ctx: QueryContext,
): boolean {
  if (!filters || filters.rules.length === 0) return true;
  if (filters.conjunction === 'or') return filters.rules.some((r) => matchesRule(item, r, columns, ctx));
  return filters.rules.every((r) => matchesRule(item, r, columns, ctx));
}

// ---------------------------------------------------------------------------
// Sorting
// ---------------------------------------------------------------------------

type SortKey = string | number | null;

function sortKey(field: string, columns: QueryColumn[], item: QueryItem, ctx: QueryContext): SortKey {
  switch (field) {
    case 'name':
      return item.name.toLowerCase();
    case 'created_at':
      return item.createdAt ?? null;
    case 'updated_at':
      return item.updatedAt ?? null;
    case 'serial':
      return num(item.serial);
  }

  const column = columnById(field, columns);
  if (!column) return null;
  const kind = kindOfColumn(column);
  if (!kind) return null;
  const value = cellValue(field, columns, item);

  // Type-specific keys (label/option order, member names, checkbox, file count).
  const override = columnTypes.find(column.type)?.filter?.sortKey;
  if (override) return override(value, column, ctx);

  if (isEmptyCell(value)) return null;
  // Formula booleans sort like checkboxes; relations and mirrored people by their first entry.
  if (typeof value === 'boolean') return value ? 0 : 1;
  if (Array.isArray(value)) {
    const first = value.find((v) => v !== '');
    if (first === undefined) return null;
    return (kind === 'people' ? (ctx.memberNames?.[first] ?? first) : first).toLowerCase();
  }
  if (typeof value === 'string') return kind === 'text' ? value.toLowerCase() : value;
  if (typeof value === 'number') return value;
  return null;
}

export function compareItems(
  a: QueryItem,
  b: QueryItem,
  sort: SortRule[],
  columns: QueryColumn[],
  ctx: QueryContext,
): number {
  for (const rule of sort) {
    const ka = sortKey(rule.field, columns, a, ctx);
    const kb = sortKey(rule.field, columns, b, ctx);
    if (ka === null && kb === null) continue;
    // Missing values sort last regardless of direction.
    if (ka === null) return 1;
    if (kb === null) return -1;
    const cmp =
      typeof ka === 'number' && typeof kb === 'number' ? ka - kb : String(ka).localeCompare(String(kb));
    if (cmp !== 0) return rule.direction === 'desc' ? -cmp : cmp;
  }
  return a.position - b.position;
}

// ---------------------------------------------------------------------------
// The view
// ---------------------------------------------------------------------------

/**
 * Applies a view's filters and sort to every group. Groups are kept even when
 * they end up empty — hiding them is a presentation decision.
 */
export function applyView(
  groups: QueryGroup[],
  config: ViewConfig,
  columns: QueryColumn[],
  ctx: QueryContext,
): QueryGroup[] {
  let counter = 0;
  return groups.map((group) => {
    const numbered = [...group.items]
      .sort((a, b) => a.position - b.position)
      .map((item) => ({ ...item, autoNumber: ++counter }));
    const kept = numbered.filter((item) => matchesFilters(item, config.filters, columns, ctx));
    const sort = config.sort ?? [];
    if (sort.length) kept.sort((a, b) => compareItems(a, b, sort, columns, ctx));
    return { ...group, items: kept };
  });
}

/** Columns of one scope, minus hidden ones, in the view's order (unlisted columns follow in board order). */
export function visibleColumns(
  columns: QueryColumn[],
  config: ViewConfig,
  scope: 'items' | 'subitems' = 'items',
): QueryColumn[] {
  const hidden = new Set(config.hiddenColumnIds ?? []);
  const inScope = columns
    .filter((c) => (c.scope ?? 'items') === scope && !hidden.has(c.id))
    .sort((a, b) => a.position - b.position);
  const byId = new Map(inScope.map((c) => [c.id, c] as const));
  const used = new Set<string>();
  const ordered: QueryColumn[] = [];
  for (const id of config.columnOrder ?? []) {
    const column = byId.get(id);
    if (column && !used.has(id)) {
      ordered.push(column);
      used.add(id);
    }
  }
  for (const column of inScope) {
    if (!used.has(column.id)) ordered.push(column);
  }
  return ordered;
}

/** The first matching cell colour for `column`, or null. */
export function cellColorFor(
  item: QueryItem,
  column: QueryColumn,
  config: ViewConfig,
  columns: QueryColumn[],
  ctx: QueryContext,
): string | null {
  for (const rule of config.conditionalColors ?? []) {
    if (rule.applyTo !== 'cell' || rule.field !== column.id) continue;
    if (matchesRule(item, rule, columns, ctx)) return rule.color;
  }
  return null;
}

/** The first matching row colour, or null. */
export function rowColorFor(
  item: QueryItem,
  config: ViewConfig,
  columns: QueryColumn[],
  ctx: QueryContext,
): string | null {
  for (const rule of config.conditionalColors ?? []) {
    if (rule.applyTo !== 'row') continue;
    if (matchesRule(item, rule, columns, ctx)) return rule.color;
  }
  return null;
}

// ---------------------------------------------------------------------------
// Validation
// ---------------------------------------------------------------------------

const ruleSchema = z.object({
  id: z.string().min(1),
  field: z.string().min(1),
  operator: z.string().min(1),
  value: z.unknown().optional(),
});

const conditionalColorSchema = ruleSchema.extend({
  color: z.enum(COLOR_PALETTE),
  applyTo: z.enum(['cell', 'row']),
});

const viewConfigSchema = z.object({
  filters: z
    .object({
      conjunction: z.enum(['and', 'or']),
      rules: z.array(ruleSchema),
    })
    .optional(),
  sort: z.array(z.object({ field: z.string().min(1), direction: z.enum(['asc', 'desc']) })).optional(),
  hiddenColumnIds: z.array(z.string()).optional(),
  columnOrder: z.array(z.string()).optional(),
  conditionalColors: z.array(conditionalColorSchema).optional(),
  laneColumnId: z.string().min(1).optional(),
  dateColumnId: z.string().min(1).optional(),
  // Map views: the geo/location columns drawn as layers, and the status/dropdown column that colours them.
  geoColumnIds: z.array(z.string().min(1)).max(20).optional(),
  colorColumnId: z.string().min(1).nullable().optional(),
  peopleColumnId: z.string().min(1).optional(),
  effortColumnId: z.string().min(1).optional(),
  capacity: z.number().positive().max(100_000).optional(),
  zoom: z.enum(['day', 'week', 'month']).optional(),
});

function isDateValue(v: unknown): boolean {
  return isDatePreset(v) || (typeof v === 'string' && ISO_DATE.test(v));
}

/**
 * Checks a rule's value against its operator and returns the value to store.
 * Operators that take no value store none.
 */
function normalizeRuleValue(kind: FieldKind, rule: FilterRule, groupIds: string[], where: string): unknown {
  const fail = (what: string) => {
    throw new BadRequestException(`${where} "${rule.field}" ${rule.operator}: value must be ${what}`);
  };
  const v = rule.value;
  switch (rule.operator) {
    case 'is_empty':
    case 'is_not_empty':
    case 'is_checked':
    case 'is_not_checked':
      return undefined;
    case 'contains':
    case 'not_contains':
    case 'is_not':
      if (typeof v !== 'string') fail('a string');
      return v;
    case 'is':
      if (kind === 'date') {
        if (!isDateValue(v)) fail('a date preset or a YYYY-MM-DD date');
      } else if (typeof v !== 'string') {
        fail('a string');
      }
      return v;
    case 'is_before':
    case 'is_after':
      if (!isDateValue(v)) fail('a date preset or a YYYY-MM-DD date');
      return v;
    case 'is_between':
      if (
        !Array.isArray(v) ||
        v.length !== 2 ||
        !v.every((d) => typeof d === 'string' && ISO_DATE.test(d))
      ) {
        fail('a [from, to] pair of YYYY-MM-DD dates');
      }
      return v;
    case 'is_any_of':
    case 'is_none_of': {
      if (!Array.isArray(v) || !v.every((id) => typeof id === 'string')) fail('a list of ids');
      const ids = v as string[];
      if (kind === 'group') {
        const unknown = ids.find((id) => !groupIds.includes(id));
        if (unknown !== undefined) {
          throw new BadRequestException(`${where} "${rule.field}": unknown group "${unknown}"`);
        }
      }
      return ids;
    }
    case 'within_bbox':
      if (!parseBBox(v)) fail('[minLng, minLat, maxLng, maxLat] with min <= max');
      return parseBBox(v);
    case 'eq':
    case 'neq':
    case 'gt':
    case 'gte':
    case 'lt':
    case 'lte':
      if (typeof v !== 'number' || !Number.isFinite(v)) fail('a number');
      return v;
    default:
      return v;
  }
}

function validateRule<T extends FilterRule>(rule: T, columns: QueryColumn[], groupIds: string[], where: string): T {
  const kind = fieldKind(rule.field, columns);
  if (!kind) throw new BadRequestException(`${where}: unknown field "${rule.field}"`);
  if (!OPERATORS[kind].includes(rule.operator)) {
    throw new BadRequestException(
      `${where} "${rule.field}": operator "${rule.operator}" is not valid for a ${kind} field`,
    );
  }
  const value = normalizeRuleValue(kind, rule, groupIds, where);
  const out: T = { ...rule };
  if (value === undefined) delete out.value;
  else out.value = value;
  return out;
}

function knownColumnIds(ids: string[] | undefined, columns: QueryColumn[]): string[] | undefined {
  if (!ids) return undefined;
  const known = new Set(columns.map((c) => c.id));
  return [...new Set(ids.filter((id) => known.has(id)))];
}

/**
 * Validates an untrusted view config against the board and returns the
 * normalised config. Unknown top-level keys are stripped; unknown ids in
 * `hiddenColumnIds`/`columnOrder` are dropped.
 */
export function validateViewConfig(config: unknown, columns: QueryColumn[], groupIds: string[]): ViewConfig {
  const parsed = viewConfigSchema.safeParse(config ?? {});
  if (!parsed.success) {
    const issue = parsed.error.issues[0];
    const path = issue.path.length ? `${issue.path.join('.')}: ` : '';
    throw new BadRequestException(`Invalid view config — ${path}${issue.message}`);
  }
  const raw = parsed.data;
  const out: ViewConfig = {};

  if (raw.filters) {
    out.filters = {
      conjunction: raw.filters.conjunction,
      rules: raw.filters.rules.map((r, i) => validateRule(r, columns, groupIds, `Filter #${i + 1}`)),
    };
  }

  if (raw.sort) {
    const sortable = new Set<string>([...SORT_META_FIELDS, ...columns.map((c) => c.id)]);
    for (const rule of raw.sort) {
      if (!sortable.has(rule.field)) throw new BadRequestException(`Sort: unknown field "${rule.field}"`);
    }
    out.sort = raw.sort.map((r) => ({ field: r.field, direction: r.direction }));
  }

  const hidden = knownColumnIds(raw.hiddenColumnIds, columns);
  if (hidden) out.hiddenColumnIds = hidden;
  const order = knownColumnIds(raw.columnOrder, columns);
  if (order) out.columnOrder = order;

  if (raw.conditionalColors) {
    out.conditionalColors = raw.conditionalColors.map((r, i) =>
      validateRule(r, columns, groupIds, `Conditional colour #${i + 1}`),
    );
  }

  if (raw.laneColumnId !== undefined) {
    const lane = columnById(raw.laneColumnId, columns);
    if (!lane || !columnTypes.find(lane.type)?.capabilities.groupable) {
      throw new BadRequestException('laneColumnId must be a status or dropdown column of this board');
    }
    out.laneColumnId = raw.laneColumnId;
  }

  if (raw.dateColumnId !== undefined) {
    const date = columnById(raw.dateColumnId, columns);
    if (!date || !columnTypes.find(date.type)?.capabilities.schedulable) {
      throw new BadRequestException('dateColumnId must be a date or timeline column of this board');
    }
    out.dateColumnId = raw.dateColumnId;
  }

  if (raw.geoColumnIds !== undefined) {
    for (const id of raw.geoColumnIds) {
      const type = columnById(id, columns)?.type;
      if (type !== 'geo' && type !== 'location') {
        throw new BadRequestException('geoColumnIds must be geography or location columns of this board');
      }
    }
    out.geoColumnIds = [...new Set(raw.geoColumnIds)];
  }

  if (raw.colorColumnId !== undefined && raw.colorColumnId !== null) {
    const color = columnById(raw.colorColumnId, columns);
    if (!color || !columnTypes.find(color.type)?.capabilities.groupable) {
      throw new BadRequestException('colorColumnId must be a status or dropdown column of this board');
    }
    out.colorColumnId = raw.colorColumnId;
  }

  if (raw.peopleColumnId !== undefined) {
    if (columnById(raw.peopleColumnId, columns)?.type !== 'people') {
      throw new BadRequestException('peopleColumnId must be a people column of this board');
    }
    out.peopleColumnId = raw.peopleColumnId;
  }
  if (raw.effortColumnId !== undefined) {
    if (columnById(raw.effortColumnId, columns)?.type !== 'number') {
      throw new BadRequestException('effortColumnId must be a number column of this board');
    }
    out.effortColumnId = raw.effortColumnId;
  }
  if (raw.capacity !== undefined) out.capacity = raw.capacity;
  if (raw.zoom !== undefined) out.zoom = raw.zoom;

  return out;
}

// ---------------------------------------------------------------------------
// Display
// ---------------------------------------------------------------------------

/** A cell flattened to a single string for CSV/export. */
export function displayValue(column: QueryColumn, item: QueryItem, ctx: QueryContext): string {
  const def = columnTypes.find(column.type);
  return def ? def.display(record(item.values[column.id]), column, item, ctx) : '';
}
