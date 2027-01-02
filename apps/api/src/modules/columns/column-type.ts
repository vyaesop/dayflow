import type { SQL } from 'drizzle-orm';
import type { FormulaValue, StaticType } from '../relations/formula/values';
import type { MirrorKind } from '../relations/mirror';

/**
 * The contract every column type implements. One `ColumnTypeDefinition` per
 * type lives in `./types/<type>.ts` and is registered in `./types/index.ts`;
 * every call site that used to `switch (column.type)` asks the
 * `ColumnTypeRegistry` (./registry.ts) instead. See
 * docs/architecture/column-types.md for how to add a type.
 *
 * Definitions must only touch their imports inside functions (never at module
 * scope): a few relation modules import the registry back, and a lazy use is
 * what keeps that cycle harmless.
 */

/** Filter/sort kind of a field; picks the operator set and the comparison semantics. */
export type FieldKind = 'text' | 'choice' | 'people' | 'date' | 'number' | 'checkbox' | 'group' | 'files' | 'relation' | 'geo';

/** A column as the read paths see it. */
export interface QueryColumn {
  id: string;
  type: string;
  title: string;
  settings: unknown;
  position: number;
  scope?: string;
}

/** An item as the read paths see it (board payload shape). */
export interface QueryItem {
  id: string;
  name: string;
  position: number;
  values: Record<string, unknown>;
  serial?: number;
  createdAt?: string;
  updatedAt?: string;
  groupId?: string;
  /** 1-based index in board order; stamped by `applyView`. */
  autoNumber?: number;
}

export interface QueryContext {
  userId: string | null;
  now: Date;
  /** Display names by user id — and by team id, for team assignments in People cells. */
  memberNames?: Record<string, string>;
  /**
   * The current user's teams: the dynamic `me` in a People filter also
   * matches items assigned to one of them ("assigned to me" counts teams).
   */
  teamIds?: string[];
  /**
   * How date presets resolve for the requester (see common/ethiopian-calendar):
   * `ethiopian` makes "this month" the current EC month (Pagume included),
   * quarters/years EC ones. Default Gregorian, weeks from Monday, process-local day.
   */
  calendar?: 'gregorian' | 'ethiopian';
  weekStart?: 'monday' | 'sunday' | 'saturday';
  /** IANA zone that decides "today"; absent = the API process's local day. */
  timeZone?: string;
}

export interface StatusLabel {
  id: string;
  label: string;
  color: string;
  isDone: boolean;
}

export interface DropdownOption {
  id: string;
  label: string;
  color?: string;
}

/** Column settings as stored in `columns.settings`. */
export interface ColumnSettings {
  labels?: StatusLabel[];
  options?: DropdownOption[];
  /** Rating columns: the number of stars (1..10, default 5). */
  max?: number;
  /** Number columns: display unit and formatting. */
  unit?: string;
  unitPosition?: 'prefix' | 'suffix';
  decimals?: number;
  /** Footer summary mode; `none` hides the footer. */
  summary?: 'sum' | 'avg' | 'min' | 'max' | 'count' | 'none';
  /** Free-text help shown in column menus. */
  description?: string;
  /**
   * Relation/computed columns (dependency, connect_boards, mirror, formula,
   * progress) keep their own keys — see docs/api/relations.md.
   */
  [key: string]: unknown;
}

/** A stored (or computed) cell value. */
export type CellValue = Record<string, unknown>;

/** The comparable value of a cell for filtering, normalised per kind. */
export type FilterCell = string | number | boolean | string[] | null;

/** A sort key; `null` sorts last in both directions. */
export type SortKey = string | number | null;

/** Where a type's value lives. */
export type ColumnStorage =
  /** A `column_values` row. */
  | 'cell'
  /** Derived from the item row itself (serial, timestamps, position). */
  | 'item'
  /** Computed at read time from other tables/boards (modules/relations). */
  | 'computed'
  /** Stored as item links (modules/relations), served like a computed cell. */
  | 'links';

