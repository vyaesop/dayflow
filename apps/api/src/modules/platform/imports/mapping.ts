import { IMPORTABLE_TYPES, normalizeKey, parseDate, suggestType, type DateOrder, type ImportableType, type Member } from './coerce';
import type { SourceRecord } from './structure';

export type ImportSource = 'csv' | 'xlsx' | 'jira' | 'monday';

/** What to do with one source column. */
export interface ColumnMapping {
  /** Header index in the source. */
  index: number;
  /** `create` a new column, `map` onto an existing one, or `skip`. */
  action: 'create' | 'map' | 'skip';
  type?: ImportableType;
  title?: string;
  /** Existing column id (action `map`). */
  columnId?: string;
  /** Other source columns merged into this one (Jira repeats `Labels`, `Sprint`, …): lists are unioned, scalars take the last non-empty value. */
  mergeIndexes?: number[];
  /**
   * Source value → value to import, matched case-insensitively (status labels,
   * dropdown/tag options, people: "J. Smith" → "jane@agency.gov"). An empty
   * target drops the value. List types are remapped per entry.
   */
  valueMap?: Record<string, string>;
}

export interface ImportMapping {
  target: { boardId: string } | { newBoard: { name: string; workspaceId?: string; type?: 'main' | 'private' | 'shareable' } };
  /** Source column holding the item name. */
  nameColumn: number;
  /** Source column(s) whose value names the group (last non-empty wins); ignored for monday exports. */
  groupColumns?: number[];
  /** Group for rows without one. */
  defaultGroup?: string;
  /** Source column holding a reference to the parent row (makes subitems). */
  parentColumn?: number | null;
  /** Source column the parent references are matched against (default: the name column). */
  keyColumn?: number | null;
  /** Only rows whose value in `column` is one of `values` become subitems (Jira: Sub-task); others keep a parent as plain data. */
  subitemFilter?: { column: number; values: string[] } | null;
  dateOrder?: DateOrder;
  columns: ColumnMapping[];
  /** monday exports: how to map the subitem header row (defaults derived by title from `columns`). */
  subitemColumns?: ColumnMapping[];
  /** monday exports: the subitem header column holding the subitem name (default: the "Name" column). */
  subitemNameColumn?: number;
}

export interface ColumnPreview {
  index: number;
  header: string;
  samples: string[];
  suggestedType: ImportableType;
  distinctValues?: string[];
  distinctCount: number;
  emptyCount: number;
  dateParseRate?: number;
  peopleMatchRate?: number;
}

export interface ImportPreview {
  source: ImportSource;
  boardName?: string;
  headers: string[];
  subitemHeaders: string[];
  sampleRows: Array<{ line: number; kind?: string; group?: string; cells: string[] }>;
  sampledRows: number;
  columns: ColumnPreview[];
  subitemColumns: ColumnPreview[];
  suggestedMapping: Omit<ImportMapping, 'target'>;
  warnings: string[];
}

const NAME_HINT = /^(name|item|item name|title|summary|task|subject)$/i;
const GROUP_HINT = /^(group|section|category|sprint|epic|phase|list)$/i;
const PARENT_HINT = /^(parent|parent item|parent name|parent key|parent id|parent task)$/i;

function samplesOf(records: SourceRecord[], index: number): string[] {
  return records.map((r) => (r.cells[index] ?? '').trim());
}

export function previewColumns(headers: string[], records: SourceRecord[], members: Member[]): ColumnPreview[] {
  return headers.map((header, index) => {
    const all = samplesOf(records, index);
    const values = all.filter(Boolean);
    const distinct = [...new Map(values.map((v) => [normalizeKey(v), v])).values()];
    const suggestedType = suggestType(header, values.slice(0, 200), members);
    const preview: ColumnPreview = {
      index,
      header,
      samples: values.slice(0, 5),
      suggestedType,
      distinctCount: distinct.length,
      emptyCount: all.length - values.length,
    };
    if (['status', 'dropdown', 'tags'].includes(suggestedType) || distinct.length <= 40) preview.distinctValues = distinct.slice(0, 40);
    if (suggestedType === 'date' && values.length) preview.dateParseRate = values.filter((v) => parseDate(v)).length / values.length;
    if (suggestedType === 'people' && values.length) {
      const byEmail = new Set(members.map((m) => m.email.toLowerCase()));
      const byName = new Set(members.map((m) => normalizeKey(m.fullName)));
      preview.peopleMatchRate =
        values.filter((v) => v.split(/[,;]/).every((p) => byEmail.has(p.trim().toLowerCase()) || byName.has(normalizeKey(p)))).length / values.length;
    }
    return preview;
  });
}

/** Default mapping for plain CSV / Excel tables and monday exports. */
export function suggestGenericMapping(
  source: ImportSource,
  headers: string[],
  columns: ColumnPreview[],
  subColumns: ColumnPreview[],
): Omit<ImportMapping, 'target'> {
  const nameColumn = Math.max(0, headers.findIndex((h) => NAME_HINT.test(h.trim())));
  const groupIdx = source === 'monday' ? -1 : headers.findIndex((h, i) => i !== nameColumn && GROUP_HINT.test(h.trim()));
  const parentIdx = source === 'monday' ? -1 : headers.findIndex((h, i) => i !== nameColumn && PARENT_HINT.test(h.trim()));
  const special = new Set([nameColumn, groupIdx, parentIdx]);
  const toMapping = (c: ColumnPreview, skip: boolean): ColumnMapping =>
    skip || (source === 'monday' && /^subitems?$/i.test(c.header.trim())) || c.distinctCount === 0
      ? { index: c.index, action: 'skip' }
      : { index: c.index, action: 'create', type: c.suggestedType, title: c.header.trim().slice(0, 255) };
  return {
    nameColumn,
    groupColumns: groupIdx >= 0 ? [groupIdx] : [],
    parentColumn: parentIdx >= 0 ? parentIdx : null,
    keyColumn: null,
    subitemFilter: null,
    dateOrder: 'auto',
    defaultGroup: 'Imported items',
    columns: columns.map((c) => toMapping(c, special.has(c.index))),
    ...subitemDefaults(subColumns, toMapping),
  };
}

