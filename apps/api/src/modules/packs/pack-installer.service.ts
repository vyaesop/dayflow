import { BadRequestException, ConflictException, ForbiddenException, HttpException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, inArray } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import { Database, DRIZZLE, type Tx } from '../../db/db.module';
import {
  accountMembers,
  activityLog,
  automationRules,
  boardMembers,
  boards,
  boardTeamMembers,
  boardViews,
  columns,
  columnValues,
  folders,
  groups,
  installedPacks,
  items,
  teams,
  workspaceMembers,
  workspaces,
} from '../../db/schema';
import { applyAgileBlueprint, type AgileBlueprint } from '../agile/agile-blueprint';
import { AutomationConfigError, parseRuleInput, validateRuleConfig, type BoardShape } from '../automations/automation-config';
import { describeRule } from '../automations/automation-describe';
import { AutomationEngine } from '../automations/automation-engine.service';
import { defaultSettingsFor, normalizeColumnSettings, normalizeColumnValue, type ColumnSettings } from '../boards/column-values';
import { positionAtEnd } from '../boards/positioning';
import { validateViewConfig } from '../boards/view-query';
import { EventsService } from '../events/events.service';
import { PlanLimitsService } from '../billing/plan-limits.service';
import { RelationSettingsService } from '../relations/relation-settings.service';
import { AuditService } from '../security/audit.service';
import { parseSettingsPatch, SettingsValidationError, type Feature } from '../settings/settings.schema';
import { SettingsService } from '../settings/settings.service';
import { findBuiltInPack } from './pack-catalog';
import {
  compareVersions,
  impliedFeatures,
  PackValidationError,
  parsePack,
  qualified,
  remapAutomationRefs,
  remapColumnSettings,
  remapViewConfigRefs,
  type Pack,
  type PackBoard,
} from './pack-schema';

/** Pack key → created id, per kind. Columns, groups, views and automations are keyed `<boardKey>.<key>`. */
export interface PackMapping {
  workspaces: Record<string, string>;
  folders: Record<string, string>;
  teams: Record<string, string>;
  boards: Record<string, string>;
  columns: Record<string, string>;
  groups: Record<string, string>;
  views: Record<string, string>;
  automations: Record<string, string>;
}

type Kind = keyof PackMapping;

function emptyMapping(): PackMapping {
  return { workspaces: {}, folders: {}, teams: {}, boards: {}, columns: {}, groups: {}, views: {}, automations: {} };
}

export interface InstallRequest {
  /** A built-in pack id … */
  packId?: string;
  /** … or a pack document. */
  pack?: unknown;
  /** Validate and rehearse the whole install, then roll it back. */
  dryRun?: boolean;
  /** Where boards without a pack workspace go (default: the account's first workspace). */
  targetWorkspaceId?: string;
  /** A workspace name that already exists: `fail` (default) or `rename` ("Name (2)"). */
  onConflict?: 'fail' | 'rename';
  includeSampleItems?: boolean;
  applySettings?: boolean;
}

interface Conflict {
  kind: 'workspace';
  key: string;
  name: string;
  resolution: 'fail' | 'rename';
  renamedTo?: string;
}

export interface InstallPlan {
  packId: string;
  name: string;
  version: string;
  mode: 'install' | 'upgrade';
  installedVersion: string | null;
  requiredFeatures: Feature[];
  missingFeatures: Feature[];
  conflicts: Conflict[];
  /** Teams whose name already exists: the existing team is used. */
  reusedTeams: string[];
  create: {
    workspaces: Array<{ key: string; name: string }>;
    folders: number;
    teams: Array<{ key: string; name: string }>;
    boards: Array<{ key: string; name: string; workspace: string | null }>;
    columns: number;
    groups: number;
    views: number;
    automations: number;
    workflows: number;
    items: number;
    settings: string[];
  };
  /** Upgrade: pack entities the installed version created that the account has since deleted (not recreated). */
  skipped: string[];
}

export interface InstallResult extends InstallPlan {
  dryRun: boolean;
  installed: boolean;
  /** What the install created, key → id. */
  mapping: PackMapping;
}

class DryRunRollback extends Error {
  constructor(readonly result: InstallResult) {
    super('dry run');
  }
}

/**
 * Installs and upgrades solution packs (docs/api/solution-packs.md).
 *
 * One install is one transaction: every row, domain event, activity entry,
 * audit entry and the `installed_packs` record commit together or not at
 * all. Rows are written with the same validators the write services use
 * (column settings and relation checks, view configs, automation configs,
 * workflows, settings), and the same events are recorded.
 */