export type SortKeyType = 'text' | 'number' | 'date';

/** What the SQL compiler hands a definition's fragments. */
export interface SqlReadContext {
  column: QueryColumn;
  ctx: QueryContext;
  /** The `column_values.value` jsonb of this column for the current item (NULL when absent). */
  cell(): SQL;
  /** The item's auto number (1-based board order before filtering). */
  autoNumber(): SQL;
  /** `YYYY-MM-DD` of a timestamp in the API's time zone (unsupported when the database lacks it). */
  localDay(timestamp: SQL): SQL;
  /** Marks the construct unsupported (→ in-memory fallback) when ICU collations are missing. */
  requireIcu(what: string): void;
}

/**
 * SQL fragments mirroring the in-memory accessors. The compiler supplies the
 * kind-generic operator logic; a definition only says where its value is.
 * Which fragments are needed follows from the filter kind:
 * text → `text`; date → `date`; number → `number`; choice/people/files →
 * `hasIds` (+ `idProbes` for choice/people); checkbox → `checked`.
 */
export interface ColumnSqlDefinition {
  text?(r: SqlReadContext): SQL;
  date?(r: SqlReadContext): SQL;
  /** As float8, NULL when empty. */
  number?(r: SqlReadContext): SQL;
  /** "Has at least one id" (choice/people/files). */
  hasIds?(r: SqlReadContext): SQL;
  /** Containment probes matching one wanted id; OR-ed together. */
  idProbes?(r: SqlReadContext, id: string): SQL[];
  checked?(r: SqlReadContext): SQL;
  /** Geo kind: the cell's `[minLng, minLat, maxLng, maxLat]` as four float8 expressions (only read when `hasIds` holds). */
  bbox?(r: SqlReadContext): SQL[];
  /** Overrides the kind-default sort key (mirrors `filter.sortKey`). */
  sortKey?(r: SqlReadContext): { expr: SQL; type: SortKeyType };
}

/** In-memory filter/sort accessors (the specification the SQL path must match). */
export interface ColumnFilterDefinition {
  /** The filter kind; formula/mirror decide from their settings. Null: not filterable. */
  kind(column: QueryColumn): FieldKind | null;
  /** The comparable value of a cell. */
  value(cell: CellValue | null, item: QueryItem, column: QueryColumn, kind: FieldKind): FilterCell;
  /** Overrides the kind-default sort key. */
  sortKey?(value: FilterCell, column: QueryColumn, ctx: QueryContext): SortKey;
  /**
   * Choice kinds whose ids include people/team ids (e.g. an approval's
   * pending approvers): the dynamic `me` in an `is_any_of`/`is_none_of`
   * filter expands to the viewer and their teams, as it does for People.
   */
  readonly resolvesMe?: boolean;
}

/** What a formula `{column}` reference reads from this type. */
export interface ColumnFormulaDefinition {
  type(settings: Record<string, unknown>, part?: 'start' | 'end'): StaticType;
  value(args: {
    cell: CellValue | null;
    raw: unknown;
    item: { name: string; serial?: number; createdAt?: string; updatedAt?: string; autoNumber?: number };
    settings: unknown;
    part?: 'start' | 'end';
    memberNames?: Record<string, string>;
  }): FormulaValue;
}

/** How a mirror column reduces this type when it is a mirror target. */
export interface ColumnMirrorDefinition {
  kind: MirrorKind;
  /** Number-kind targets: the cell's numeric contribution. */
  number?(cell: CellValue | null): number | null;
  /** Text-kind targets: the cell's display text. */
  text?(cell: CellValue, settings: unknown): string | null;
  /** Date-kind targets: the cell's span. */
  span?(cell: CellValue): { from: string; to: string } | null;
}

/**
 * What `prepareSettings` may look up: the account and board a column is
 * saved on. Implemented by the column write path (BoardWritesService).
 */
