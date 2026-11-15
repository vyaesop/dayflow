import { BadRequestException, Inject, Injectable } from '@nestjs/common';
import { and, asc, eq, inArray } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import {
  automationRules,
  boards,
  boardTeamMembers,
  boardViews,
  columns,
  columnValues,
  folders,
  groups,
  items,
  teams,
  workspaces,
} from '../../db/schema';
import { exportAgileBlueprint } from '../agile/agile-blueprint';
import { columnTypes } from '../columns/registry';
import { AuditService } from '../security/audit.service';
import { SettingsService } from '../settings/settings.service';
import { assertPackAdmin, remapTemplates, toHttp } from './pack-installer.service';
import {
  impliedFeatures,
  PACK_FORMAT,
  PACK_FORMAT_VERSION,
  PackValidationError,
  parsePack,
  qualified,
  remapAutomationRefs,
  remapColumnSettings,
  remapViewConfigRefs,
  type Pack,
  type PackBoard,
  type PackInput,
} from './pack-schema';

export interface ExportRequest {
  workspaceIds?: string[];
  boardIds?: string[];
  includeItems?: boolean;
  /** Include the organisation's terminology, locale and feature flags (never branding). */
  includeSettings?: boolean;
  manifest?: { id?: string; name?: string; version?: string; description?: string; author?: string; locales?: string[] };
}

const UUID_ANYWHERE = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i;

/** Deterministic, unique pack keys derived from names. */
class Keys {
  private readonly used = new Set<string>();
  take(name: string, fallback: string): string {
    const base =
      name
        .normalize('NFKD')
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '_')
        .replace(/^_+|_+$/g, '')
        .slice(0, 60) || fallback;
    let key = /^[a-z0-9]/.test(base) ? base : `${fallback}_${base}`;
    for (let n = 2; this.used.has(key); n++) key = `${base}_${n}`;
    this.used.add(key);
    return key;
  }
}

const strip = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

/**
 * Builds a pack from selected workspaces/boards (docs/api/solution-packs.md):
 * structure, views, workflows/agile setup, automations, team roles and
 * optionally items and the organisation settings — every id replaced by a
 * key derived from names, so exporting an installed pack again gives the
 * same document.
 */