@Injectable()
export class PackInstallerService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly relationSettings: RelationSettingsService,
    private readonly settings: SettingsService,
    private readonly audit: AuditService,
    private readonly engine: AutomationEngine,
    private readonly limits: PlanLimitsService,
  ) {}

  async install(auth: AuthContext, req: InstallRequest): Promise<InstallResult> {
    assertAdmin(auth);
    const pack = this.resolvePack(req);
    const [installed] = await this.db
      .select()
      .from(installedPacks)
      .where(and(eq(installedPacks.accountId, auth.accountId), eq(installedPacks.packId, pack.manifest.id)))
      .limit(1);
    if (installed && compareVersions(pack.manifest.version, installed.version) <= 0) {
      throw new ConflictException({
        code: 'pack_already_installed',
        message: `${pack.manifest.name} ${installed.version} is already installed; only a newer version can upgrade it`,
        installedVersion: installed.version,
      });
    }
    const mapping: PackMapping = installed ? { ...emptyMapping(), ...(installed.mapping as Partial<PackMapping>) } : emptyMapping();
    const plan = await this.plan(auth, pack, req, installed ? { version: installed.version, mapping } : null);

    if (!req.dryRun) {
      if (plan.missingFeatures.length) {
        throw new ForbiddenException({
          code: 'pack_features_disabled',
          message: `This pack needs features that are switched off in this organisation: ${plan.missingFeatures.join(', ')}`,
          features: plan.missingFeatures,
        });
      }
      const blocking = plan.conflicts.filter((c) => c.resolution === 'fail');
      if (blocking.length) {
        throw new ConflictException({
          code: 'pack_conflicts',
          message: `Already exists: ${blocking.map((c) => `workspace "${c.name}"`).join(', ')}. Install with onConflict "rename" or rename them first.`,
          conflicts: blocking,
        });
      }
    } else if (plan.missingFeatures.length || plan.conflicts.some((c) => c.resolution === 'fail')) {
      // Nothing to rehearse: report the plan with what blocks it.
      return { ...plan, dryRun: true, installed: false, mapping: emptyMapping() };
    }

    let createdRules: Array<typeof automationRules.$inferSelect> = [];
    try {
      const result = await this.events.transaction(async (tx) => {
        const run = new InstallRun(tx, auth, pack, req, plan, mapping, this.relationSettings, this.settings, this.events, this.limits);
        await run.execute();
        createdRules = run.createdRules;
        const { mapping: finalMapping } = run;
        await this.record(tx, auth, pack, plan, finalMapping, !!installed);
        const out: InstallResult = { ...plan, dryRun: !!req.dryRun, installed: !req.dryRun, mapping: run.createdMapping };
        if (req.dryRun) throw new DryRunRollback(out);
        return out;
      });
      for (const rule of createdRules) await this.engine.reschedule(rule);
      return result;
    } catch (err) {
      if (err instanceof DryRunRollback) return err.result;
      throw toHttp(err);
    } finally {
      if (pack.settings) this.settings.forget(auth.accountId);
    }
  }

  async listInstalled(auth: AuthContext) {
    assertAdmin(auth);
    const rows = await this.db
      .select()
      .from(installedPacks)
      .where(eq(installedPacks.accountId, auth.accountId))
      .orderBy(asc(installedPacks.installedAt));
    return rows.map((r) => {
      const latest = findBuiltInPack(r.packId);
      const mapping = r.mapping as Partial<PackMapping>;
      return {
        id: r.id,
        packId: r.packId,
        name: r.name,
        version: r.version,
        manifest: r.manifest,
        installedByUserId: r.installedByUserId,
        installedAt: r.installedAt.toISOString(),
        upgradedAt: r.upgradedAt?.toISOString() ?? null,
        boardIds: Object.values(mapping.boards ?? {}),
        workspaceIds: Object.values(mapping.workspaces ?? {}),
        latestVersion: latest?.manifest.version ?? null,
        upgradeAvailable: !!latest && compareVersions(latest.manifest.version, r.version) > 0,
      };
    });
  }

  // ------------------------------------------------------------------ plan

  private resolvePack(req: InstallRequest): Pack {
    if (req.pack !== undefined) {
      try {
        return parsePack(req.pack);
      } catch (err) {
        throw toHttp(err);
      }
    }
    if (typeof req.packId === 'string') {
      const found = findBuiltInPack(req.packId);
      if (!found) throw new NotFoundException({ code: 'pack_not_found', message: `No built-in pack "${req.packId}"` });
      return found;
    }
    throw new BadRequestException({ code: 'invalid_pack', message: 'Send packId (a built-in pack) or pack (a pack document)' });
  }

  private async plan(
    auth: AuthContext,
    pack: Pack,
    req: InstallRequest,
    installed: { version: string; mapping: PackMapping } | null,
  ): Promise<InstallPlan> {
    const mapping = installed?.mapping ?? emptyMapping();
    const required = impliedFeatures(pack);
    const missingFeatures: Feature[] = [];
    for (const f of required) if (!(await this.settings.isEnabled(auth.accountId, f))) missingFeatures.push(f);

    // What still exists of an earlier install.
    const alive = await this.aliveIds(mapping);
    const skipped: string[] = [];
    const isNew = (kind: Kind, key: string) => {
      const id = mapping[kind][key];
      if (!id) return true;
      if (!alive.has(id)) skipped.push(`${kind.slice(0, -1)} ${key}`);
      return false;
    };

    const newWorkspaces = pack.workspaces.filter((w) => isNew('workspaces', w.key));
    const existingNames = new Set(
      (await this.db.select({ name: workspaces.name }).from(workspaces).where(eq(workspaces.accountId, auth.accountId))).map((w) =>
        w.name.trim().toLowerCase(),
      ),
    );
    const conflicts: Conflict[] = [];
    for (const w of newWorkspaces) {
      if (!existingNames.has(w.name.trim().toLowerCase())) continue;
      const resolution = req.onConflict === 'rename' ? 'rename' : 'fail';
      let renamedTo: string | undefined;
      if (resolution === 'rename') {
        for (let n = 2; ; n++) {
          const candidate = `${w.name} (${n})`;
          if (!existingNames.has(candidate.toLowerCase())) {
            renamedTo = candidate;
            existingNames.add(candidate.toLowerCase());
            break;
          }
        }
      }
      conflicts.push({ kind: 'workspace', key: w.key, name: w.name, resolution, renamedTo });
    }

    const newTeams = pack.teams.filter((t) => isNew('teams', t.key));
    const teamNames = new Set(
      (await this.db.select({ name: teams.name }).from(teams).where(eq(teams.accountId, auth.accountId))).map((t) => t.name.trim().toLowerCase()),
    );
    const reusedTeams = newTeams.filter((t) => teamNames.has(t.name.trim().toLowerCase())).map((t) => t.name);

    let folderCount = 0;
    for (const w of pack.workspaces) for (const f of w.folders) if (isNew('folders', f.key)) folderCount++;
    const newBoards = pack.boards.filter((b) => isNew('boards', b.key));
    const liveBoards = pack.boards.filter((b) => !newBoards.includes(b) && alive.has(mapping.boards[b.key]));
    const count = (kind: Kind, pick: (b: PackBoard) => Array<{ key: string }>) =>
      [...newBoards, ...liveBoards].reduce((n, b) => n + pick(b).filter((x) => isNew(kind, qualified(b.key, x.key))).length, 0);

    return {
      packId: pack.manifest.id,
      name: pack.manifest.name,
      version: pack.manifest.version,
      mode: installed ? 'upgrade' : 'install',
      installedVersion: installed?.version ?? null,
      requiredFeatures: required,
      missingFeatures,
      conflicts,
      reusedTeams,
      create: {
        workspaces: newWorkspaces.map((w) => ({ key: w.key, name: conflicts.find((c) => c.key === w.key)?.renamedTo ?? w.name })),
        folders: folderCount,
        teams: newTeams.map((t) => ({ key: t.key, name: t.name })),
        boards: newBoards.map((b) => ({ key: b.key, name: b.name, workspace: b.workspace ?? null })),
        columns: count('columns', (b) => b.columns),
        groups: count('groups', (b) => b.groups),
        views: count('views', (b) => b.views),
        automations: count('automations', (b) => b.automations),
        workflows: newBoards.reduce((n, b) => n + (b.agile?.workflows?.length ?? 0), 0),
        items: req.includeSampleItems === false ? 0 : newBoards.reduce((n, b) => n + b.items.length, 0),
        settings: !installed && pack.settings && req.applySettings !== false ? Object.keys(pack.settings) : [],
      },
      skipped: [...new Set(skipped)],
    };
  }

  /** Ids in an earlier install's mapping that still exist (live boards; any other row). */
  private async aliveIds(mapping: PackMapping): Promise<Set<string>> {
    const alive = new Set<string>();
    const check = async (ids: string[], load: (ids: string[]) => Promise<Array<{ id: string }>>) => {
      if (ids.length) for (const r of await load(ids)) alive.add(r.id);
    };
    const v = (k: Kind) => Object.values(mapping[k]);
    await check(v('workspaces'), (ids) => this.db.select({ id: workspaces.id }).from(workspaces).where(inArray(workspaces.id, ids)));
    await check(v('folders'), (ids) => this.db.select({ id: folders.id }).from(folders).where(inArray(folders.id, ids)));
    await check(v('teams'), (ids) => this.db.select({ id: teams.id }).from(teams).where(inArray(teams.id, ids)));
    await check(v('boards'), (ids) =>
      this.db.select({ id: boards.id, a: boards.archivedAt, t: boards.trashedAt }).from(boards).where(inArray(boards.id, ids)).then((rows) => rows.filter((r) => !r.a && !r.t)),
    );
    await check(v('columns'), (ids) => this.db.select({ id: columns.id }).from(columns).where(inArray(columns.id, ids)));
    await check(v('groups'), (ids) => this.db.select({ id: groups.id }).from(groups).where(inArray(groups.id, ids)));
    await check(v('views'), (ids) => this.db.select({ id: boardViews.id }).from(boardViews).where(inArray(boardViews.id, ids)));
    await check(v('automations'), (ids) => this.db.select({ id: automationRules.id }).from(automationRules).where(inArray(automationRules.id, ids)));
    return alive;
  }

  private async record(tx: Tx, auth: AuthContext, pack: Pack, plan: InstallPlan, mapping: PackMapping, upgrade: boolean): Promise<void> {
    const now = new Date();
    if (upgrade) {
      await tx
        .update(installedPacks)
        .set({ version: pack.manifest.version, name: pack.manifest.name, manifest: pack.manifest, mapping, upgradedAt: now, upgradedByUserId: auth.userId })
        .where(and(eq(installedPacks.accountId, auth.accountId), eq(installedPacks.packId, pack.manifest.id)));
    } else {
      await tx.insert(installedPacks).values({
        accountId: auth.accountId,
        packId: pack.manifest.id,
        name: pack.manifest.name,
        version: pack.manifest.version,
        manifest: pack.manifest,
        mapping,
        installedByUserId: auth.userId,
      });
    }
    const created = {
      workspaces: plan.create.workspaces.length,
      boards: plan.create.boards.length,
      columns: plan.create.columns,
      views: plan.create.views,
      automations: plan.create.automations,
      teams: plan.create.teams.length,
      items: plan.create.items,
    };
    await this.audit.record(
      auth,
      {
        action: upgrade ? 'pack.upgraded' : 'pack.installed',
        targetType: 'account',
        targetId: auth.accountId,
        metadata: { packId: pack.manifest.id, version: pack.manifest.version, from: plan.installedVersion, created },
      },
      tx,
    );
    await this.events.record(tx, auth, {
      type: 'account.pack_installed',
      payload: { packId: pack.manifest.id, version: pack.manifest.version, mode: upgrade ? 'upgrade' : 'install', created },
    });
  }
}

