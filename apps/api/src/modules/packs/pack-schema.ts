import { z } from 'zod';
import { SORT_META_FIELDS } from '../boards/view-query';
import { columnTypes } from '../columns/registry';
import { remapRelationSettings } from '../relations/relations-transfer';
import { FEATURES, settingsPatchSchema, type Feature } from '../settings/settings.schema';

/**
 * The solution-pack format, version 1 (docs/api/solution-packs.md).
 *
 * A pack is an organisation's setup as data: workspaces, boards, columns,
 * views, workflows, automations, teams and a settings fragment. Everything
 * refers to everything else through **pack-local keys**, never database ids;
 * install maps keys to fresh ids, export maps ids back to keys.
 *
 * Pure: no Nest, no database. The installer and the exporter share it.
 */

export const PACK_FORMAT = 'dayflow.pack';
export const PACK_FORMAT_VERSION = 1;
/** The platform version packs are checked against (`manifest.minPlatformVersion`). */
export const PLATFORM_VERSION = '0.1.0';

/** Pack-local key: what references use. Never starts with `@` (reserved for formula pseudo-references). */
export const KEY = /^[A-Za-z0-9][A-Za-z0-9_.:-]{0,79}$/;
const SEMVER = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/;
const PACK_ID = /^[a-z0-9][a-z0-9_.-]{1,79}$/;

const key = z.string().regex(KEY, 'must be a pack key (letters, digits, _ . : -; at most 80)');
const jsonObject = z.record(z.string(), z.unknown());

export const manifestSchema = z
  .object({
    id: z.string().regex(PACK_ID, 'must be lower-case letters, digits, _ . -'),
    name: z.string().trim().min(1).max(120),
    version: z.string().regex(SEMVER, 'must be a semantic version (1.2.3)'),
    description: z.string().max(2000).default(''),
    author: z.string().max(200).default(''),
    minPlatformVersion: z.string().regex(SEMVER).optional(),
    requiredFeatures: z.array(z.enum(FEATURES)).max(FEATURES.length).default([]),
    locales: z.array(z.string().min(2).max(10)).max(20).default(['en']),
    /** `template`: a single-board pack shown in the board template gallery. */
    kind: z.enum(['solution', 'template']).default('solution'),
    icon: z.string().max(40).default('grid'),
    accentColor: z.string().max(40).default('indigo'),
    /** Gallery order (ascending). */
    sortOrder: z.number().int().default(100),
  })
  .strict();

const folderSchema = z
  .object({ key, name: z.string().trim().min(1).max(200), color: z.string().max(40).optional(), parent: key.optional() })
  .strict();

const workspaceSchema = z
  .object({
    key,
    name: z.string().trim().min(1).max(200),
    description: z.string().max(2000).optional(),
    kind: z.enum(['open', 'closed']).default('open'),
    folders: z.array(folderSchema).max(100).default([]),
  })
  .strict();

const teamSchema = z
  .object({ key, name: z.string().trim().min(1).max(200), description: z.string().max(2000).optional(), color: z.string().max(40).optional() })
  .strict();

const columnSchema = z
  .object({
    key,
    /** Any registered column type id (validated against the registry, not a fixed list). */
    type: z.string().min(1).max(60),
    title: z.string().trim().min(1).max(200),
    scope: z.enum(['items', 'subitems']).default('items'),
    /** The type's settings; references to other columns/boards are pack keys (see docs). */
    settings: jsonObject.optional(),
    width: z.number().positive().max(2000).optional(),
  })
  .strict();

const groupSchema = z.object({ key, title: z.string().trim().min(1).max(200), color: z.string().max(40).default('blue') }).strict();

const viewSchema = z
  .object({
    key,
    type: z.enum(['table', 'list', 'kanban', 'calendar', 'dashboard', 'map', 'timeline', 'workload']),
    name: z.string().trim().min(1).max(200),
    isDefault: z.boolean().optional(),
    /** Saved-view config (filters, sort, hidden columns, lane/date column…) with column/group keys. */
    config: jsonObject.default({}),
  })
  .strict();

const conditionsSchema = z
  .object({
    requiredColumns: z.array(key).optional(),
    onlyAssignees: z.boolean().optional(),
    onlyBoardOwners: z.boolean().optional(),
  })
  .strict();

