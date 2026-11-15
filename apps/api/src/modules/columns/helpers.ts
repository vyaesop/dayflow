import { BadRequestException } from '@nestjs/common';
import { sql, type SQL } from 'drizzle-orm';
import type {
  CellValue,
  ColumnCapabilities,
  ColumnSettings,
  DropdownOption,
  FilterCell,
  QueryColumn,
  QueryContext,
  SortKey,
  StatusLabel,
} from './column-type';

/** Shared building blocks for column type definitions. */

// ---------------------------------------------------------------------------
// Reading untrusted cells
// ---------------------------------------------------------------------------

export function rec(raw: unknown): Record<string, unknown> | null {
  return typeof raw === 'object' && raw !== null && !Array.isArray(raw) ? (raw as Record<string, unknown>) : null;
}

export function str(v: unknown): string | null {
  return typeof v === 'string' ? v : null;
}

export function num(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) ? v : null;
}

export function strArray(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

function pad2(n: number): string {
  return n < 10 ? `0${n}` : String(n);
}

/** `YYYY-MM-DD` of a Date in the local calendar. */
export function formatLocalDay(d: Date): string {
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
}

/** Local calendar day of an ISO timestamp; null when absent or unparsable. */
export function localDayOf(iso: string | undefined): string | null {
  if (!iso) return null;
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? null : formatLocalDay(d);
}

/** Seconds as `H:MM:SS` (hours unbounded), as the time tracking column shows it. */
export function formatDuration(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  return `${h}:${pad2(m)}:${pad2(s % 60)}`;
}

export function labelsOf(column: { settings: unknown }): Array<{ id: string; label?: string }> {
  const labels = (column.settings as { labels?: unknown } | null)?.labels;
  return Array.isArray(labels) ? (labels as Array<{ id: string; label?: string }>) : [];
}

export function optionsOf(column: { settings: unknown }): Array<{ id: string; label?: string }> {
  const options = (column.settings as { options?: unknown } | null)?.options;
  return Array.isArray(options) ? (options as Array<{ id: string; label?: string }>) : [];
}

/** Ids of a settings list for SQL `array_position` (non-string ids become NULL, like JS never matching them). */
export function settingIds(column: QueryColumn, key: 'labels' | 'options'): Array<string | null> {
  const list = (column.settings as Record<string, unknown> | null)?.[key];
  if (!Array.isArray(list)) return [];
  return list.map((l) => (typeof (l as { id?: unknown })?.id === 'string' ? (l as { id: string }).id : null));
}

/** The first id's position in a settings list; unknown ids after every known one; null when empty. */
export function positionSortKey(value: FilterCell, list: Array<{ id: string }>): SortKey {
  if (!Array.isArray(value) || value.length === 0) return null;
  const index = list.findIndex((l) => l.id === value[0]);
  return index === -1 ? list.length : index;
}

/** People-like sort: the first id's display name, lower-cased. */
export function personSortKey(value: FilterCell, ctx: QueryContext): SortKey {
  if (!Array.isArray(value) || value.length === 0) return null;
  const first = value[0];
  return (ctx.memberNames?.[first] ?? first).toLowerCase();
}

// ---------------------------------------------------------------------------
// Validating writes
// ---------------------------------------------------------------------------

export const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;
export const HH_MM = /^([01]\d|2[0-3]):[0-5]\d$/;
export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
export const EMAIL = /^[^\s@]{1,64}@[^\s@]+\.[^\s@]{2,}$/;
export const PHONE = /^[+()\-\s\d]{3,32}$/;
export const COUNTRY_CODE = /^[A-Z]{2}$/;

export function asRecord(value: unknown, columnType: string): Record<string, unknown> {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) {
    throw new BadRequestException(`A ${columnType} value must be an object`);
  }
  return value as Record<string, unknown>;
}

export function asString(value: unknown, field: string, maxLength = 2000): string {
  if (typeof value !== 'string') throw new BadRequestException(`${field} must be a string`);
  if (value.length > maxLength) throw new BadRequestException(`${field} must be at most ${maxLength} characters`);
  return value;
}

export function asStringArray(value: unknown, field: string): string[] {
  if (!Array.isArray(value)) throw new BadRequestException(`${field} must be an array`);
  return value.map((v, i) => asString(v, `${field}[${i}]`, 200));
}

/** True when a value should clear the cell rather than set it. */
export function isEmpty(value: unknown): boolean {
  return value === null || value === undefined;
}

/** A list of uuids, de-duplicated in order; null when empty. */
export function uuidList(raw: unknown, type: string, key: string, what: string): CellValue | null {
  const value = asRecord(raw, type);
  const ids = asStringArray(value[key] ?? [], key);
  for (const id of ids) {
    if (!UUID.test(id)) throw new BadRequestException(`"${id}" is not a valid ${what} id`);
  }
  const unique = [...new Set(ids)];
  return unique.length ? { [key]: unique } : null;
}

/**
 * True when `YYYY-MM-DD` names a real calendar day.
 *
 * `Date.parse` is no help here: it rolls overflow forward, so '2026-02-31'
 * silently becomes March 3rd. Comparing the parsed components back against the
 * input is what actually rejects it.
 */
export function isRealDate(value: string): boolean {
  const [year, month, day] = value.split('-').map(Number);
  const date = new Date(Date.UTC(year, month - 1, day));
  return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day;
}