// ======================================================================= run

/** One install inside its transaction. `path` tracks where in the pack a failure happened. */
class InstallRun {
  readonly createdMapping = emptyMapping();
  readonly createdRules: Array<typeof automationRules.$inferSelect> = [];
  /** Boards created by this run (trusted by relation checks; they get items, agile, team roles). */
  private readonly newBoards = new Map<string, string>();
  private readonly liveBoards = new Map<string, string>();
  private path = '';

  constructor(
    private readonly tx: Tx,
    private readonly auth: AuthContext,
    private readonly pack: Pack,
    private readonly req: InstallRequest,
    private readonly plan: InstallPlan,
    readonly mapping: PackMapping,
    private readonly relationSettings: RelationSettingsService,
    private readonly settings: SettingsService,
    private readonly events: EventsService,
    private readonly limits: PlanLimitsService,
  ) {}

  async execute(): Promise<void> {
    try {
      await this.applySettings();
      await this.createTeams();
      await this.createWorkspaces();
      await this.createBoards();
      await this.createColumnsAndGroups();
      await this.configureColumns();
      await this.configureBoards();
      await this.createViews();
      await this.createAutomations();
      await this.createItems();
    } catch (err) {
      if (err instanceof PackValidationError || err instanceof DryRunRollback) throw err;
      if (err instanceof HttpException && err.getStatus() === 400) throw new PackValidationError(httpMessage(err), this.path || null);
      if (err instanceof AutomationConfigError || err instanceof SettingsValidationError) throw new PackValidationError(err.message, this.path || null);
      throw err;
    }
  }

