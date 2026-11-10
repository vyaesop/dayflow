import { sql, type SQL } from 'drizzle-orm';
import { items } from '../../db/schema';
import {
  fieldKind,
  isDatePreset,
  operatorsFor,
  resolveDateRange,
  type FilterRule,
  type QueryColumn,
  type QueryContext,
  type SortRule,
  type ViewConfig,
} from '../boards/view-query';

/**
 * The saved-view engine (`view-query.ts`) compiled to SQL.
 *
 * `applyView` is the specification: for any board and any validated
 * `ViewConfig`, the SQL produced here must keep exactly the items `applyView`
 * keeps, in exactly its order. The integration suite checks that with a
 * differential test over random boards and random configs
 * (test/integration/query-differential.int.ts). Every rule from the header of
 * `view-query.ts` carries over:
 *
 * - Negative operators are true for an empty cell, positive ones false. A
 *   rule under NOT is wrapped in `coalesce(…, false)` so SQL's three-valued
 *   logic cannot flip it; positive rules stay strict (see `positive`) so the
 *   indexes apply.
 * - Text compares case-insensitively with Unicode case mapping. Postgres'
 *   `lower()` follows the database's ctype (ASCII-only under `C`), so text is
 *   lowered under the ICU root collation, which maps case like JS
 *   `toLowerCase()`. Sorting text uses the same collation, which orders like
 *   `localeCompare()`.
 * - Dates are `YYYY-MM-DD` strings compared bytewise (`collate "C"`), like JS
 *   string comparison. `creation_log`/`last_updated` reduce the timestamp to
 *   the calendar day in the API process's time zone, as `formatLocalDay` does.
 * - `auto_number` is the 1-based position in board order before filtering;
 *   the caller supplies it as a window function over the whole board.
 * - Sorts put missing values last in both directions and fall back to the
 *   item position, then the id (JS sort is stable; the id only orders exact
 *   position ties deterministically).
 *
 * The compiler relies on one invariant the write path guarantees
 * (`column-values.ts` canonicalises every stored cell): a key holds its
 * documented JSON type — `labelId` a string, `optionIds`/`userIds`/`fileIds`
 * arrays of strings, `number`/`rating` finite numbers. `applyView` tolerates
 * malformed cells by treating them as empty; the SQL guards the cheap cases
 * with `jsonb_typeof` but does not re-validate array elements.
 *
 * What cannot be compiled is reported, never approximated: `compileView`
 * returns `{ ok: false, reason }` and the caller evaluates the view in memory
 * instead (see BoardItemsService). That happens when the database lacks ICU
 * collations or does not know the API's time zone, and for the relation and
 * computed column types (connect boards, dependency, mirror, formula,
 * progress, time tracking): their values are computed at read time from
 * links, other boards and time entries (modules/relations), so a view that
 * filters or sorts on one is evaluated by `applyView` over the computed
 * board payload.
 */

export interface SqlCapabilities {
  /** The `und-x-icu` collation exists (Postgres built with ICU). */
  icu: boolean;
  /** IANA zone of the API process when Postgres knows it, else null. */
  timeZone: string | null;
}

/** Where the compiled SQL reads things from; supplied by the query builder. */
export interface ViewSqlRefs {
  /** The `column_values.value` jsonb of `columnId` for the current item (NULL when absent). */
  cell(columnId: string): SQL;
  /** The item's auto number (1-based board order before filtering). */
  autoNumber(): SQL;
}

export type SortKeyType = 'text' | 'number' | 'date';

export interface CompiledSortKey {
  expr: SQL;
  direction: 'asc' | 'desc';
  type: SortKeyType;
}

export interface CompiledView {
  where: SQL;
  /** The view's sort keys only; the position/id tiebreak is appended by `orderBy`. */
  sortKeys: CompiledSortKey[];
}

export type CompileResult = { ok: true; view: CompiledView } | { ok: false; reason: string };

const ICU = sql.raw('"und-x-icu"');
const TRUE = sql`true`;
const FALSE = sql`false`;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

/** Thrown inside the compiler when a construct has no exact SQL form; becomes `{ ok: false }`. */
class Unsupported extends Error {}