const agileSchema = z
  .object({
    sprintsEnabled: z.boolean().optional(),
    estimateColumn: key.optional(),
    statusColumn: key.optional(),
    sprintColumn: key.optional(),
    itemTypeColumn: key.optional(),
    itemTypes: z
      .array(
        z
          .object({
            id: z.string().min(1).max(60),
            name: z.string().min(1).max(60),
            icon: z.string().max(40),
            color: z.string().max(40),
            requiredColumns: z.array(key).optional(),
          })
          .strict(),
      )
      .max(20)
      .optional(),
    defaultItemTypeId: z.string().max(60).optional(),
    workflows: z
      .array(
        z
          .object({
            column: key,
            initialLabelIds: z.array(z.string()).optional(),
            doneLabelIds: z.array(z.string()).optional(),
            allowClear: z.boolean().optional(),
            transitions: z.array(z.object({ from: z.string(), to: z.array(z.string()), conditions: conditionsSchema.optional() }).strict()),
          })
          .strict(),
      )
      .max(20)
      .optional(),
  })
  .strict();

const automationSchema = z
  .object({
    key,
    name: z.string().trim().min(1).max(200).optional(),
    /** `{ type, config }` as in docs/api/automations.md, with column/group/board keys. */
    trigger: jsonObject,
    conditions: jsonObject.nullish(),
    actions: z.array(jsonObject).min(1).max(10),
    timezone: z.string().max(60).optional(),
    enabled: z.boolean().optional(),
    recipeKey: z.string().max(80).optional(),
  })
  .strict();

const cellsSchema = z.record(key, z.unknown());

const itemSchema = z
  .object({
    name: z.string().trim().min(1).max(500),
    group: key,
    cells: cellsSchema.optional(),
    subitems: z.array(z.object({ name: z.string().trim().min(1).max(500), cells: cellsSchema.optional() }).strict()).max(50).optional(),
  })
  .strict();

const boardSchema = z
  .object({
    key,
    name: z.string().trim().min(1).max(200),
    description: z.string().max(2000).optional(),
    /** Workspace key; omitted = the workspace chosen at install (`targetWorkspaceId`, else the first one). */
    workspace: key.optional(),
    folder: key.optional(),
    type: z.enum(['main', 'shareable', 'private']).default('main'),
    permissionMode: z.enum(['edit_everything', 'edit_content', 'edit_assigned_rows', 'view_only']).optional(),
    assignedColumn: key.optional(),
    columns: z.array(columnSchema).max(200).default([]),
    groups: z.array(groupSchema).max(100).default([]),
    views: z.array(viewSchema).max(50).default([]),
    agile: agileSchema.optional(),
    automations: z.array(automationSchema).max(100).default([]),
    teamRoles: z.array(z.object({ team: key, role: z.enum(['owner', 'member', 'viewer']) }).strict()).max(50).default([]),
    /** Optional sample items. */
    items: z.array(itemSchema).max(1000).default([]),
  })
  .strict();

/** Organisation settings a pack may set: terminology, locale (calendar, currency, time zone…), feature flags. Never branding. */
const settingsFragmentSchema = settingsPatchSchema.omit({ branding: true }).strict();

export const packSchema = z
  .object({
    format: z.literal(PACK_FORMAT),
    formatVersion: z.literal(PACK_FORMAT_VERSION),
    manifest: manifestSchema,
    settings: settingsFragmentSchema.optional(),
    teams: z.array(teamSchema).max(100).default([]),
    workspaces: z.array(workspaceSchema).max(50).default([]),
    boards: z.array(boardSchema).max(200).default([]),
  })
  .strict();

export type Pack = z.infer<typeof packSchema>;
export type PackInput = z.input<typeof packSchema>;
export type PackManifest = z.infer<typeof manifestSchema>;
export type PackBoard = Pack['boards'][number];
export type PackColumn = PackBoard['columns'][number];
export type PackAutomation = PackBoard['automations'][number];
export type PackAgile = NonNullable<PackBoard['agile']>;