  private set(kind: Kind, key: string, id: string) {
    this.mapping[kind][key] = id;
    this.createdMapping[kind][key] = id;
  }

  private isNew(kind: Kind, key: string) {
    return !this.mapping[kind][key];
  }

  // ------------------------------------------------------------- settings

  private async applySettings() {
    if (this.plan.mode !== 'install' || !this.pack.settings || this.req.applySettings === false) return;
    this.path = 'settings';
    const patch = parseSettingsPatch(this.pack.settings);
    await this.settings.applyFragment(this.auth, patch, this.tx, this.pack.manifest.id);
  }

  // ---------------------------------------------------------------- teams

  private async createTeams() {
    const existing = await this.tx.select({ id: teams.id, name: teams.name }).from(teams).where(eq(teams.accountId, this.auth.accountId));
    for (const [i, team] of this.pack.teams.entries()) {
      if (!this.isNew('teams', team.key)) continue;
      this.path = `teams.${i}`;
      const same = existing.find((t) => t.name.trim().toLowerCase() === team.name.trim().toLowerCase());
      if (same) {
        this.set('teams', team.key, same.id);
        continue;
      }
      const [row] = await this.tx
        .insert(teams)
        .values({
          accountId: this.auth.accountId,
          name: team.name,
          description: team.description ?? null,
          color: team.color ?? 'blue',
          createdByUserId: this.auth.userId,
        })
        .returning({ id: teams.id, name: teams.name });
      await this.events.record(this.tx, this.auth, { type: 'account.team_created', payload: { teamId: row.id, name: row.name } });
      this.set('teams', team.key, row.id);
    }
  }

  // ----------------------------------------------------------- workspaces

  private async createWorkspaces() {
    for (const [wi, ws] of this.pack.workspaces.entries()) {
      this.path = `workspaces.${wi}`;
      if (this.isNew('workspaces', ws.key)) {
        const name = this.plan.conflicts.find((c) => c.key === ws.key)?.renamedTo ?? ws.name;
        const [row] = await this.tx
          .insert(workspaces)
          .values({ accountId: this.auth.accountId, name, description: ws.description ?? null, kind: ws.kind, createdByUserId: this.auth.userId })
          .returning({ id: workspaces.id });
        await this.tx.insert(workspaceMembers).values({ workspaceId: row.id, userId: this.auth.userId, role: 'owner' });
        await this.events.record(this.tx, this.auth, { type: 'account.workspace_changed', payload: { workspaceId: row.id, change: 'created' } });
        this.set('workspaces', ws.key, row.id);
      }
      const workspaceId = await this.liveId('workspaces', ws.key, workspaces);
      if (!workspaceId) continue; // deleted since the earlier install: its folders are not recreated
      const ordered = [...ws.folders.filter((f) => !f.parent), ...ws.folders.filter((f) => f.parent)];
      for (const folder of ordered) {
        if (!this.isNew('folders', folder.key)) continue;
        this.path = `workspaces.${wi}.folders.${ws.folders.indexOf(folder)}`;
        const parentFolderId = folder.parent ? (this.mapping.folders[folder.parent] ?? null) : null;
        const siblings = await this.tx.select({ position: folders.position }).from(folders).where(eq(folders.workspaceId, workspaceId));
        const [row] = await this.tx
          .insert(folders)
          .values({
            accountId: this.auth.accountId,
            workspaceId,
            parentFolderId,
            name: folder.name,
            color: folder.color ?? 'grey',
            position: positionAtEnd(siblings.map((s) => s.position)),
            createdByUserId: this.auth.userId,
          })
          .returning({ id: folders.id });
        this.set('folders', folder.key, row.id);
      }
      if (ws.folders.length) {
        await this.events.record(this.tx, this.auth, { type: 'account.workspace_changed', payload: { workspaceId, change: 'folders_changed' } });
      }
    }
  }