/** Mirrors relations/computed.ts COMPUTED_COLUMN_TYPES (kept literal to avoid a module cycle). */
const READ_TIME_TYPES = new Set(['connect_boards', 'dependency', 'mirror', 'formula', 'progress', 'time_tracking']);

function assertStored(column: QueryColumn | undefined): void {
  if (column && READ_TIME_TYPES.has(column.type)) {
    throw new Unsupported(`${column.type} values are computed at read time, not stored`);
  }
}

function lowerIcu(text: SQL): SQL {
  return sql`lower((${text}) collate ${ICU})`;
}

function isNotEmptyText(text: SQL): SQL {
  return sql`coalesce(${text}, '') <> ''`;
}

function isEmptyText(text: SQL): SQL {
  return sql`coalesce(${text}, '') = ''`;
}

/** Length of a jsonb array of ids, 0 for anything that is not an array. */
function arrayLength(json: SQL): SQL {
  return sql`(case when jsonb_typeof(${json}) = 'array' then jsonb_array_length(${json}) else 0 end)`;
}

/**
 * NULL → false. Needed only where a result is negated: NOT NULL is NULL, so
 * "not any of" over an empty cell would otherwise drop a row `applyView`
 * keeps.
 */
function bool(expr: SQL): SQL {
  return sql`coalesce((${expr}), false)`;
}

/**
 * A rule in positive position: returned as-is, NULL standing for false.
 * That is exact because the WHERE clause combines rules with AND/OR only,
 * and Kleene logic is monotone — an unknown input can never turn the whole
 * condition true where a false one would not. Keeping the predicate strict
 * matters: Postgres then reduces the LEFT JOIN on the cell to an inner join
 * and can drive the query from the jsonb GIN / date index.
 */
function positive(expr: SQL): SQL {
  return sql`(${expr})`;
}

function or(parts: SQL[]): SQL {
  if (parts.length === 0) return FALSE;
  return sql`(${sql.join(parts, sql` or `)})`;
}

function and(parts: SQL[]): SQL {
  if (parts.length === 0) return TRUE;
  return sql`(${sql.join(parts, sql` and `)})`;
}

function stringArray(v: unknown): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : [];
}

function columnById(field: string, columns: QueryColumn[]): QueryColumn | undefined {
  return columns.find((c) => c.id === field);
}

/** The JSON key holding a text-kind column's string. */
const TEXT_KEY: Record<string, string> = {
  text: 'text',
  long_text: 'text',
  email: 'email',
  phone: 'phone',
  link: 'url',
  location: 'address',
};

/** The JSON key holding a choice/people/files column's id list (status is a single `labelId`). */
const ID_LIST_KEY: Record<string, string> = {
  dropdown: 'optionIds',
  tags: 'optionIds',
  people: 'userIds',
  vote: 'userIds',
  files: 'fileIds',
};

class Compiler {
  constructor(
    private readonly columns: QueryColumn[],
    private readonly ctx: QueryContext,
    private readonly caps: SqlCapabilities,
    private readonly refs: ViewSqlRefs,
  ) {}

  private requireIcu(what: string): void {
    if (!this.caps.icu) throw new Unsupported(`${what} needs ICU collations, which this database lacks`);
  }

  private localDay(timestamp: SQL): SQL {
    if (!this.caps.timeZone) {
      throw new Unsupported('creation log / last updated need the API time zone, which this database does not know');
    }
    return sql`to_char(${timestamp} at time zone ${this.caps.timeZone}, 'YYYY-MM-DD')`;
  }

  /** The text a text-kind field compares on (`name` or a text column). */
  private textOf(field: string, column: QueryColumn | undefined): SQL {
    if (field === 'name') return sql`${items.name}`;
    const key = TEXT_KEY[column!.type];
    return sql`(${this.refs.cell(column!.id)} ->> ${sql.raw(`'${key}'`)})`;
  }

  /** The `YYYY-MM-DD` string a date-kind column compares on. */
  private dateOf(column: QueryColumn): SQL {
    switch (column.type) {
      case 'date':
        return sql`(${this.refs.cell(column.id)} ->> 'date')`;
      case 'timeline':
        return sql`(${this.refs.cell(column.id)} ->> 'from')`;
      case 'creation_log':
        return this.localDay(sql`${items.createdAt}`);
      case 'last_updated':
        return this.localDay(sql`${items.updatedAt}`);
      default:
        throw new Unsupported(`no date reading for ${column.type}`);
    }
  }