/** A pack problem: `path` points into the pack JSON. Reported as 400 `invalid_pack`. */
export class PackValidationError extends Error {
  constructor(
    message: string,
    readonly path: string | null = null,
  ) {
    super(path ? `${path}: ${message}` : message);
  }
}

// --------------------------------------------------------------- references

/**
 * A Map that remembers every key it was asked for. Column-type definitions
 * declare how their settings reference other columns/boards (the registry's
 * `transfer.remapSettings`); running that remap through a recording map
 * tells us which references a type's settings hold — without the pack code
 * knowing any column type.
 */
export class RecordingMap extends Map<string, string> {
  readonly requested = new Set<string>();
  override get(k: string): string | undefined {
    this.requested.add(k);
    return super.get(k);
  }
  override has(k: string): boolean {
    this.requested.add(k);
    return super.has(k);
  }
}

/**
 * Qualified column key: `<boardKey>.<columnKey>` (how a column of another
 * board is referenced, e.g. a mirror target; also the mapping key).
 */
export function qualified(boardKey: string, columnKey: string): string {
  return `${boardKey}.${columnKey}`;
}

/**
 * Remaps a column's settings through the type's registry definition.
 * `columns` resolves the board's own column keys bare and every other
 * column qualified; `boards` resolves board keys. Works in both directions
 * (install: key → id, export: id → key). Returns the remapped settings and
 * the references the type asked for that neither map knows.
 */
export function remapColumnSettings(
  type: string,
  settings: unknown,
  columns: Map<string, string>,
  boards: Map<string, string>,
): { settings: Record<string, unknown>; unresolved: string[] } {
  const cols = new RecordingMap(columns);
  const brds = new RecordingMap(boards);
  const out = remapRelationSettings(type, settings ?? {}, cols, brds) as Record<string, unknown>;
  const unresolved = [
    ...[...cols.requested].filter((k) => !columns.has(k) && !k.startsWith('@')),
    ...[...brds.requested].filter((k) => !boards.has(k)),
  ];
  return { settings: { ...(out ?? {}) }, unresolved: [...new Set(unresolved)] };
}

const mapThrough = (map: Map<string, string>, value: unknown, unresolved?: Set<string>, keep?: (v: string) => boolean) => {
  if (typeof value !== 'string') return value;
  const mapped = map.get(value);
  if (mapped !== undefined) return mapped;
  if (!keep?.(value)) unresolved?.add(value);
  return value;
};

/** Remaps filter rules `{ field, operator, value }`: the field is a column (or a built-in field), `group` values are group refs. */
export function remapFilterRules(
  rules: unknown,
  columns: Map<string, string>,
  groups: Map<string, string>,
  unresolved: Set<string>,
  isBuiltIn: (field: string) => boolean,
): unknown {
  if (!Array.isArray(rules)) return rules;
  return rules.map((rule) => {
    if (typeof rule !== 'object' || rule === null) return rule;
    const r = { ...(rule as Record<string, unknown>) };
    r.field = mapThrough(columns, r.field, unresolved, isBuiltIn);
    if (r.field === 'group' && Array.isArray(r.value)) r.value = r.value.map((g) => mapThrough(groups, g, unresolved));
    return r;
  });
}

/** Built-in (non-column) fields of filters and sorts. */
export const BUILT_IN_FIELDS = new Set<string>(['group', ...SORT_META_FIELDS]);
const builtIn = (f: string) => BUILT_IN_FIELDS.has(f);

/** Saved-view config with column/group references remapped (both directions). */
export function remapViewConfigRefs(
  config: unknown,
  columns: Map<string, string>,
  groups: Map<string, string>,
): { config: Record<string, unknown>; unresolved: string[] } {
  const unresolved = new Set<string>();
  if (typeof config !== 'object' || config === null) return { config: {}, unresolved: [] };
  const source = config as Record<string, unknown>;
  const out: Record<string, unknown> = { ...source };
  const col = (v: unknown) => mapThrough(columns, v, unresolved, builtIn);
  if (typeof source.filters === 'object' && source.filters !== null) {
    const f = source.filters as Record<string, unknown>;
    out.filters = { ...f, rules: remapFilterRules(f.rules, columns, groups, unresolved, builtIn) ?? [] };
  }
  if (Array.isArray(source.sort)) out.sort = remapFilterRules(source.sort, columns, groups, unresolved, builtIn);
  if (Array.isArray(source.conditionalColors)) out.conditionalColors = remapFilterRules(source.conditionalColors, columns, groups, unresolved, builtIn);
  if (Array.isArray(source.hiddenColumnIds)) out.hiddenColumnIds = source.hiddenColumnIds.map(col);
  if (Array.isArray(source.columnOrder)) out.columnOrder = source.columnOrder.map(col);
  if (typeof source.laneColumnId === 'string') out.laneColumnId = col(source.laneColumnId);
  if (typeof source.dateColumnId === 'string') out.dateColumnId = col(source.dateColumnId);
  return { config: out, unresolved: [...unresolved] };
}