  /** The mapped id when its row still exists. */
  private async liveId(kind: Kind, key: string, table: typeof workspaces | typeof folders): Promise<string | null> {
    const id = this.mapping[kind][key];
    if (!id) return null;
    const [row] = await this.tx.select({ id: table.id }).from(table).where(eq(table.id, id)).limit(1);
    return row?.id ?? null;
  }

  // --------------------------------------------------------------- boards

  private async defaultWorkspaceId(): Promise<string> {
    if (this.req.targetWorkspaceId) {
      const [ws] = await this.tx
        .select({ id: workspaces.id })
        .from(workspaces)
        .where(and(eq(workspaces.id, this.req.targetWorkspaceId), eq(workspaces.accountId, this.auth.accountId)))
        .limit(1);
      if (!ws) throw new NotFoundException('targetWorkspaceId is not a workspace of this account');
      return ws.id;
    }
    const [ws] = await this.tx
      .select({ id: workspaces.id })
      .from(workspaces)
      .where(eq(workspaces.accountId, this.auth.accountId))
      .orderBy(asc(workspaces.createdAt))
      .limit(1);
    if (!ws) throw new NotFoundException('This account has no workspace yet');
    return ws.id;
  }

  private async createBoards() {
    const existingIds = this.pack.boards.map((b) => this.mapping.boards[b.key]).filter((id): id is string => !!id);
    const live = existingIds.length
      ? await this.tx.select({ id: boards.id, archivedAt: boards.archivedAt, trashedAt: boards.trashedAt }).from(boards).where(inArray(boards.id, existingIds))
      : [];
    for (const b of this.pack.boards) {
      const id = this.mapping.boards[b.key];
      if (id && live.some((r) => r.id === id && !r.archivedAt && !r.trashedAt)) this.liveBoards.set(b.key, id);
    }

    await this.limits.assertBoards(this.tx, this.auth.accountId, this.pack.boards.filter((b) => this.isNew('boards', b.key)).length);

    let fallbackWorkspace: string | null = null;
    for (const [bi, board] of this.pack.boards.entries()) {
      if (!this.isNew('boards', board.key)) continue;
      this.path = `boards.${bi}`;
      let workspaceId = board.workspace ? this.mapping.workspaces[board.workspace] : undefined;
      if (workspaceId && !(await this.liveId('workspaces', board.workspace!, workspaces))) workspaceId = undefined;
      workspaceId ??= fallbackWorkspace ??= await this.defaultWorkspaceId();
      const folderId = board.folder && board.workspace && this.mapping.workspaces[board.workspace] === workspaceId ? (this.mapping.folders[board.folder] ?? null) : null;
      const [row] = await this.tx
        .insert(boards)
        .values({
          accountId: this.auth.accountId,
          workspaceId,
          folderId,
          name: board.name,
          description: board.description?.trim() || null,
          type: board.type,
          permissionMode: board.permissionMode ?? 'edit_everything',
          createdByUserId: this.auth.userId,
        })
        .returning({ id: boards.id, name: boards.name });
      await this.tx.insert(boardMembers).values({ boardId: row.id, userId: this.auth.userId, role: 'owner' });
      await this.tx.insert(activityLog).values({
        boardId: row.id,
        actorUserId: this.auth.userId,
        event: 'board_created',
        payload: { name: row.name, pack: this.pack.manifest.id, packVersion: this.pack.manifest.version },
      });
      await this.events.record(this.tx, this.auth, { type: 'board.created', boardId: row.id, payload: { name: row.name, workspaceId } });
      this.set('boards', board.key, row.id);
      this.newBoards.set(board.key, row.id);
    }
  }

  /** New boards and the earlier install's boards that are still live: the ones this run may add to. */
  private *targetBoards(): Generator<[number, PackBoard, string]> {
    for (const [bi, board] of this.pack.boards.entries()) {
      const id = this.newBoards.get(board.key) ?? this.liveBoards.get(board.key);
      if (id) yield [bi, board, id];
    }
  }

  // ------------------------------------------------------ columns, groups