@Injectable()
export class PackExporterService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly settings: SettingsService,
    private readonly audit: AuditService,
  ) {}

  async export(auth: AuthContext, req: ExportRequest): Promise<Pack> {
    assertPackAdmin(auth);
    const workspaceIds = [...new Set(req.workspaceIds ?? [])];
    const boardIds = [...new Set(req.boardIds ?? [])];
    if (!workspaceIds.length && !boardIds.length) {
      throw new BadRequestException({ code: 'invalid_export', message: 'Choose at least one workspace or board' });
    }

    const wsRows = workspaceIds.length
      ? await this.db.select().from(workspaces).where(and(eq(workspaces.accountId, auth.accountId), inArray(workspaces.id, workspaceIds)))
      : [];
    if (wsRows.length !== workspaceIds.length) throw new BadRequestException({ code: 'invalid_export', message: 'Some workspaceIds are not workspaces of this account' });
    const orderedWs = workspaceIds.map((id) => wsRows.find((w) => w.id === id)!);

    const boardRows = await this.db
      .select()
      .from(boards)
      .where(and(eq(boards.accountId, auth.accountId), boardIsLive()))
      .then((rows) => rows.filter((b) => workspaceIds.includes(b.workspaceId) || boardIds.includes(b.id)));
    if (boardRows.filter((b) => boardIds.includes(b.id)).length !== boardIds.length) {
      throw new BadRequestException({ code: 'invalid_export', message: 'Some boardIds are not live boards of this account' });
    }
    const wsIndex = (id: string) => {
      const i = workspaceIds.indexOf(id);
      return i < 0 ? workspaceIds.length : i;
    };
    boardRows.sort((a, b) => wsIndex(a.workspaceId) - wsIndex(b.workspaceId) || a.name.localeCompare(b.name) || a.createdAt.getTime() - b.createdAt.getTime());

    // ------------------------------------------------------------- keys
    const wsKeys = new Keys();
    const wsKeyOf = new Map(orderedWs.map((w) => [w.id, wsKeys.take(w.name, 'workspace')]));
    const folderRows = workspaceIds.length
      ? await this.db.select().from(folders).where(inArray(folders.workspaceId, workspaceIds)).orderBy(asc(folders.position))
      : [];
    const folderKeys = new Keys();
    const folderKeyOf = new Map(folderRows.map((f) => [f.id, folderKeys.take(f.name, 'folder')]));
    const boardKeys = new Keys();
    const boardKeyOf = new Map(boardRows.map((b) => [b.id, boardKeys.take(b.name, 'board')]));

    const ids = boardRows.map((b) => b.id);
    const [colRows, groupRows, viewRows, ruleRows, roleRows] = await Promise.all([
      this.db.select().from(columns).where(inArray(columns.boardId, ids)).orderBy(asc(columns.scope), asc(columns.position)),
      this.db.select().from(groups).where(inArray(groups.boardId, ids)).orderBy(asc(groups.position)),
      this.db.select().from(boardViews).where(inArray(boardViews.boardId, ids)).orderBy(asc(boardViews.position)),
      this.db.select().from(automationRules).where(inArray(automationRules.boardId, ids)).orderBy(asc(automationRules.createdAt), asc(automationRules.name)),
      this.db
        .select({ boardId: boardTeamMembers.boardId, role: boardTeamMembers.role, team: teams })
        .from(boardTeamMembers)
        .innerJoin(teams, eq(teams.id, boardTeamMembers.teamId))
        .where(inArray(boardTeamMembers.boardId, ids)),
    ]);

    const colKeyOf = new Map<string, { board: string; key: string }>();
    const groupKeyOf = new Map<string, string>();
    for (const b of boardRows) {
      const ck = new Keys();
      for (const c of colRows.filter((c) => c.boardId === b.id)) colKeyOf.set(c.id, { board: boardKeyOf.get(b.id)!, key: ck.take(c.title, 'column') });
      const gk = new Keys();
      for (const g of groupRows.filter((g) => g.boardId === b.id)) groupKeyOf.set(g.id, gk.take(g.title, 'group'));
    }
    const teamList = [...new Map(roleRows.map((r) => [r.team.id, r.team])).values()].sort((a, b) => a.name.localeCompare(b.name));
    const teamKeys = new Keys();
    const teamKeyOf = new Map(teamList.map((t) => [t.id, teamKeys.take(t.name, 'team')]));

    // id → key maps, per board: own columns bare, other boards' qualified.
    const columnRefs = (boardKey: string) => {
      const map = new Map<string, string>();
      for (const [id, ref] of colKeyOf) map.set(id, ref.board === boardKey ? ref.key : qualified(ref.board, ref.key));
      return map;
    };
    const groupRefs = (boardId: string) =>
      new Map(groupRows.filter((g) => g.boardId === boardId).map((g) => [g.id, groupKeyOf.get(g.id)!] as const));
    const boardRefs = new Map([...boardKeyOf]);

    const problems: string[] = [];
    const packBoards: PackBoard[] = [];
    for (const b of boardRows) {
      const key = boardKeyOf.get(b.id)!;
      const cols = colRows.filter((c) => c.boardId === b.id);
      const cRefs = columnRefs(key);
      const gRefs = groupRefs(b.id);

      const packColumns = cols.map((c) => {
        const { settings, unresolved } = remapColumnSettings(c.type, c.settings, cRefs, boardRefs);
        if (unresolved.length) problems.push(`Board "${b.name}", column "${c.title}" refers to a board or column outside the export`);
        return strip({
          key: colKeyOf.get(c.id)!.key,
          type: c.type,
          title: c.title,
          scope: c.scope,
          settings: Object.keys(settings).length ? settings : undefined,
          width: c.width ?? undefined,
        });
      });

      const views = viewRows
        .filter((v) => v.boardId === b.id)
        .map((v) => {
          const { config, unresolved } = remapViewConfigRefs(v.config, cRefs, gRefs);
          if (unresolved.length) problems.push(`Board "${b.name}", view "${v.name}" refers to columns or groups that no longer exist`);
          return { key: '', type: v.type, name: v.name, isDefault: v.isDefault || undefined, config };
        });
      const vk = new Keys();
      for (const v of views) v.key = vk.take(v.name, 'view');

      const ak = new Keys();
      const automations = ruleRows
        .filter((r) => r.boardId === b.id)
        .map((r) => {
          const remapped = remapAutomationRefs(
            { trigger: r.trigger as Record<string, unknown>, conditions: (r.conditions as Record<string, unknown> | null) ?? null, actions: r.actions as Record<string, unknown>[] },
            { columns: cRefs, groups: gRefs, boards: boardRefs, groupsOfBoard: (boardKeyOrId) => groupRefs(boardKeyOrId) },
          );
          if (remapped.unresolved.length) problems.push(`Board "${b.name}", automation "${r.name}" refers to a board, group or column outside the export`);
          return strip({
            key: ak.take(r.name, 'rule'),
            name: r.name,
            trigger: remapped.trigger,
            conditions: remapped.conditions ?? undefined,
            actions: remapped.actions.map((a) => remapTemplates(a, cRefs)),
            timezone: r.timezone,
            enabled: r.enabled ? undefined : false,
            recipeKey: r.recipeKey ?? undefined,
          });
        });

      const agile = await exportAgileBlueprint(this.db, b.id, (c) => colKeyOf.get(c.id)?.key);

      const board: PackBoard = strip({
        key,
        name: b.name,
        description: b.description ?? undefined,
        workspace: wsKeyOf.get(b.workspaceId),
        folder: b.folderId && wsKeyOf.has(b.workspaceId) ? folderKeyOf.get(b.folderId) : undefined,
        type: b.type,
        permissionMode: b.permissionMode === 'edit_everything' ? undefined : b.permissionMode,
        assignedColumn: b.assignedColumnId ? colKeyOf.get(b.assignedColumnId)?.key : undefined,
        columns: packColumns,
        groups: groupRows.filter((g) => g.boardId === b.id).map((g) => ({ key: groupKeyOf.get(g.id)!, title: g.title, color: g.color })),
        views,
        agile,
        automations,
        teamRoles: roleRows
          .filter((r) => r.boardId === b.id)
          .map((r) => ({ team: teamKeyOf.get(r.team.id)!, role: r.role }))
          .sort((x, y) => x.team.localeCompare(y.team)),
        items: req.includeItems ? await this.items(b.id, cols, cRefs, gRefs) : [],
      }) as PackBoard;
      packBoards.push(board);
    }
    if (problems.length) {
      throw new BadRequestException({ code: 'export_unresolved_references', message: problems.join('; '), problems });
    }

    let settings: PackInput['settings'];
    if (req.includeSettings) {
      const { stored } = await this.settings.stored(auth.accountId);
      const fragment = Object.fromEntries(
        (['terminology', 'locale', 'features'] as const).filter((s) => Object.keys(stored[s] ?? {}).length).map((s) => [s, stored[s]]),
      );
      if (Object.keys(fragment).length) settings = fragment as PackInput['settings'];
    }

    const m = req.manifest ?? {};
    const name = m.name?.trim() || orderedWs[0]?.name || boardRows[0]?.name || 'Exported pack';
    const draft: PackInput = strip({
      format: PACK_FORMAT,
      formatVersion: PACK_FORMAT_VERSION,
      manifest: {
        id: m.id?.trim() || `custom.${new Keys().take(name, 'pack').replace(/_/g, '-')}`,
        name,
        version: m.version?.trim() || '1.0.0',
        description: m.description ?? '',
        author: m.author ?? '',
        requiredFeatures: [],
        locales: m.locales?.length ? m.locales : ['en'],
        kind: 'solution',
      },
      settings,
      teams: teamList.map((t) => ({ key: teamKeyOf.get(t.id)!, name: t.name, description: t.description ?? undefined, color: t.color })),
      workspaces: orderedWs.map((w) => ({
        key: wsKeyOf.get(w.id)!,
        name: w.name,
        description: w.description ?? undefined,
        kind: w.kind,
        folders: folderRows
          .filter((f) => f.workspaceId === w.id)
          .map((f) => ({ key: folderKeyOf.get(f.id)!, name: f.name, color: f.color, parent: f.parentFolderId ? folderKeyOf.get(f.parentFolderId) : undefined })),
      })),
      boards: packBoards,
    });

    let pack: Pack;
    try {
      pack = parsePack(draft);
      pack.manifest.requiredFeatures = impliedFeatures(pack);
    } catch (err) {
      if (err instanceof PackValidationError) {
        throw new BadRequestException({ code: 'export_invalid', message: `The selection does not make a valid pack: ${err.message}`, path: err.path });
      }
      throw toHttp(err);
    }
    await this.audit.record(auth, {
      action: 'pack.exported',
      targetType: 'account',
      targetId: auth.accountId,
      metadata: { packId: pack.manifest.id, version: pack.manifest.version, workspaces: workspaceIds.length, boards: boardRows.length, items: !!req.includeItems },
    });
    return pack;
  }

  /** Live top-level items (and subitems) with their portable cells: computed cells and cells holding ids (people, files, links, sprints) are left out. */
  private async items(
    boardId: string,
    cols: Array<typeof columns.$inferSelect>,
    cRefs: Map<string, string>,
    gRefs: Map<string, string>,
  ): Promise<PackBoard['items']> {
    const groupOrder = [...gRefs.keys()];
    const rows = await this.db.select().from(items).where(and(eq(items.boardId, boardId), itemIsLive())).orderBy(asc(items.position));
    const values = rows.length
      ? await this.db
          .select()
          .from(columnValues)
          .where(inArray(columnValues.itemId, this.db.select({ id: items.id }).from(items).where(and(eq(items.boardId, boardId), itemIsLive()))))
      : [];
    const portable = new Map(cols.filter((c) => columnTypes.find(c.type)?.transfer.mapped !== false).map((c) => [c.id, c]));
    const cellsOf = (itemId: string) => {
      const cells: Record<string, unknown> = {};
      for (const v of values) {
        if (v.itemId !== itemId || !portable.has(v.columnId) || v.value === null) continue;
        if (UUID_ANYWHERE.test(JSON.stringify(v.value))) continue;
        cells[cRefs.get(v.columnId)!] = v.value;
      }
      return Object.keys(cells).length ? cells : undefined;
    };
    const top = rows
      .filter((r) => !r.parentItemId)
      .sort((a, b) => groupOrder.indexOf(a.groupId) - groupOrder.indexOf(b.groupId) || a.position - b.position);
    return top.map((item) =>
      strip({
        name: item.name,
        group: gRefs.get(item.groupId)!,
        cells: cellsOf(item.id),
        subitems: (() => {
          const subs = rows.filter((r) => r.parentItemId === item.id).map((s) => strip({ name: s.name, cells: cellsOf(s.id) }));
          return subs.length ? subs : undefined;
        })(),
      }),
    );
  }
}