export interface AutomationRefMaps {
  columns: Map<string, string>;
  groups: Map<string, string>;
  boards: Map<string, string>;
  /** Groups of another board (move_to_board targets), by that board's ref. */
  groupsOfBoard: (boardRef: string) => Map<string, string> | undefined;
}

/**
 * An automation rule's trigger/conditions/actions with column, group and
 * board references remapped (both directions). Label ids, templates and
 * values are carried verbatim; user ids are not portable and are dropped.
 */
export function remapAutomationRefs(
  rule: Pick<PackAutomation, 'trigger' | 'conditions' | 'actions'>,
  maps: AutomationRefMaps,
): { trigger: Record<string, unknown>; conditions: Record<string, unknown> | null; actions: Record<string, unknown>[]; unresolved: string[] } {
  const unresolved = new Set<string>();
  const col = (v: unknown) => mapThrough(maps.columns, v, unresolved);
  const grp = (v: unknown, groups = maps.groups) => mapThrough(groups, v, unresolved);

  const trigger = { ...rule.trigger };
  if (typeof trigger.config === 'object' && trigger.config !== null) {
    const config = { ...(trigger.config as Record<string, unknown>) };
    if (config.columnId !== undefined) config.columnId = col(config.columnId);
    if (config.groupId !== undefined) config.groupId = grp(config.groupId);
    delete config.userId; // a person, not portable
    trigger.config = config;
  }

  let conditions: Record<string, unknown> | null = null;
  if (rule.conditions) {
    conditions = { ...rule.conditions, rules: remapFilterRules(rule.conditions.rules, maps.columns, maps.groups, unresolved, builtIn) ?? [] };
  }

  const actions = rule.actions.map((raw) => {
    const a = { ...raw };
    if (a.columnId !== undefined) a.columnId = col(a.columnId);
    if (a.type === 'move_to_board') {
      const boardRef = a.boardId;
      a.boardId = mapThrough(maps.boards, boardRef, unresolved);
      const targetGroups = typeof boardRef === 'string' ? maps.groupsOfBoard(boardRef) : undefined;
      if (a.groupId !== undefined) a.groupId = targetGroups ? grp(a.groupId, targetGroups) : (unresolved.add(String(a.groupId)), a.groupId);
    } else if (a.groupId !== undefined) {
      a.groupId = grp(a.groupId);
    }
    if (typeof a.recipients === 'object' && a.recipients !== null) {
      const r = { ...(a.recipients as Record<string, unknown>) };
      if (Array.isArray(r.peopleColumnIds)) r.peopleColumnIds = r.peopleColumnIds.map(col);
      delete r.userIds;
      a.recipients = r;
    }
    if (typeof a.values === 'object' && a.values !== null && !Array.isArray(a.values)) {
      a.values = Object.fromEntries(Object.entries(a.values as Record<string, unknown>).map(([k, v]) => [String(col(k)), v]));
    }
    return a;
  });
  return { trigger, conditions, actions, unresolved: [...unresolved] };
}

// ---------------------------------------------------------------- validation

function zodMessage(error: z.ZodError): PackValidationError {
  const issue = error.issues[0];
  return new PackValidationError(issue.message, issue.path.length ? issue.path.join('.') : null);
}