  private async createColumnsAndGroups() {
    for (const [bi, board, boardId] of this.targetBoards()) {
      const isNewBoard = this.newBoards.has(board.key);
      const existingCols = isNewBoard ? [] : await this.tx.select({ position: columns.position, scope: columns.scope }).from(columns).where(eq(columns.boardId, boardId));
      const positions: Record<string, number[]> = {
        items: existingCols.filter((c) => c.scope === 'items').map((c) => c.position),
        subitems: existingCols.filter((c) => c.scope === 'subitems').map((c) => c.position),
      };
      for (const [ci, col] of board.columns.entries()) {
        const key = qualified(board.key, col.key);
        if (!this.isNew('columns', key)) continue;
        this.path = `boards.${bi}.columns.${ci}`;
        const position = positionAtEnd(positions[col.scope]);
        positions[col.scope].push(position);
        // Settings referencing other columns/boards are filled in once every id exists (configureColumns).
        const [row] = await this.tx
          .insert(columns)
          .values({
            boardId,
            type: col.type as typeof columns.$inferInsert.type,
            scope: col.scope,
            title: col.title,
            settings: defaultSettingsFor(col.type),
            position,
            width: col.width ?? null,
          })
          .returning({ id: columns.id });
        this.set('columns', key, row.id);
      }

      const existingGroups = isNewBoard ? [] : await this.tx.select({ position: groups.position }).from(groups).where(eq(groups.boardId, boardId));
      const groupPositions = existingGroups.map((g) => g.position);
      for (const [gi, group] of board.groups.entries()) {
        const key = qualified(board.key, group.key);
        if (!this.isNew('groups', key)) continue;
        this.path = `boards.${bi}.groups.${gi}`;
        const position = positionAtEnd(groupPositions);
        groupPositions.push(position);
        const [row] = await this.tx.insert(groups).values({ boardId, title: group.title, color: group.color, position }).returning({ id: groups.id });
        this.set('groups', key, row.id);
      }
      if (isNewBoard && board.groups.length === 0) {
        await this.tx.insert(groups).values({ boardId, title: 'Group 1', color: 'blue', position: 1 });
      }
    }
  }

  /** Column refs for a board: its own columns by bare key, every pack column qualified. */
  private columnRefs(boardKey: string): Map<string, string> {
    const map = new Map<string, string>();
    for (const [k, id] of Object.entries(this.mapping.columns)) {
      map.set(k, id);
      if (k.startsWith(`${boardKey}.`)) map.set(k.slice(boardKey.length + 1), id);
    }
    return map;
  }

  private groupRefs(boardKey: string): Map<string, string> {
    const map = new Map<string, string>();
    for (const [k, id] of Object.entries(this.mapping.groups)) if (k.startsWith(`${boardKey}.`)) map.set(k.slice(boardKey.length + 1), id);
    return map;
  }

  private boardRefs(): Map<string, string> {
    return new Map(Object.entries(this.mapping.boards));
  }

  /**
   * Second pass: settings with references mapped to ids, normalised by the
   * type's registry definition and checked like a column save (relation
   * targets, formula compile, mirror kinds). Formulas go last: they read
   * the result kinds of the columns they reference.
   */
  private async configureColumns() {
    const trusted = new Set(this.newBoards.values());
    const pending: Array<{ path: string; boardKey: string; boardId: string; id: string; type: string; scope: string; settings: unknown }> = [];
    for (const [bi, board, boardId] of this.targetBoards()) {
      board.columns.forEach((col, ci) => {
        const id = this.createdMapping.columns[qualified(board.key, col.key)];
        if (id) pending.push({ path: `boards.${bi}.columns.${ci}.settings`, boardKey: board.key, boardId, id, type: col.type, scope: col.scope, settings: col.settings });
      });
    }
    pending.sort((a, b) => Number(a.type === 'formula') - Number(b.type === 'formula'));
    for (const c of pending) {
      this.path = c.path;
      if (!c.settings) continue;
      const { settings: mapped, unresolved } = remapColumnSettings(c.type, c.settings, this.columnRefs(c.boardKey), this.boardRefs());
      if (unresolved.length) throw new PackValidationError(`unknown references: ${unresolved.join(', ')}`, c.path);
      const normalized = normalizeColumnSettings(c.type, mapped);
      const prepared = await this.relationSettings.prepare(this.auth, c.boardId, c.type, c.scope, normalized, c.id, { exec: this.tx, trustedBoardIds: trusted });
      await this.tx.update(columns).set({ settings: prepared }).where(eq(columns.id, c.id));
      if (!this.newBoards.has(c.boardKey)) {
        await this.tx.insert(activityLog).values({
          boardId: c.boardId,
          actorUserId: this.auth.userId,
          event: 'column_created',
          payload: { columnId: c.id, type: c.type, scope: c.scope, pack: this.pack.manifest.id },
        });
        await this.events.record(this.tx, this.auth, { type: 'board.updated', boardId: c.boardId, payload: { patch: { pack: this.pack.manifest.id } } });
      }
    }
  }

  /** Board-level settings of new boards: assigned column, agile setup/workflows, team roles. */
  private async configureBoards() {
    for (const [bi, board, boardId] of this.targetBoards()) {
      const isNewBoard = this.newBoards.has(board.key);
      const cols = this.columnRefs(board.key);
      if (isNewBoard && board.assignedColumn) {
        this.path = `boards.${bi}.assignedColumn`;
        await this.tx.update(boards).set({ assignedColumnId: cols.get(board.assignedColumn) ?? null }).where(eq(boards.id, boardId));
      }
      if (isNewBoard && board.agile) {
        this.path = `boards.${bi}.agile`;
        const a = board.agile;
        const id = (k: string | undefined) => (k ? cols.get(k) : undefined);
        const ids = (ks: string[] | undefined) => ks?.map((k) => cols.get(k)!).filter(Boolean);
        const blueprint: AgileBlueprint = {
          sprintsEnabled: a.sprintsEnabled,
          estimateColumn: id(a.estimateColumn),
          statusColumn: id(a.statusColumn),
          sprintColumn: id(a.sprintColumn),
          itemTypeColumn: id(a.itemTypeColumn),
          itemTypes: a.itemTypes?.map((t) => ({ ...t, requiredColumns: ids(t.requiredColumns) })),
          defaultItemTypeId: a.defaultItemTypeId,
          workflows: a.workflows?.map((w) => ({
            ...w,
            column: id(w.column)!,
            transitions: w.transitions.map((r) => ({ ...r, conditions: r.conditions && { ...r.conditions, requiredColumns: ids(r.conditions.requiredColumns) } })),
          })),
        };
        await applyAgileBlueprint(this.tx, boardId, blueprint, 'id');
      }
      for (const [ri, role] of board.teamRoles.entries()) {
        // Upgrades add team roles only for teams that are new in this version.
        if (!isNewBoard && !this.createdMapping.teams[role.team]) continue;
        this.path = `boards.${bi}.teamRoles.${ri}`;
        const teamId = this.mapping.teams[role.team];
        if (!teamId) continue;
        await this.tx.insert(boardTeamMembers).values({ boardId, teamId, role: role.role }).onConflictDoNothing();
      }
      if (board.teamRoles.length) {
        await this.events.record(this.tx, this.auth, { type: 'board.updated', boardId, payload: { patch: { membersChanged: true } } });
      }
    }
  }