function subitemDefaults(
  subColumns: ColumnPreview[],
  toMapping: (c: ColumnPreview, skip: boolean) => ColumnMapping,
): Pick<ImportMapping, 'subitemColumns' | 'subitemNameColumn'> {
  if (subColumns.length === 0) return {};
  const nameIdx = Math.max(0, subColumns.findIndex((c) => NAME_HINT.test(c.header.trim())));
  return { subitemNameColumn: nameIdx, subitemColumns: subColumns.map((c) => toMapping(c, c.index === nameIdx)) };
}

/** Validates a client-submitted mapping against the import's headers. Returns error messages. */
export function validateMapping(mapping: ImportMapping, headers: string[], subHeaders: string[]): string[] {
  const errors: string[] = [];
  const inRange = (i: number | null | undefined, list = headers) => i === null || i === undefined || (Number.isInteger(i) && i >= 0 && i < list.length);
  if (!inRange(mapping.nameColumn) || mapping.nameColumn === undefined) errors.push('nameColumn is out of range');
  for (const g of mapping.groupColumns ?? []) if (!inRange(g)) errors.push(`groupColumns entry ${g} is out of range`);
  if (!inRange(mapping.parentColumn)) errors.push('parentColumn is out of range');
  if (!inRange(mapping.keyColumn)) errors.push('keyColumn is out of range');
  if (mapping.subitemFilter && !inRange(mapping.subitemFilter.column)) errors.push('subitemFilter.column is out of range');
  if (mapping.subitemNameColumn !== undefined && subHeaders.length && !inRange(mapping.subitemNameColumn, subHeaders)) {
    errors.push('subitemNameColumn is out of range');
  }
  const check = (list: ColumnMapping[], hdrs: string[], label: string) => {
    const seen = new Set<number>();
    for (const c of list) {
      if (!inRange(c.index, hdrs)) errors.push(`${label}: index ${c.index} is out of range`);
      if (seen.has(c.index)) errors.push(`${label}: index ${c.index} is mapped twice`);
      seen.add(c.index);
      for (const m of c.mergeIndexes ?? []) if (!inRange(m, hdrs)) errors.push(`${label}: merge index ${m} is out of range`);
      if (c.action === 'create') {
        if (!c.type || !(IMPORTABLE_TYPES as readonly string[]).includes(c.type)) errors.push(`${label}: column ${c.index} needs an importable type`);
        if (!c.title?.trim()) errors.push(`${label}: column ${c.index} needs a title`);
      }
      if (c.action === 'map' && !c.columnId) errors.push(`${label}: column ${c.index} needs a columnId to map onto`);
      if (c.valueMap !== undefined) {
        const entries = c.valueMap && typeof c.valueMap === 'object' && !Array.isArray(c.valueMap) ? Object.entries(c.valueMap) : null;
        if (!entries || entries.length > 1000 || entries.some(([k, v]) => typeof v !== 'string' || k.length > 500 || v.length > 500)) {
          errors.push(`${label}: column ${c.index} has an invalid valueMap (up to 1000 string → string entries)`);
        }
      }
    }
  };
  check(mapping.columns ?? [], headers, 'columns');
  if (mapping.subitemColumns) check(mapping.subitemColumns, subHeaders, 'subitemColumns');
  return errors;
}

/** The value of a (possibly merged) source column for one record. */
export function cellValue(
  record: SourceRecord,
  index: number,
  mergeIndexes: number[] | undefined,
  listType: boolean,
  valueMap?: Record<string, string>,
): string {
  const indexes = [index, ...(mergeIndexes ?? [])];
  const values = indexes.map((i) => (record.cells[i] ?? '').trim()).filter(Boolean);
  const raw = values.length <= 1 ? (values[0] ?? '') : listType ? [...new Set(values)].join(', ') : values[values.length - 1];
  return raw && valueMap ? remapValue(raw, valueMap, listType) : raw;
}

const lookups = new WeakMap<Record<string, string>, Map<string, string>>();

/** Applies a column's `valueMap` (see ColumnMapping) to one cell. */
export function remapValue(raw: string, valueMap: Record<string, string>, listType: boolean): string {
  let lookup = lookups.get(valueMap);
  if (!lookup) {
    lookup = new Map(Object.entries(valueMap).map(([from, to]) => [normalizeKey(from), String(to).trim()]));
    lookups.set(valueMap, lookup);
  }
  const one = (v: string) => lookup.get(normalizeKey(v)) ?? v;
  if (!listType) return one(raw);
  const parts = raw
    .split(/[,;\n]/)
    .map((p) => p.trim())
    .filter(Boolean)
    .map(one)
    .filter(Boolean);
  return [...new Set(parts)].join(', ');
}

export function lastNonEmpty(record: SourceRecord, indexes: number[]): string {
  let out = '';
  for (const i of indexes) {
    const v = (record.cells[i] ?? '').trim();
    if (v) out = v;
  }
  return out;
}