/** Compares semantic versions (pre-release suffixes ignored). */
export function compareVersions(a: string, b: string): number {
  const pa = a.split('-')[0].split('.').map(Number);
  const pb = b.split('-')[0].split('.').map(Number);
  for (let i = 0; i < 3; i++) if ((pa[i] ?? 0) !== (pb[i] ?? 0)) return (pa[i] ?? 0) - (pb[i] ?? 0);
  return 0;
}

/** Features a pack's contents need beyond `manifest.requiredFeatures`. */
export function impliedFeatures(pack: Pack): Feature[] {
  const out = new Set<Feature>(pack.manifest.requiredFeatures);
  const byType: Record<string, Feature> = { formula: 'formulas', time_tracking: 'time_tracking', sprint: 'agile', item_type: 'agile' };
  for (const board of pack.boards) {
    if (board.automations.length) out.add('automations');
    if (board.agile) out.add('agile');
    for (const c of board.columns) if (byType[c.type]) out.add(byType[c.type]);
  }
  return [...out];
}

/**
 * Parses untrusted JSON into a pack and checks everything that needs no
 * database: unique keys, known column types, and that every reference
 * (folders, workspaces, groups, columns in settings/views/automations/agile,
 * teams) names something in the pack — or, for an upgrade, something the
 * installed version created (`known`).
 */