  /** The number a number-kind column compares on, as float8 (NULL when empty). */
  private numberOf(column: QueryColumn): SQL {
    switch (column.type) {
      case 'number':
      case 'rating': {
        const v = this.refs.cell(column.id);
        const key = sql.raw(`'${column.type}'`);
        return sql`(case when jsonb_typeof(${v} -> ${key}) = 'number' then (${v} ->> ${key})::float8 end)`;
      }
      case 'item_id':
        return sql`(${items.serial})::float8`;
      case 'auto_number':
        return sql`(${this.refs.autoNumber()})::float8`;
      default:
        throw new Unsupported(`no number reading for ${column.type}`);
    }
  }

  /** "Has at least one id" for choice/people/files columns. */
  private hasIds(column: QueryColumn): SQL {
    const v = this.refs.cell(column.id);
    if (column.type === 'status') return sql`(jsonb_typeof(${v} -> 'labelId') = 'string')`;
    const key = sql.raw(`'${ID_LIST_KEY[column.type]}'`);
    // People cells may assign teams too (`teamIds`), mirroring view-query.ts.
    if (column.type === 'people') {
      return sql`(${arrayLength(sql`(${v} -> ${key})`)} > 0 or ${arrayLength(sql`(${v} -> 'teamIds')`)} > 0)`;
    }
    return sql`(${arrayLength(sql`(${v} -> ${key})`)} > 0)`;
  }

  /** True when the cell is empty in the `isEmptyCell` sense. */
  private isEmpty(field: string, column: QueryColumn | undefined, kind: string): SQL {
    switch (kind) {
      case 'text':
        return isEmptyText(this.textOf(field, column));
      case 'choice':
      case 'people':
      case 'files':
        return sql`not ${bool(this.hasIds(column!))}`;
      case 'date':
        return isEmptyText(this.dateOf(column!));
      case 'number':
        return sql`(${this.numberOf(column!)} is null)`;
      default:
        // checkbox (false is a value) and group (always set) are never empty.
        return FALSE;
    }
  }

  /** "Any of `wanted` is among the cell's ids"; NULL for an absent cell (see `positive`). */
  private overlaps(field: string, column: QueryColumn | undefined, wanted: string[]): SQL {
    if (wanted.length === 0) return FALSE;
    if (field === 'group') {
      return positive(sql`${items.groupId}::text = any(${sql.param(wanted)}::text[])`);
    }
    const v = this.refs.cell(column!.id);
    // Containment keeps these on the jsonb_path_ops GIN index.
    const probes = wanted.flatMap((id) => {
      const doc = column!.type === 'status' ? { labelId: id } : { [ID_LIST_KEY[column!.type]]: [id] };
      const probe = sql`${v} @> ${JSON.stringify(doc)}::jsonb`;
      // A wanted id may also be a team assigned in a People cell.
      return column!.type === 'people' ? [probe, sql`${v} @> ${JSON.stringify({ teamIds: [id] })}::jsonb`] : [probe];
    });
    return or(probes);
  }