  // ---------------------------------------------------------------- views

  private async boardShapeColumns(boardId: string) {
    const rows = await this.tx.select().from(columns).where(eq(columns.boardId, boardId)).orderBy(asc(columns.position));
    return rows.map((c) => ({ id: c.id, type: c.type, title: c.title, settings: c.settings, position: c.position, scope: c.scope }));
  }

  private async createViews() {
    for (const [bi, board, boardId] of this.targetBoards()) {
      const isNewBoard = this.newBoards.has(board.key);
      const fresh = board.views.filter((v) => this.isNew('views', qualified(board.key, v.key)));
      if (!fresh.length && !isNewBoard) continue;
      const cols = await this.boardShapeColumns(boardId);
      const groupIds = (await this.tx.select({ id: groups.id }).from(groups).where(eq(groups.boardId, boardId))).map((g) => g.id);
      const existing = isNewBoard ? [] : await this.tx.select({ position: boardViews.position }).from(boardViews).where(eq(boardViews.boardId, boardId));
      const positions = existing.map((v) => v.position);
      const hasDefault = fresh.some((v) => v.isDefault);
      for (const view of fresh) {
        this.path = `boards.${bi}.views.${board.views.indexOf(view)}`;
        const { config: mapped, unresolved } = remapViewConfigRefs(view.config, this.columnRefs(board.key), this.groupRefs(board.key));
        if (unresolved.length) throw new PackValidationError(`unknown references: ${unresolved.join(', ')}`, `${this.path}.config`);
        const config = validateViewConfig(mapped, cols, groupIds);
        const position = positionAtEnd(positions);
        positions.push(position);
        const [row] = await this.tx
          .insert(boardViews)
          .values({
            boardId,
            type: view.type,
            name: view.name,
            config,
            isDefault: isNewBoard ? (hasDefault ? !!view.isDefault : view === fresh[0]) : false,
            position,
            createdByUserId: this.auth.userId,
          })
          .returning({ id: boardViews.id });
        this.set('views', qualified(board.key, view.key), row.id);
        if (!isNewBoard) await this.events.record(this.tx, this.auth, { type: 'views.changed', boardId, payload: { viewId: row.id, change: 'created' } });
      }
      if (isNewBoard && fresh.length === 0) {
        await this.tx.insert(boardViews).values({ boardId, type: 'table', name: 'Main Table', isDefault: true, position: 1, createdByUserId: this.auth.userId });
      }
    }
  }

  // ---------------------------------------------------------- automations

  private async createAutomations() {
    const memberIds = new Set(
      (
        await this.tx
          .select({ id: accountMembers.userId })
          .from(accountMembers)
          .where(and(eq(accountMembers.accountId, this.auth.accountId), eq(accountMembers.status, 'active')))
      ).map((m) => m.id),
    );
    const timezone = await this.settings.timezoneFor(this.auth.accountId);
    for (const [bi, board, boardId] of this.targetBoards()) {
      const fresh = board.automations.filter((a) => this.isNew('automations', qualified(board.key, a.key)));
      if (!fresh.length) continue;
      const cols = await this.boardShapeColumns(boardId);
      const groupRows = await this.tx.select({ id: groups.id, title: groups.title }).from(groups).where(eq(groups.boardId, boardId)).orderBy(asc(groups.position));
      const colRefs = this.columnRefs(board.key);
      for (const rule of fresh) {
        this.path = `boards.${bi}.automations.${board.automations.indexOf(rule)}`;
        const remapped = remapAutomationRefs(rule, {
          columns: colRefs,
          groups: this.groupRefs(board.key),
          boards: this.boardRefs(),
          groupsOfBoard: (k) => this.groupRefs(k),
        });
        if (remapped.unresolved.length) throw new PackValidationError(`unknown references: ${remapped.unresolved.join(', ')}`, this.path);
        const input = parseRuleInput({
          name: rule.name,
          trigger: remapped.trigger,
          conditions: remapped.conditions,
          actions: remapped.actions.map((a) => remapTemplates(a, colRefs)),
          timezone: rule.timezone ?? timezone,
          enabled: rule.enabled,
          recipeKey: rule.recipeKey,
        });
        const shape = await this.shape(boardId, cols, groupRows, memberIds, remapped.actions);
        const config = validateRuleConfig(input, shape);
        const [row] = await this.tx
          .insert(automationRules)
          .values({
            accountId: this.auth.accountId,
            boardId,
            name: input.name ?? describeRule(config, shape),
            triggerType: config.trigger.type,
            trigger: config.trigger,
            conditions: config.conditions,
            actions: config.actions,
            timezone: config.timezone,
            recipeKey: input.recipeKey ?? null,
            enabled: input.enabled ?? true,
            // The installing admin is the rule's authority.
            createdByUserId: this.auth.userId,
            updatedByUserId: this.auth.userId,
          })
          .returning();
        await this.events.record(this.tx, this.auth, {
          type: 'automation.changed',
          boardId,
          payload: { automationId: row.id, change: 'created', enabled: row.enabled },
        });
        this.set('automations', qualified(board.key, rule.key), row.id);
        this.createdRules.push(row);
      }
    }
  }

