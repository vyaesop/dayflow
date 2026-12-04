import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import type { AgileBlueprint } from '../agile/agile-blueprint';
import type { BoardTemplate } from '../boards/templates.catalog';
import { compareVersions, impliedFeatures, parsePack, type Pack } from './pack-schema';

/**
 * The built-in packs shipped with the API (`apps/api/packs/*.json`).
 *
 * Single-board packs of `kind: template` double as the board template
 * gallery (POST /v1/boards `template`): `templateFromPack` turns one into
 * the title-based `BoardTemplate` the board writer instantiates.
 */

function packsDir(): string {
  const candidates = [
    process.env.DAYFLOW_PACKS_DIR,
    // src/modules/packs and dist/modules/packs → apps/api/packs
    resolve(__dirname, '../../../packs'),
    resolve(process.cwd(), 'packs'),
    resolve(process.cwd(), 'apps/api/packs'),
  ].filter((p): p is string => !!p);
  const found = candidates.find((p) => existsSync(p));
  if (!found) throw new Error(`Built-in packs directory not found (looked in ${candidates.join(', ')})`);
  return found;
}

let cache: Pack[] | null = null;

/** Every built-in pack, validated, in gallery order. Throws at first use when a shipped pack is invalid. */
export function builtInPacks(): Pack[] {
  if (cache) return cache;
  const dir = packsDir();
  const packs = readdirSync(dir)
    .filter((f) => f.endsWith('.json'))
    .sort()
    .map((file) => {
      try {
        return parsePack(JSON.parse(readFileSync(join(dir, file), 'utf8')));
      } catch (err) {
        throw new Error(`Built-in pack ${file} is invalid: ${(err as Error).message}`);
      }
    });
  const ids = new Set<string>();
  for (const p of packs) {
    if (ids.has(p.manifest.id)) throw new Error(`Built-in pack id ${p.manifest.id} is shipped twice`);
    ids.add(p.manifest.id);
  }
  cache = packs.sort((a, b) => a.manifest.sortOrder - b.manifest.sortOrder || a.manifest.name.localeCompare(b.manifest.name));
  return cache;
}

export function findBuiltInPack(id: string): Pack | undefined {
  return builtInPacks().find((p) => p.manifest.id === id);
}

/** Gallery card: the manifest plus what the pack contains. */
export function packSummary(pack: Pack) {
  const boards = pack.boards;
  return {
    ...pack.manifest,
    requiredFeatures: impliedFeatures(pack),
    contents: {
      workspaces: pack.workspaces.length,
      folders: pack.workspaces.reduce((n, w) => n + w.folders.length, 0),
      boards: boards.length,
      columns: boards.reduce((n, b) => n + b.columns.length, 0),
      views: boards.reduce((n, b) => n + b.views.length, 0),
      automations: boards.reduce((n, b) => n + b.automations.length, 0),
      workflows: boards.reduce((n, b) => n + (b.agile?.workflows?.length ?? 0), 0),
      teams: pack.teams.length,
      items: boards.reduce((n, b) => n + b.items.length, 0),
      settings: pack.settings ? Object.keys(pack.settings) : [],
    },
    boardNames: boards.map((b) => b.name),
  };
}

export { compareVersions };

// --------------------------------------------------------------- templates

const TEMPLATE_PREFIX = 'dayflow.template.';

/** A template pack's board as the title-based blueprint the board writer uses. */
export function templateFromPack(pack: Pack): BoardTemplate {
  const board = pack.boards[0];
  const titleOf = new Map(board.columns.map((c) => [c.key, c.title]));
  const t = (key: string | undefined) => (key ? titleOf.get(key) : undefined);
  const ts = (keys: string[] | undefined) => keys?.map((k) => titleOf.get(k)).filter((x): x is string => !!x);
  const groupIndex = new Map(board.groups.map((g, i) => [g.key, i]));
  const agile: AgileBlueprint | undefined = board.agile && {
    sprintsEnabled: board.agile.sprintsEnabled,
    estimateColumn: t(board.agile.estimateColumn),
    statusColumn: t(board.agile.statusColumn),
    sprintColumn: t(board.agile.sprintColumn),
    itemTypeColumn: t(board.agile.itemTypeColumn),
    itemTypes: board.agile.itemTypes?.map((x) => ({ id: x.id, name: x.name, icon: x.icon, color: x.color, requiredColumns: ts(x.requiredColumns) })),
    defaultItemTypeId: board.agile.defaultItemTypeId,
    workflows: board.agile.workflows?.map((w) => ({
      column: t(w.column)!,
      initialLabelIds: w.initialLabelIds,
      doneLabelIds: w.doneLabelIds,
      allowClear: w.allowClear,
      transitions: w.transitions.map((r) => ({
        from: r.from,
        to: r.to,
        conditions: r.conditions && { ...r.conditions, requiredColumns: ts(r.conditions.requiredColumns) },
      })),
    })),
  };
  return {
    key: pack.manifest.id.startsWith(TEMPLATE_PREFIX) ? pack.manifest.id.slice(TEMPLATE_PREFIX.length) : pack.manifest.id,
    name: pack.manifest.name,
    description: pack.manifest.description,
    icon: pack.manifest.icon,
    accentColor: pack.manifest.accentColor,
    columns: board.columns.map((c) => ({ type: c.type, title: c.title, settings: c.settings, scope: c.scope, key: c.key })),
    boardKey: board.key,
    groups: board.groups.map((g) => ({ title: g.title, color: g.color })),
    items: board.items.map((item) => ({
      name: item.name,
      group: groupIndex.get(item.group) ?? 0,
      cells: Object.fromEntries(Object.entries(item.cells ?? {}).map(([k, v]) => [titleOf.get(k) ?? k, v])),
    })),
    agile,
  };
}

/** The built-in board templates, from the template packs. */
let templates: BoardTemplate[] | null = null;
export function builtInTemplates(): BoardTemplate[] {
  templates ??= builtInPacks()
    .filter((p) => p.manifest.kind === 'template' && p.boards.length === 1)
    .map(templateFromPack);
  return templates;
}