  rule(rule: Pick<FilterRule, 'field' | 'operator' | 'value'>): SQL {
    const kind = fieldKind(rule.field, this.columns);
    if (!kind) return FALSE;
    if (!operatorsFor(kind).includes(rule.operator)) return FALSE;
    const column = columnById(rule.field, this.columns);
    assertStored(column);
    const op = rule.operator;

    if (op === 'is_empty') return bool(this.isEmpty(rule.field, column, kind));
    if (op === 'is_not_empty') return sql`not ${bool(this.isEmpty(rule.field, column, kind))}`;

    switch (kind) {
      case 'text': {
        this.requireIcu('Text filters');
        if (typeof rule.value !== 'string') return FALSE;
        const needle = rule.value.toLowerCase();
        const text = this.textOf(rule.field, column);
        const hay = lowerIcu(text);
        switch (op) {
          case 'contains':
            return positive(sql`${isNotEmptyText(text)} and strpos(${hay}, ${needle}) > 0`);
          case 'not_contains':
            return positive(sql`${isEmptyText(text)} or strpos(${hay}, ${needle}) = 0`);
          case 'is':
            return positive(sql`${isNotEmptyText(text)} and ${hay} = ${needle}`);
          case 'is_not':
            return positive(sql`${isEmptyText(text)} or ${hay} <> ${needle}`);
          default:
            return FALSE;
        }
      }

      case 'choice':
      case 'people':
      case 'group': {
        if (!Array.isArray(rule.value)) return FALSE;
        const ids = stringArray(rule.value);
        const wanted = kind === 'people' ? this.resolvePeople(ids) : ids;
        const overlap = this.overlaps(rule.field, column, wanted);
        if (op === 'is_any_of') return overlap;
        if (op === 'is_none_of') return sql`not ${bool(overlap)}`;
        return FALSE;
      }

      case 'date': {
        const day = this.dateOf(column!);
        const c = sql`(${day}) collate "C"`;
        let test: SQL;
        if (op === 'is_between') {
          if (!Array.isArray(rule.value) || rule.value.length !== 2) return FALSE;
          const [from, to] = rule.value;
          if (typeof from !== 'string' || typeof to !== 'string') return FALSE;
          test = sql`${c} >= ${from} and ${c} <= ${to}`;
        } else {
          const target = dateTarget(rule.value, this.ctx.now);
          if (!target) return FALSE;
          if (op === 'is') test = sql`${c} >= ${target.from} and ${c} <= ${target.to}`;
          else if (op === 'is_before') test = sql`${c} < ${target.from}`;
          else if (op === 'is_after') test = sql`${c} > ${target.to}`;
          else return FALSE;
        }
        // Every date comparison is false for an empty cell.
        return positive(sql`${isNotEmptyText(day)} and ${test}`);
      }

      case 'number': {
        const expected = typeof rule.value === 'number' && Number.isFinite(rule.value) ? rule.value : null;
        if (expected === null) return FALSE;
        const n = this.numberOf(column!);
        const e = sql`${expected}::float8`;
        switch (op) {
          case 'eq':
            return positive(sql`${n} = ${e}`);
          case 'neq':
            // Empty counts as "not equal".
            return positive(sql`${n} is null or ${n} <> ${e}`);
          case 'gt':
            return positive(sql`${n} > ${e}`);
          case 'gte':
            return positive(sql`${n} >= ${e}`);
          case 'lt':
            return positive(sql`${n} < ${e}`);
          case 'lte':
            return positive(sql`${n} <= ${e}`);
          default:
            return FALSE;
        }
      }

      case 'checkbox': {
        const checked = sql`${this.refs.cell(column!.id)} -> 'checked' = 'true'::jsonb`;
        if (op === 'is_checked') return positive(checked);
        if (op === 'is_not_checked') return sql`not ${bool(checked)}`;
        return FALSE;
      }

      default:
        // files: only the emptiness operators exist, handled above.
        return FALSE;
    }
  }

  private resolvePeople(ids: string[]): string[] {
    const out: string[] = [];
    for (const id of ids) {
      if (id === 'me') {
        if (this.ctx.userId) out.push(this.ctx.userId);
        if (this.ctx.teamIds) out.push(...this.ctx.teamIds);
      } else {
        out.push(id);
      }
    }
    return out;
  }