  private async shape(
    boardId: string,
    cols: Awaited<ReturnType<InstallRun['boardShapeColumns']>>,
    groupRows: Array<{ id: string; title: string }>,
    memberIds: ReadonlySet<string>,
    actions: Array<Record<string, unknown>>,
  ): Promise<BoardShape> {
    const targets = new Map<string, { name: string; groupIds: string[] }>();
    for (const a of actions) {
      if (a.type !== 'move_to_board' || typeof a.boardId !== 'string' || a.boardId === boardId) continue;
      const [b] = await this.tx.select({ id: boards.id, name: boards.name }).from(boards).where(and(eq(boards.id, a.boardId), eq(boards.accountId, this.auth.accountId))).limit(1);
      if (!b) continue;
      const g = await this.tx.select({ id: groups.id }).from(groups).where(eq(groups.boardId, b.id));
      targets.set(b.id, { name: b.name, groupIds: g.map((x) => x.id) });
    }
    return { boardId, columns: cols, groups: groupRows, memberIds, boards: targets };
  }

  // ---------------------------------------------------------------- items

  private async createItems() {
    if (this.req.includeSampleItems === false) return;
    for (const [bi, board, boardId] of this.targetBoards()) {
      if (!this.newBoards.has(board.key) || board.items.length === 0) continue;
      const cols = new Map(
        (await this.tx.select().from(columns).where(eq(columns.boardId, boardId))).map((c) => [c.id, { type: c.type, settings: (c.settings ?? {}) as ColumnSettings }]),
      );
      const colRefs = this.columnRefs(board.key);
      const groupRefs = this.groupRefs(board.key);
      let serial = 0;
      let position = 0;
      const writeCells = async (itemId: string, cells: Record<string, unknown> | undefined, path: string) => {
        for (const [key, raw] of Object.entries(cells ?? {})) {
          this.path = `${path}.cells.${key}`;
          const columnId = colRefs.get(key)!;
          const column = cols.get(columnId)!;
          const value = normalizeColumnValue(column.type, column.settings, raw);
          if (value !== null) await this.tx.insert(columnValues).values({ itemId, columnId, value, updatedByUserId: this.auth.userId });
        }
      };
      for (const [ii, spec] of board.items.entries()) {
        this.path = `boards.${bi}.items.${ii}`;
        const [item] = await this.tx
          .insert(items)
          .values({
            boardId,
            groupId: groupRefs.get(spec.group)!,
            name: spec.name,
            position: ++position,
            serial: ++serial,
            createdByUserId: this.auth.userId,
            updatedByUserId: this.auth.userId,
          })
          .returning({ id: items.id, groupId: items.groupId });
        await writeCells(item.id, spec.cells, `boards.${bi}.items.${ii}`);
        for (const [si, sub] of (spec.subitems ?? []).entries()) {
          const [child] = await this.tx
            .insert(items)
            .values({
              boardId,
              groupId: item.groupId,
              parentItemId: item.id,
              name: sub.name,
              position: si + 1,
              serial: ++serial,
              createdByUserId: this.auth.userId,
              updatedByUserId: this.auth.userId,
            })
            .returning({ id: items.id });
          await writeCells(child.id, sub.cells, `boards.${bi}.items.${ii}.subitems.${si}`);
        }
      }
    }
  }
}

const COLUMN_PLACEHOLDER = /\{column:([A-Za-z0-9_.:-]{1,100})\}/g;

/** `{column:<ref>}` placeholders in an action's message/name/body, mapped through `columns` (both directions). */
export function remapTemplates(action: Record<string, unknown>, columnRefs: Map<string, string>): Record<string, unknown> {
  const out = { ...action };
  for (const field of ['message', 'name', 'body']) {
    if (typeof out[field] === 'string') {
      out[field] = (out[field] as string).replace(COLUMN_PLACEHOLDER, (whole, ref: string) => {
        const mapped = columnRefs.get(ref);
        return mapped ? `{column:${mapped}}` : whole;
      });
    }
  }
  return out;
}

function assertAdmin(auth: AuthContext): void {
  if (auth.role !== 'admin') {
    throw new ForbiddenException({ code: 'admin_only', message: 'Only account admins can install, upgrade or export solution packs' });
  }
}

export { assertAdmin as assertPackAdmin };

function httpMessage(err: HttpException): string {
  const body = err.getResponse();
  if (typeof body === 'string') return body;
  const message = (body as { message?: unknown }).message;
  return Array.isArray(message) ? message.join('; ') : String(message ?? err.message);
}

export function toHttp(err: unknown): unknown {
  if (err instanceof PackValidationError) {
    return new BadRequestException({ statusCode: 400, error: 'Bad Request', code: 'invalid_pack', message: err.message, path: err.path });
  }
  return err;
}