/** For read-only types: every write is rejected. */
export function readOnlyValue(type: string): never {
  throw new BadRequestException(`Column type "${type}" is read-only`);
}

/** The configured star count of a rating column (1..10, default 5). */
export function ratingMax(settings: ColumnSettings): number {
  const max = settings.max;
  return typeof max === 'number' && Number.isInteger(max) && max >= 1 && max <= 10 ? max : 5;
}

export const LABEL_COLORS = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo', 'grey'];

export function normalizeLabels(raw: unknown): StatusLabel[] {
  if (!Array.isArray(raw)) throw new BadRequestException('labels must be an array');
  if (raw.length === 0) throw new BadRequestException('A status column needs at least one label');
  if (raw.length > 40) throw new BadRequestException('A status column may have at most 40 labels');
  const seen = new Set<string>();
  return raw.map((entry, index) => {
    const label = asRecord(entry, 'label');
    const id = asString(label.id, `labels[${index}].id`, 80).trim();
    if (!id || seen.has(id)) throw new BadRequestException('Every label needs a unique id');
    seen.add(id);
    const color = asString(label.color ?? 'grey', `labels[${index}].color`, 20);
    return {
      id,
      label: asString(label.label, `labels[${index}].label`, 80).trim(),
      color: LABEL_COLORS.includes(color) ? color : 'grey',
      isDone: label.isDone === true,
    };
  });
}

export function normalizeOptions(raw: unknown): DropdownOption[] {
  if (!Array.isArray(raw)) throw new BadRequestException('options must be an array');
  if (raw.length > 100) throw new BadRequestException('A column may have at most 100 options');
  const seen = new Set<string>();
  return raw.map((entry, index) => {
    const option = asRecord(entry, 'option');
    const id = asString(option.id, `options[${index}].id`, 80).trim();
    if (!id || seen.has(id)) throw new BadRequestException('Every option needs a unique id');
    seen.add(id);
    const out: DropdownOption = { id, label: asString(option.label, `options[${index}].label`, 80).trim() };
    if (!isEmpty(option.color)) {
      const color = asString(option.color, `options[${index}].color`, 20);
      out.color = LABEL_COLORS.includes(color) ? color : 'grey';
    }
    return out;
  });
}

// ---------------------------------------------------------------------------
// SQL
// ---------------------------------------------------------------------------

/** `cell ->> 'key'` with a constant key. */
export function jsonText(cell: SQL, key: string): SQL {
  return sql`(${cell} ->> ${sql.raw(`'${key}'`)})`;
}

const ICU = sql.raw('"und-x-icu"');

/** `lower()` under the ICU root collation: Unicode case mapping like JS `toLowerCase()`. */
export function lowerIcu(text: SQL): SQL {
  return sql`lower((${text}) collate ${ICU})`;
}

/** NULL → false (for results that get negated). */
export function bool(expr: SQL): SQL {
  return sql`coalesce((${expr}), false)`;
}

/** Length of a jsonb array of ids, 0 for anything that is not an array. */
export function arrayLength(json: SQL): SQL {
  return sql`(case when jsonb_typeof(${json}) = 'array' then jsonb_array_length(${json}) else 0 end)`;
}

/** "The cell's `key` array has an element". */
export function hasArray(cell: SQL, key: string): SQL {
  return sql`(${arrayLength(sql`(${cell} -> ${sql.raw(`'${key}'`)})`)} > 0)`;
}

/** A finite number at `key` as float8, NULL otherwise. */
export function jsonNumber(cell: SQL, key: string): SQL {
  const k = sql.raw(`'${key}'`);
  return sql`(case when jsonb_typeof(${cell} -> ${k}) = 'number' then (${cell} ->> ${k})::float8 end)`;
}

/** Containment probe `cell @> {key: [id]}` (or `{key: id}` for scalars) — stays on the jsonb GIN index. */
export function containsProbe(cell: SQL, doc: Record<string, unknown>): SQL {
  return sql`${cell} @> ${JSON.stringify(doc)}::jsonb`;
}

// ---------------------------------------------------------------------------
// Capabilities
// ---------------------------------------------------------------------------

/** Capabilities of a filterable, sortable, editable stored type; override per type. */
export function capabilities(overrides: Partial<ColumnCapabilities> = {}): ColumnCapabilities {
  return { editable: true, filterable: true, sortable: true, groupable: false, schedulable: false, ...overrides };
}

export const READ_ONLY_CAPS = (filterable: boolean): ColumnCapabilities =>
  capabilities({ editable: false, filterable, sortable: filterable });

/** The label of `id` in a settings list (`labels`/`options`); null when absent. */
export function labelOf(settings: unknown, key: 'labels' | 'options', id: unknown): string | null {
  const list = rec(settings)?.[key];
  if (!Array.isArray(list)) return null;
  const hit = (list as Array<{ id: string; label: string }>).find((l) => l.id === id);
  return hit?.label ?? null;
}

/** A settings list (`labels`/`options`) as stored; empty when absent. */
export function settingsList(settings: unknown, key: 'labels' | 'options'): Array<{ id: string; label: string }> {
  const list = (settings as Record<string, unknown> | null | undefined)?.[key];
  return Array.isArray(list) ? (list as Array<{ id: string; label: string }>) : [];
}