  /** Mirrors `sortKey`; null when the field never yields a key (dropped, as JS skips all-null keys). */
  sortKey(rule: SortRule): CompiledSortKey | null {
    const direction = rule.direction;
    switch (rule.field) {
      case 'name':
        this.requireIcu('Sorting by name');
        return { expr: lowerIcu(sql`${items.name}`), direction, type: 'text' };
      case 'created_at':
        // ISO strings compare like the timestamp truncated to the millisecond.
        return { expr: sql`floor(extract(epoch from ${items.createdAt}) * 1000)::float8`, direction, type: 'number' };
      case 'updated_at':
        return { expr: sql`floor(extract(epoch from ${items.updatedAt}) * 1000)::float8`, direction, type: 'number' };
      case 'serial':
        return { expr: sql`(${items.serial})::float8`, direction, type: 'number' };
    }

    const column = columnById(rule.field, this.columns);
    if (!column) return null;
    assertStored(column);
    const kind = fieldKind(rule.field, this.columns);
    if (!kind) return null;
    const v = () => this.refs.cell(column.id);

    switch (column.type) {
      case 'status': {
        const ids = labelIds(column);
        return {
          expr: sql`(case when jsonb_typeof(${v()} -> 'labelId') = 'string' then coalesce(array_position(${sql.param(ids)}::text[], ${v()} ->> 'labelId') - 1, ${ids.length})::float8 end)`,
          direction,
          type: 'number',
        };
      }
      case 'dropdown':
      case 'tags': {
        const ids = optionIds(column);
        return {
          expr: sql`(case when ${this.hasIds(column)} then coalesce(array_position(${sql.param(ids)}::text[], ${v()} -> 'optionIds' ->> 0) - 1, ${ids.length})::float8 end)`,
          direction,
          type: 'number',
        };
      }
      case 'people':
      case 'vote': {
        this.requireIcu('Sorting by people');
        // JS sorts on the first of [...userIds, ...teamIds] (teams only on People cells).
        const first =
          column.type === 'people'
            ? sql`coalesce(${v()} -> 'userIds' ->> 0, ${v()} -> 'teamIds' ->> 0)`
            : sql`(${v()} -> 'userIds' ->> 0)`;
        const names = JSON.stringify(this.ctx.memberNames ?? {});
        return {
          expr: sql`(case when ${this.hasIds(column)} then ${lowerIcu(sql`coalesce(${names}::jsonb ->> ${first}, ${first})`)} end)`,
          direction,
          type: 'text',
        };
      }
      case 'checkbox':
        // Unchecked is a value, not a gap.
        return {
          expr: sql`(case when ${bool(sql`${v()} -> 'checked' = 'true'::jsonb`)} then 0 else 1 end)::float8`,
          direction,
          type: 'number',
        };
      case 'files':
        return { expr: sql`nullif(${arrayLength(sql`(${v()} -> 'fileIds')`)}, 0)::float8`, direction, type: 'number' };
    }

    switch (kind) {
      case 'text':
        this.requireIcu('Sorting by text');
        return { expr: lowerIcu(sql`nullif(${this.textOf(rule.field, column)}, '')`), direction, type: 'text' };
      case 'date':
        return { expr: sql`(nullif(${this.dateOf(column)}, '') collate "C")`, direction, type: 'date' };
      case 'number':
        return { expr: this.numberOf(column), direction, type: 'number' };
      default:
        return null;
    }
  }
}

function labelIds(column: QueryColumn): Array<string | null> {
  const labels = (column.settings as { labels?: unknown } | null)?.labels;
  if (!Array.isArray(labels)) return [];
  return labels.map((l) => (typeof (l as { id?: unknown })?.id === 'string' ? (l as { id: string }).id : null));
}

function optionIds(column: QueryColumn): Array<string | null> {
  const options = (column.settings as { options?: unknown } | null)?.options;
  if (!Array.isArray(options)) return [];
  return options.map((o) => (typeof (o as { id?: unknown })?.id === 'string' ? (o as { id: string }).id : null));
}

/** A preset or a literal `YYYY-MM-DD` as an inclusive range; null for anything else (mirrors view-query). */
export function dateTarget(value: unknown, now: Date): { from: string; to: string } | null {
  if (isDatePreset(value)) return resolveDateRange(value, now);
  if (typeof value === 'string' && ISO_DATE.test(value)) return { from: value, to: value };
  return null;
}

/** Fields of a config that need the auto-number window (it scans the whole board, so only join it when used). */
export function usesAutoNumber(config: ViewConfig, columns: QueryColumn[]): boolean {
  const isAuto = (field: string) => columnById(field, columns)?.type === 'auto_number';
  return (config.filters?.rules ?? []).some((r) => isAuto(r.field)) || (config.sort ?? []).some((s) => isAuto(s.field));
}

/** Column ids whose cells a config reads (filters and sort), in first-use order. */
export function referencedColumnIds(config: ViewConfig, columns: QueryColumn[]): string[] {
  const out: string[] = [];
  const known = new Set(columns.map((c) => c.id));
  for (const field of [...(config.filters?.rules ?? []).map((r) => r.field), ...(config.sort ?? []).map((s) => s.field)]) {
    if (known.has(field) && !out.includes(field)) out.push(field);
  }
  return out;
}