export function parsePack(raw: unknown, known?: { boards?: Iterable<string>; columns?: Iterable<string>; groups?: Iterable<string> }): Pack {
  const parsed = packSchema.safeParse(raw);
  if (!parsed.success) throw zodMessage(parsed.error);
  const pack = parsed.data;
  if (pack.manifest.minPlatformVersion && compareVersions(pack.manifest.minPlatformVersion, PLATFORM_VERSION) > 0) {
    throw new PackValidationError(`needs platform ${pack.manifest.minPlatformVersion} (this is ${PLATFORM_VERSION})`, 'manifest.minPlatformVersion');
  }

  const unique = (keys: string[], path: string) => {
    const seen = new Set<string>();
    keys.forEach((k, i) => {
      if (seen.has(k)) throw new PackValidationError(`duplicate key "${k}"`, `${path}.${i}.key`);
      seen.add(k);
    });
    return seen;
  };
  const teamKeys = unique(pack.teams.map((t) => t.key), 'teams');
  const workspaceKeys = unique(pack.workspaces.map((w) => w.key), 'workspaces');
  const folderKeys = new Map<string, string>(); // folder key → workspace key
  pack.workspaces.forEach((w, wi) => {
    const own = unique(w.folders.map((f) => f.key), `workspaces.${wi}.folders`);
    for (const k of own) {
      if (folderKeys.has(k)) throw new PackValidationError(`duplicate folder key "${k}"`, `workspaces.${wi}.folders`);
      folderKeys.set(k, w.key);
    }
    w.folders.forEach((f, fi) => {
      if (f.parent && !own.has(f.parent)) throw new PackValidationError(`unknown folder "${f.parent}"`, `workspaces.${wi}.folders.${fi}.parent`);
      if (f.parent && w.folders.find((p) => p.key === f.parent)?.parent) {
        throw new PackValidationError('folders nest one level only', `workspaces.${wi}.folders.${fi}.parent`);
      }
    });
  });
  const boardKeys = unique(pack.boards.map((b) => b.key), 'boards');
  for (const k of known?.boards ?? []) boardKeys.add(k);

  // Every pack column, qualified, for cross-board references.
  const allColumns = new Map<string, string>();
  for (const b of pack.boards) for (const c of b.columns) allColumns.set(qualified(b.key, c.key), c.type);
  const knownColumns = new Set(known?.columns ?? []);
  const groupsOf = new Map(pack.boards.map((b) => [b.key, new Set(b.groups.map((g) => g.key))]));
  const knownGroups = new Set(known?.groups ?? []);

  pack.boards.forEach((board, bi) => {
    const at = `boards.${bi}`;
    if (board.workspace && !workspaceKeys.has(board.workspace)) throw new PackValidationError(`unknown workspace "${board.workspace}"`, `${at}.workspace`);
    if (board.folder) {
      if (!board.workspace || folderKeys.get(board.folder) !== board.workspace) {
        throw new PackValidationError(`unknown folder "${board.folder}" in the board's workspace`, `${at}.folder`);
      }
    }
    const columnKeys = unique(board.columns.map((c) => c.key), `${at}.columns`);
    const groupKeys = unique(board.groups.map((g) => g.key), `${at}.groups`);
    unique(board.views.map((v) => v.key), `${at}.views`);
    unique(board.automations.map((a) => a.key), `${at}.automations`);

    // Identity maps: a reference resolves when its key exists.
    const colMap = new Map<string, string>();
    for (const k of columnKeys) colMap.set(k, k);
    for (const k of knownColumns) if (k.startsWith(`${board.key}.`)) colMap.set(k.slice(board.key.length + 1), k);
    for (const k of [...allColumns.keys(), ...knownColumns]) colMap.set(k, k);
    const boardMap = new Map([...boardKeys].map((k) => [k, k]));
    const groupMap = new Map([...groupKeys].map((k) => [k, k]));
    for (const k of knownGroups) if (k.startsWith(`${board.key}.`)) groupMap.set(k.slice(board.key.length + 1), k);
    const ref = (what: string, list: string[], path: string) => {
      if (list.length) throw new PackValidationError(`unknown ${what} reference${list.length > 1 ? 's' : ''}: ${list.join(', ')}`, path);
    };

    board.columns.forEach((c, ci) => {
      if (!columnTypes.find(c.type)) throw new PackValidationError(`unknown column type "${c.type}"`, `${at}.columns.${ci}.type`);
      ref('column/board', remapColumnSettings(c.type, c.settings, colMap, boardMap).unresolved, `${at}.columns.${ci}.settings`);
    });
    if (board.assignedColumn && !columnKeys.has(board.assignedColumn)) {
      throw new PackValidationError(`unknown column "${board.assignedColumn}"`, `${at}.assignedColumn`);
    }
    board.views.forEach((v, vi) => ref('column/group', remapViewConfigRefs(v.config, colMap, groupMap).unresolved, `${at}.views.${vi}.config`));
    board.automations.forEach((a, ai) => {
      const { unresolved } = remapAutomationRefs(a, {
        columns: colMap,
        groups: groupMap,
        boards: boardMap,
        groupsOfBoard: (k) => {
          const g = groupsOf.get(k);
          return g ? new Map([...g].map((x) => [x, x])) : undefined;
        },
      });
      ref('column/group/board', unresolved, `${at}.automations.${ai}`);
    });
    if (board.agile) {
      const a = board.agile;
      const cols = [a.estimateColumn, a.statusColumn, a.sprintColumn, a.itemTypeColumn, ...(a.itemTypes ?? []).flatMap((t) => t.requiredColumns ?? [])];
      for (const w of a.workflows ?? []) {
        cols.push(w.column);
        for (const t of w.transitions) cols.push(...(t.conditions?.requiredColumns ?? []));
      }
      ref('column', cols.filter((k): k is string => !!k && !columnKeys.has(k)), `${at}.agile`);
    }
    board.teamRoles.forEach((r, ri) => {
      if (!teamKeys.has(r.team)) throw new PackValidationError(`unknown team "${r.team}"`, `${at}.teamRoles.${ri}.team`);
    });
    board.items.forEach((item, ii) => {
      if (!groupKeys.has(item.group)) throw new PackValidationError(`unknown group "${item.group}"`, `${at}.items.${ii}.group`);
      const scoped = (scope: string) => new Set(board.columns.filter((c) => c.scope === scope).map((c) => c.key));
      const own = scoped('items');
      ref('column', Object.keys(item.cells ?? {}).filter((k) => !own.has(k)), `${at}.items.${ii}.cells`);
      const sub = scoped('subitems');
      for (const s of item.subitems ?? []) ref('subitem column', Object.keys(s.cells ?? {}).filter((k) => !sub.has(k)), `${at}.items.${ii}.subitems`);
    });
  });
  return pack;
}

/** Wraps `parsePack` for callers that want `{ ok, error }`. */
export function validatePack(raw: unknown): { ok: true; pack: Pack } | { ok: false; message: string; path: string | null } {
  try {
    return { ok: true, pack: parsePack(raw) };
  } catch (err) {
    if (err instanceof PackValidationError) return { ok: false, message: err.message, path: err.path };
    throw err;
  }
}