export interface ColumnSettingsEnv {
  accountId: string;
  boardId: string;
  scope: string;
  /** The column being updated; undefined on create. */
  columnId?: string;
  /** The organisation's default currency (Settings → Locale), e.g. `ETB`. */
  defaultCurrency(): Promise<string>;
  /** Columns of the board (both scopes). */
  boardColumns(): Promise<Array<{ id: string; type: string; title: string; scope: string }>>;
  /** Of `userIds`, the active members of the account. */
  activeMemberIds(userIds: string[]): Promise<Set<string>>;
  /** Of `teamIds`, the teams of the account. */
  accountTeamIds(teamIds: string[]): Promise<Set<string>>;
}

export interface ColumnCapabilities {
  /** Cells can be written through the cell endpoints. */
  editable: boolean;
  /** View filters may use it (it has a filter kind). */
  filterable: boolean;
  /** View sorts produce a key for it. */
  sortable: boolean;
  /** Can drive kanban lanes (`laneColumnId`). */
  groupable: boolean;
  /** Is a date the calendar/timeline/dependency logic can schedule on (`dateColumnId`, formula `#start`/`#end`). */
  schedulable: boolean;
}

export interface ColumnTypeDefinition {
  /** The `column_type` enum value. */
  readonly id: string;
  readonly storage: ColumnStorage;
  readonly capabilities: ColumnCapabilities;

  /** Settings of a newly created column (no settings sent). */
  defaultSettings?(): ColumnSettings;
  /**
   * Type-specific settings keys, validated; unknown keys dropped. The common
   * keys (`summary`, `description`) are handled by the registry.
   */
  normalizeSettings?(input: Record<string, unknown>): ColumnSettings;
  /**
   * Settings checks that need the database (referenced users, teams and
   * columns exist; organisation defaults). Runs after `normalizeSettings` /
   * `defaultSettings` when a column is created or its settings change;
   * throws BadRequestException.
   */
  prepareSettings?(settings: ColumnSettings, env: ColumnSettingsEnv): Promise<ColumnSettings>;
  /**
   * Validates and canonicalises a written cell (`raw` is never null/undefined
   * here). Returns null to clear the cell; throws BadRequestException.
   * Read-only types throw.
   */
  normalizeValue(raw: unknown, settings: ColumnSettings): CellValue | null;

  /** Null: not filterable or sortable. */
  readonly filter: ColumnFilterDefinition | null;
  /**
   * SQL fragments, or `'in-memory'` when the values only exist at read time:
   * a view that filters or sorts on it is evaluated by `applyView` instead.
   */
  readonly sql: ColumnSqlDefinition | 'in-memory';

  /** The cell flattened to one string (CSV export, Excel, automation templates). `cell` is null when empty. */
  display(cell: CellValue | null, column: QueryColumn, item: QueryItem, ctx: QueryContext): string;
  /** Excel: a native number for the cell, or null to use `display`. */
  exportNumber?(cell: CellValue | null): number | null;
  /** Excel: the number format of an `exportNumber` cell (e.g. `#,##0.00 "ETB"`), or null for the default. */
  exportFormat?(cell: CellValue | null, column: QueryColumn): string | null;
  /**
   * Full-text search: the jsonb key holding searchable text. Only `text` is
   * indexed (column_values_text_search_idx), so that is the only valid key.
   */
  readonly searchKey?: 'text';

  readonly formula?: ColumnFormulaDefinition;
  readonly mirror?: ColumnMirrorDefinition;

  /** Move to another board / duplicate. */
  readonly transfer: {
    /** False: carries no movable data (read-only/computed), never mapped. */
    mapped: boolean;
    /** Translates a cell across two columns' settings; default copies verbatim. */
    remapValue?(value: CellValue, sourceSettings: unknown, targetSettings: unknown): CellValue | null;
    /** Settings of a duplicated column with column/board ids remapped; default copies verbatim. */
    remapSettings?(settings: unknown, columnIdMap: Map<string, string>, boardIdMap: Map<string, string>): unknown;
  };
}