/**
 * Compiles a validated view config. `refs` decides how cells are reached
 * (the paged reader LEFT JOINs one `column_values` alias per referenced
 * column).
 */
export function compileView(
  config: ViewConfig,
  columns: QueryColumn[],
  ctx: QueryContext,
  caps: SqlCapabilities,
  refs: ViewSqlRefs,
): CompileResult {
  const compiler = new Compiler(columns, ctx, caps, refs);
  try {
    const rules = config.filters?.rules ?? [];
    const parts = rules.map((r) => compiler.rule(r));
    const where = rules.length === 0 ? TRUE : config.filters?.conjunction === 'or' ? or(parts) : and(parts);
    const sortKeys = (config.sort ?? []).map((s) => compiler.sortKey(s)).filter((k): k is CompiledSortKey => k !== null);
    return { ok: true, view: { where, sortKeys } };
  } catch (err) {
    if (err instanceof Unsupported) return { ok: false, reason: err.message };
    throw err;
  }
}

/** A key value as carried in a cursor: what `json_build_array` returned for it. */
export type KeyValue = string | number | null;

function castKey(value: string | number, type: SortKeyType): SQL {
  if (type === 'number') return sql`${value}::float8`;
  if (type === 'date') return sql`(${value}::text collate "C")`;
  return sql`(${value}::text collate ${ICU})`;
}

/**
 * ORDER BY for a compiled view: the sort keys (missing values last in both
 * directions), then position, then id.
 */
export function orderBy(keys: CompiledSortKey[]): SQL[] {
  return [
    ...keys.map((k) => (k.direction === 'desc' ? sql`${k.expr} desc nulls last` : sql`${k.expr} asc nulls last`)),
    sql`${items.position} asc`,
    sql`${items.id} asc`,
  ];
}

/**
 * Keyset predicate: rows strictly after `after` in `orderBy(keys)` order.
 * `after` holds one value per sort key followed by the position and the id.
 *
 * Mixed directions and NULLS LAST rule out a row-value comparison, so it
 * expands to the textbook OR-chain: (k1 > c1) or (k1 = c1 and k2 > c2) or …,
 * where "after NULL" is impossible (NULLs are last and equal to each other)
 * and every non-NULL value comes before NULL. Without view sort keys it is
 * the plain `(position, id) > (…)` the paging index can seek on.
 */
export function keysetAfter(keys: CompiledSortKey[], after: KeyValue[]): SQL {
  if (after.length !== keys.length + 2) throw new Error('Cursor keys do not match the sort');
  const position = after[keys.length];
  const id = after[keys.length + 1];
  if (typeof position !== 'number' || typeof id !== 'string') throw new Error('Cursor keys do not match the sort');
  const tail = sql`(${items.position}, ${items.id}) > (${position}::float8, ${id}::uuid)`;
  if (keys.length === 0) return tail;

  const equal = (k: CompiledSortKey, c: KeyValue) => (c === null ? sql`${k.expr} is null` : sql`${k.expr} = ${castKey(c, k.type)}`);
  const beyond = (k: CompiledSortKey, c: KeyValue): SQL | null => {
    if (c === null) return null;
    const cmp = k.direction === 'desc' ? sql`<` : sql`>`;
    return sql`(${k.expr} ${cmp} ${castKey(c, k.type)} or ${k.expr} is null)`;
  };

  const branches: SQL[] = [];
  for (let i = 0; i < keys.length; i++) {
    const step = beyond(keys[i], after[i]);
    if (step) branches.push(and([...keys.slice(0, i).map((k, j) => equal(k, after[j])), step]));
  }
  branches.push(and([...keys.map((k, j) => equal(k, after[j])), tail]));
  return or(branches);
}

/** The sort-key values of a row, for the next cursor: `json_build_array(k…, position, id)`. */
export function keyTuple(keys: CompiledSortKey[]): SQL<KeyValue[]> {
  // Arguments of one call may not carry different explicit collations (ICU
  // text next to "C" dates), and the values are the same strings either way.
  const values = keys.map((k) => (k.type === 'number' ? k.expr : sql`((${k.expr}) collate "default")`));
  return sql<KeyValue[]>`json_build_array(${sql.join([...values, sql`${items.position}`, sql`${items.id}`], sql`, `)})`;
}
