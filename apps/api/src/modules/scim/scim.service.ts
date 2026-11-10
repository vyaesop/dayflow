import { ForbiddenException, HttpException, Inject, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, asc, count, eq, inArray, isNull } from 'drizzle-orm';
import { createHash, randomBytes } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import { accountMembers, scimExternalIds, scimTokens, ssoConnections, teamMembers, teams, userProfiles, users } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { EventsService } from '../events/events.service';
import { AuditService, type AuditActor } from '../security/audit.service';
import { MemberProvisioningService, type AccountRole } from '../security/member-provisioning.service';
import { flattenPatchOps, parseScimFilter, scimBool, ScimFilterError, type PatchOp } from './scim-filter';

export const SCHEMA_USER = 'urn:ietf:params:scim:schemas:core:2.0:User';
export const SCHEMA_GROUP = 'urn:ietf:params:scim:schemas:core:2.0:Group';
export const SCHEMA_LIST = 'urn:ietf:params:scim:api:messages:2.0:ListResponse';
export const SCHEMA_ERROR = 'urn:ietf:params:scim:api:messages:2.0:Error';
export const SCHEMA_PATCH = 'urn:ietf:params:scim:api:messages:2.0:PatchOp';

/** An RFC 7644 §3.12 error. */
export class ScimError extends HttpException {
  constructor(status: number, detail: string, scimType?: string) {
    super({ schemas: [SCHEMA_ERROR], status: String(status), detail, ...(scimType ? { scimType } : {}) }, status);
  }
}

export interface ScimCaller {
  accountId: string;
  ip?: string | null;
  userAgent?: string;
}

interface ScimUserInput {
  userName?: string;
  externalId?: string;
  active?: unknown;
  displayName?: string;
  name?: { givenName?: string; familyName?: string; formatted?: string };
  emails?: Array<{ value?: string; primary?: boolean | string }>;
}

function sha256(v: string): string {
  return createHash('sha256').update(v).digest('hex');
}

const MAX_COUNT = 200;

/**
 * SCIM 2.0 provisioning (RFC 7643/7644) for one account, authenticated by a
 * per-account bearer token. Users map to account memberships (id = the
 * Dayflow user id, userName = email); Groups map to the account's teams.
 * `active: false` deactivates the membership, which revokes the member's
 * sessions — and the request guard then refuses their access and API
 * tokens on the next call.
 */
@Injectable()
export class ScimService {
  private readonly base: string;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly provisioning: MemberProvisioningService,
    private readonly events: EventsService,
    private readonly audit: AuditService,
    config: ConfigService<Env, true>,
  ) {
    this.base = `${config.get('PUBLIC_BASE_URL', { infer: true }) ?? `http://localhost:${config.get('PORT', { infer: true })}`}/v1/scim/v2`;
  }

  // ------------------------------------------------------------- tokens

  async authenticate(raw: string): Promise<string | null> {
    if (!raw.startsWith('dfs_')) return null;
    const [row] = await this.db
      .update(scimTokens)
      .set({ lastUsedAt: new Date() })
      .where(and(eq(scimTokens.tokenHash, sha256(raw)), isNull(scimTokens.revokedAt)))
      .returning({ accountId: scimTokens.accountId });
    return row?.accountId ?? null;
  }

  async tokenStatus(auth: AuthContext) {
    this.assertAdmin(auth);
    const [row] = await this.db
      .select()
      .from(scimTokens)
      .where(and(eq(scimTokens.accountId, auth.accountId), isNull(scimTokens.revokedAt)))
      .limit(1);
    return {
      baseUrl: this.base,
      active: !!row,
      hint: row?.hint ?? null,
      createdAt: row?.createdAt.toISOString() ?? null,
      lastUsedAt: row?.lastUsedAt?.toISOString() ?? null,
    };
  }

  /** Issues a new token and revokes the previous one. The raw token is returned once. */
  async rotateToken(auth: AuthContext): Promise<{ token: string; baseUrl: string; hint: string }> {
    this.assertAdmin(auth);
    const token = `dfs_${randomBytes(32).toString('base64url')}`;
    const hint = token.slice(-4);
    await this.db.transaction(async (tx) => {
      await tx.update(scimTokens).set({ revokedAt: new Date() }).where(and(eq(scimTokens.accountId, auth.accountId), isNull(scimTokens.revokedAt)));
      await tx.insert(scimTokens).values({ accountId: auth.accountId, tokenHash: sha256(token), hint, createdByUserId: auth.userId });
      await this.audit.record(auth, { action: 'scim.token_rotated', targetType: 'account', targetId: auth.accountId, metadata: { hint } }, tx);
    });
    return { token, baseUrl: this.base, hint };
  }

  async revokeToken(auth: AuthContext): Promise<void> {
    this.assertAdmin(auth);
    await this.db.update(scimTokens).set({ revokedAt: new Date() }).where(and(eq(scimTokens.accountId, auth.accountId), isNull(scimTokens.revokedAt)));
    await this.audit.record(auth, { action: 'scim.token_revoked', targetType: 'account', targetId: auth.accountId });
  }

  // -------------------------------------------------------------- users

  async listUsers(caller: ScimCaller, query: { filter?: string; startIndex?: string; count?: string }) {
    const filter = this.filter(query.filter);
    const conds = [eq(accountMembers.accountId, caller.accountId)];
    if (filter) {
      if (filter.attribute === 'username' || filter.attribute === 'emails.value' || filter.attribute === 'emails') {
        conds.push(eq(users.email, filter.value.trim().toLowerCase()));
      } else if (filter.attribute === 'externalid') {
        const ids = await this.idsForExternal(caller.accountId, 'User', filter.value);
        if (!ids.length) return this.list([], 0, 1);
        conds.push(inArray(accountMembers.userId, ids));
      } else if (filter.attribute === 'id') {
        if (!/^[0-9a-f-]{36}$/i.test(filter.value)) return this.list([], 0, 1);
        conds.push(eq(accountMembers.userId, filter.value));
      } else {
        throw new ScimError(400, `Filtering on ${filter.attribute} is not supported`, 'invalidFilter');
      }
    }
    const { startIndex, take } = page(query);
    const where = and(...conds);
    const [total] = await this.db.select({ n: count() }).from(accountMembers).innerJoin(users, eq(users.id, accountMembers.userId)).where(where);
    const rows = await this.db
      .select({ userId: accountMembers.userId })
      .from(accountMembers)
      .innerJoin(users, eq(users.id, accountMembers.userId))
      .where(where)
      .orderBy(asc(accountMembers.createdAt), asc(accountMembers.id))
      .offset(startIndex - 1)
      .limit(take);
    const resources = await Promise.all(rows.map((r) => this.userResource(caller.accountId, r.userId)));
    return this.list(resources, Number(total?.n ?? 0), startIndex);
  }

  async getUser(caller: ScimCaller, id: string) {
    return this.userResource(caller.accountId, id);
  }

  async createUser(caller: ScimCaller, body: ScimUserInput) {
    const email = (body.userName ?? body.emails?.find((e) => scimBool(e.primary))?.value ?? body.emails?.[0]?.value ?? '').trim().toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new ScimError(400, 'userName must be an email address', 'invalidValue');
    const active = scimBool(body.active) ?? true;
    const role = await this.defaultRole(caller.accountId);
    const userId = await this.events.transaction(async (tx) => {
      const { userId } = await this.provisioning.ensureUser(tx, email, fullNameOf(body));
      if (await this.provisioning.membership(caller.accountId, userId, tx)) {
        throw new ScimError(409, 'A user with this userName already exists in the account', 'uniqueness');
      }
      await this.provisioning.addMember(tx, { accountId: caller.accountId, userId: null }, caller.accountId, userId, role, active);
      if (body.externalId) await this.setExternalId(tx, caller.accountId, 'User', userId, body.externalId);
      await this.audit.record(this.actor(caller), { action: 'scim.user_created', targetType: 'user', targetId: userId, metadata: { email, role, active } }, tx);
      return userId;
    });
    return this.userResource(caller.accountId, userId);
  }

  async replaceUser(caller: ScimCaller, id: string, body: ScimUserInput) {
    await this.requireMember(caller.accountId, id);
    const ops: Array<{ op: 'replace'; path: string; value: unknown }> = [];
    if (body.active !== undefined) ops.push({ op: 'replace', path: 'active', value: body.active });
    if (body.externalId !== undefined) ops.push({ op: 'replace', path: 'externalId', value: body.externalId });
    const name = fullNameOf(body);
    if (name) ops.push({ op: 'replace', path: 'displayName', value: name });
    return this.applyUserOps(caller, id, ops);
  }

  async patchUser(caller: ScimCaller, id: string, body: { Operations?: PatchOp[] }) {
    await this.requireMember(caller.accountId, id);
    let ops;
    try {
      ops = flattenPatchOps(body.Operations ?? []);
    } catch (err) {
      throw new ScimError(400, (err as Error).message, 'invalidSyntax');
    }
    return this.applyUserOps(caller, id, ops);
  }

  private async applyUserOps(caller: ScimCaller, userId: string, ops: Array<{ op: string; path: string; value: unknown }>) {
    const [profile] = await this.db.select().from(userProfiles).where(eq(userProfiles.userId, userId)).limit(1);
    const parts = splitName(profile?.fullName ?? '');
    let nameChanged = false;
    let activeChange: boolean | undefined;
    const changed: string[] = [];
    for (const { op, path, value } of ops) {
      const key = path.toLowerCase();
      if (key === 'active') {
        const v = op === 'remove' ? false : scimBool(value);
        if (v === undefined) throw new ScimError(400, 'active must be a boolean', 'invalidValue');
        activeChange = v;
      } else if (key === 'externalid') {
        await this.setExternalId(this.db, caller.accountId, 'User', userId, op === 'remove' ? null : String(value ?? ''));
        changed.push('externalId');
      } else if (key === 'name.givenname') {
        parts.given = op === 'remove' ? '' : String(value ?? '');
        nameChanged = true;
      } else if (key === 'name.familyname') {
        parts.family = op === 'remove' ? '' : String(value ?? '');
        nameChanged = true;
      } else if (key === 'displayname' || key === 'name.formatted') {
        if (op !== 'remove' && value) {
          const s = splitName(String(value));
          parts.given = s.given;
          parts.family = s.family;
          nameChanged = true;
        }
      }
      // userName/emails/title and other attributes are accepted and ignored:
      // the email is the login identity shared with other accounts.
    }
    if (nameChanged && profile) {
      const fullName = [parts.given, parts.family].filter(Boolean).join(' ').trim() || profile.fullName;
      await this.db.update(userProfiles).set({ fullName: fullName.slice(0, 120), updatedAt: new Date() }).where(eq(userProfiles.userId, userId));
      changed.push('name');
    }
    if (activeChange !== undefined) {
      const current = await this.provisioning.membership(caller.accountId, userId);
      if (current && (current.status === 'active') !== activeChange) {
        if (!activeChange && current.role === 'admin') await this.assertNotLastActiveAdmin(caller.accountId);
        await this.provisioning.setActive({ accountId: caller.accountId, userId: null }, caller.accountId, userId, activeChange);
        await this.audit.record(this.actor(caller), {
          action: activeChange ? 'scim.user_reactivated' : 'scim.user_deactivated',
          targetType: 'user',
          targetId: userId,
        });
      }
    }
    if (changed.length) await this.audit.record(this.actor(caller), { action: 'scim.user_updated', targetType: 'user', targetId: userId, metadata: { changed } });
    return this.userResource(caller.accountId, userId);
  }

  async deleteUser(caller: ScimCaller, id: string): Promise<void> {
    const m = await this.requireMember(caller.accountId, id);
    if (m.role === 'admin' && m.status === 'active') await this.assertNotLastActiveAdmin(caller.accountId);
    await this.provisioning.remove({ accountId: caller.accountId, userId: null }, caller.accountId, id);
    await this.db
      .delete(scimExternalIds)
      .where(and(eq(scimExternalIds.accountId, caller.accountId), eq(scimExternalIds.resourceType, 'User'), eq(scimExternalIds.resourceId, id)));
    await this.audit.record(this.actor(caller), { action: 'scim.user_deleted', targetType: 'user', targetId: id });
  }

  private async userResource(accountId: string, userId: string) {
    const [row] = await this.db
      .select({
        userId: accountMembers.userId,
        status: accountMembers.status,
        createdAt: accountMembers.createdAt,
        email: users.email,
        updatedAt: users.updatedAt,
        fullName: userProfiles.fullName,
      })
      .from(accountMembers)
      .innerJoin(users, eq(users.id, accountMembers.userId))
      .leftJoin(userProfiles, eq(userProfiles.userId, accountMembers.userId))
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.userId, userId)))
      .limit(1);
    if (!row) throw new ScimError(404, 'User not found');
    const externalId = await this.externalId(accountId, 'User', userId);
    const name = splitName(row.fullName ?? '');
    return {
      schemas: [SCHEMA_USER],
      id: row.userId,
      ...(externalId ? { externalId } : {}),
      userName: row.email,
      name: { formatted: row.fullName ?? row.email, givenName: name.given, familyName: name.family },
      displayName: row.fullName ?? row.email,
      emails: [{ value: row.email, type: 'work', primary: true }],
      active: row.status === 'active',
      meta: {
        resourceType: 'User',
        created: row.createdAt.toISOString(),
        lastModified: row.updatedAt.toISOString(),
        location: `${this.base}/Users/${row.userId}`,
      },
    };
  }

  // ------------------------------------------------------------- groups

  async listGroups(caller: ScimCaller, query: { filter?: string; startIndex?: string; count?: string; excludedAttributes?: string }) {
    const filter = this.filter(query.filter);
    const conds = [eq(teams.accountId, caller.accountId)];
    if (filter) {
      if (filter.attribute === 'displayname') conds.push(eq(teams.name, filter.value));
      else if (filter.attribute === 'externalid') {
        const ids = await this.idsForExternal(caller.accountId, 'Group', filter.value);
        if (!ids.length) return this.list([], 0, 1);
        conds.push(inArray(teams.id, ids));
      } else if (filter.attribute === 'id') {
        if (!/^[0-9a-f-]{36}$/i.test(filter.value)) return this.list([], 0, 1);
        conds.push(eq(teams.id, filter.value));
      } else throw new ScimError(400, `Filtering on ${filter.attribute} is not supported`, 'invalidFilter');
    }
    const { startIndex, take } = page(query);
    const [total] = await this.db.select({ n: count() }).from(teams).where(and(...conds));
    const rows = await this.db.select({ id: teams.id }).from(teams).where(and(...conds)).orderBy(asc(teams.createdAt), asc(teams.id)).offset(startIndex - 1).limit(take);
    const withMembers = !(query.excludedAttributes ?? '').toLowerCase().includes('members');
    const resources = await Promise.all(rows.map((r) => this.groupResource(caller.accountId, r.id, withMembers)));
    return this.list(resources, Number(total?.n ?? 0), startIndex);
  }

  async getGroup(caller: ScimCaller, id: string) {
    return this.groupResource(caller.accountId, id, true);
  }

  async createGroup(caller: ScimCaller, body: { displayName?: string; externalId?: string; members?: Array<{ value?: string }> }) {
    const name = body.displayName?.trim();
    if (!name) throw new ScimError(400, 'displayName is required', 'invalidValue');
    const [exists] = await this.db.select({ id: teams.id }).from(teams).where(and(eq(teams.accountId, caller.accountId), eq(teams.name, name))).limit(1);
    if (exists) throw new ScimError(409, 'A group with this displayName already exists', 'uniqueness');
    const [team] = await this.db.insert(teams).values({ accountId: caller.accountId, name: name.slice(0, 200) }).returning();
    if (body.externalId) await this.setExternalId(this.db, caller.accountId, 'Group', team.id, body.externalId);
    await this.addTeamMembers(caller.accountId, team.id, (body.members ?? []).map((m) => m.value ?? ''));
    await this.audit.record(this.actor(caller), { action: 'scim.group_created', targetType: 'team', targetId: team.id, metadata: { name } });
    return this.groupResource(caller.accountId, team.id, true);
  }

  async replaceGroup(caller: ScimCaller, id: string, body: { displayName?: string; externalId?: string; members?: Array<{ value?: string }> }) {
    await this.requireTeam(caller.accountId, id);
    if (body.displayName?.trim()) await this.db.update(teams).set({ name: body.displayName.trim().slice(0, 200) }).where(eq(teams.id, id));
    if (body.externalId !== undefined) await this.setExternalId(this.db, caller.accountId, 'Group', id, body.externalId);
    if (body.members) {
      await this.db.delete(teamMembers).where(eq(teamMembers.teamId, id));
      await this.addTeamMembers(caller.accountId, id, body.members.map((m) => m.value ?? ''));
    }
    await this.audit.record(this.actor(caller), { action: 'scim.group_updated', targetType: 'team', targetId: id, metadata: { replace: true } });
    return this.groupResource(caller.accountId, id, true);
  }

  async patchGroup(caller: ScimCaller, id: string, body: { Operations?: PatchOp[] }) {
    await this.requireTeam(caller.accountId, id);
    let ops;
    try {
      ops = flattenPatchOps(body.Operations ?? []);
    } catch (err) {
      throw new ScimError(400, (err as Error).message, 'invalidSyntax');
    }
    const memberIds = (v: unknown): string[] =>
      (Array.isArray(v) ? v : v ? [v] : []).map((m) => (typeof m === 'object' && m ? String((m as { value?: unknown }).value ?? '') : String(m)));
    for (const { op, path, value } of ops) {
      const key = path.toLowerCase();
      const filtered = /^members\[value eq "([^"]+)"\]$/i.exec(path);
      if (key === 'displayname' && op !== 'remove' && value) {
        await this.db.update(teams).set({ name: String(value).slice(0, 200) }).where(eq(teams.id, id));
      } else if (key === 'externalid') {
        await this.setExternalId(this.db, caller.accountId, 'Group', id, op === 'remove' ? null : String(value ?? ''));
      } else if (filtered && op === 'remove') {
        await this.db.delete(teamMembers).where(and(eq(teamMembers.teamId, id), eq(teamMembers.userId, filtered[1])));
      } else if (key === 'members') {
        if (op === 'add') await this.addTeamMembers(caller.accountId, id, memberIds(value));
        else if (op === 'remove') {
          const ids = memberIds(value).filter((v) => /^[0-9a-f-]{36}$/i.test(v));
          if (value === undefined) await this.db.delete(teamMembers).where(eq(teamMembers.teamId, id));
          else if (ids.length) await this.db.delete(teamMembers).where(and(eq(teamMembers.teamId, id), inArray(teamMembers.userId, ids)));
        } else {
          await this.db.delete(teamMembers).where(eq(teamMembers.teamId, id));
          await this.addTeamMembers(caller.accountId, id, memberIds(value));
        }
      }
    }
    await this.audit.record(this.actor(caller), { action: 'scim.group_updated', targetType: 'team', targetId: id, metadata: { ops: ops.map((o) => `${o.op} ${o.path}`) } });
    return this.groupResource(caller.accountId, id, true);
  }

  async deleteGroup(caller: ScimCaller, id: string): Promise<void> {
    await this.requireTeam(caller.accountId, id);
    await this.db.delete(teams).where(eq(teams.id, id));
    await this.db
      .delete(scimExternalIds)
      .where(and(eq(scimExternalIds.accountId, caller.accountId), eq(scimExternalIds.resourceType, 'Group'), eq(scimExternalIds.resourceId, id)));
    await this.audit.record(this.actor(caller), { action: 'scim.group_deleted', targetType: 'team', targetId: id });
  }

  private async addTeamMembers(accountId: string, teamId: string, ids: string[]): Promise<void> {
    const valid = ids.filter((v) => /^[0-9a-f-]{36}$/i.test(v));
    if (!valid.length) return;
    const members = await this.db
      .select({ userId: accountMembers.userId })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, accountId), inArray(accountMembers.userId, valid)));
    if (members.length) {
      await this.db.insert(teamMembers).values(members.map((m) => ({ teamId, userId: m.userId }))).onConflictDoNothing();
    }
  }

  private async groupResource(accountId: string, id: string, withMembers: boolean) {
    const team = await this.requireTeam(accountId, id);
    const externalId = await this.externalId(accountId, 'Group', id);
    const members = withMembers
      ? await this.db
          .select({ value: teamMembers.userId, display: users.email })
          .from(teamMembers)
          .innerJoin(users, eq(users.id, teamMembers.userId))
          .where(eq(teamMembers.teamId, id))
      : undefined;
    return {
      schemas: [SCHEMA_GROUP],
      id: team.id,
      ...(externalId ? { externalId } : {}),
      displayName: team.name,
      ...(members ? { members: members.map((m) => ({ value: m.value, display: m.display, $ref: `${this.base}/Users/${m.value}` })) } : {}),
      meta: { resourceType: 'Group', created: team.createdAt.toISOString(), lastModified: team.createdAt.toISOString(), location: `${this.base}/Groups/${team.id}` },
    };
  }

  // ------------------------------------------------------------ helpers

  private filter(raw: string | undefined) {
    try {
      return parseScimFilter(raw);
    } catch (err) {
      if (err instanceof ScimFilterError) throw new ScimError(400, err.message, 'invalidFilter');
      throw err;
    }
  }

  private list(resources: unknown[], total: number, startIndex: number) {
    return { schemas: [SCHEMA_LIST], totalResults: total, startIndex, itemsPerPage: resources.length, Resources: resources };
  }

  private actor(caller: ScimCaller): AuditActor {
    return { accountId: caller.accountId, actorType: 'scim', ip: caller.ip, userAgent: caller.userAgent };
  }

  private async requireMember(accountId: string, userId: string) {
    if (!/^[0-9a-f-]{36}$/i.test(userId)) throw new ScimError(404, 'User not found');
    const m = await this.provisioning.membership(accountId, userId);
    if (!m) throw new ScimError(404, 'User not found');
    return m;
  }

  private async requireTeam(accountId: string, id: string) {
    if (!/^[0-9a-f-]{36}$/i.test(id)) throw new ScimError(404, 'Group not found');
    const [team] = await this.db.select().from(teams).where(and(eq(teams.id, id), eq(teams.accountId, accountId))).limit(1);
    if (!team) throw new ScimError(404, 'Group not found');
    return team;
  }

  private async assertNotLastActiveAdmin(accountId: string): Promise<void> {
    const [admins] = await this.db
      .select({ n: count() })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.role, 'admin'), eq(accountMembers.status, 'active')));
    if (Number(admins?.n ?? 0) <= 1) throw new ScimError(400, 'The account must keep at least one active admin', 'mutability');
  }

  private async defaultRole(accountId: string): Promise<AccountRole> {
    const [conn] = await this.db.select({ role: ssoConnections.defaultRole }).from(ssoConnections).where(eq(ssoConnections.accountId, accountId)).limit(1);
    return (conn?.role as AccountRole | undefined) ?? 'member';
  }

  private async externalId(accountId: string, type: 'User' | 'Group', id: string): Promise<string | null> {
    const [row] = await this.db
      .select({ externalId: scimExternalIds.externalId })
      .from(scimExternalIds)
      .where(and(eq(scimExternalIds.accountId, accountId), eq(scimExternalIds.resourceType, type), eq(scimExternalIds.resourceId, id)))
      .limit(1);
    return row?.externalId ?? null;
  }

  private async idsForExternal(accountId: string, type: 'User' | 'Group', externalId: string): Promise<string[]> {
    const rows = await this.db
      .select({ id: scimExternalIds.resourceId })
      .from(scimExternalIds)
      .where(and(eq(scimExternalIds.accountId, accountId), eq(scimExternalIds.resourceType, type), eq(scimExternalIds.externalId, externalId)));
    return rows.map((r) => r.id);
  }

  private async setExternalId(exec: Pick<Database, 'insert' | 'delete'>, accountId: string, type: 'User' | 'Group', id: string, externalId: string | null): Promise<void> {
    if (!externalId) {
      await exec
        .delete(scimExternalIds)
        .where(and(eq(scimExternalIds.accountId, accountId), eq(scimExternalIds.resourceType, type), eq(scimExternalIds.resourceId, id)));
      return;
    }
    await exec
      .insert(scimExternalIds)
      .values({ accountId, resourceType: type, resourceId: id, externalId })
      .onConflictDoUpdate({ target: [scimExternalIds.accountId, scimExternalIds.resourceType, scimExternalIds.resourceId], set: { externalId, updatedAt: new Date() } });
  }

  private assertAdmin(auth: AuthContext): void {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can manage SCIM provisioning');
  }
}

function page(query: { startIndex?: string; count?: string }): { startIndex: number; take: number } {
  const startIndex = Math.max(1, Number.parseInt(query.startIndex ?? '1', 10) || 1);
  const c = Number.parseInt(query.count ?? '100', 10);
  return { startIndex, take: Math.min(Math.max(Number.isNaN(c) ? 100 : c, 0), MAX_COUNT) };
}

function fullNameOf(body: ScimUserInput): string | undefined {
  const n = body.name;
  const joined = [n?.givenName, n?.familyName].filter(Boolean).join(' ').trim();
  return n?.formatted?.trim() || joined || body.displayName?.trim() || undefined;
}

function splitName(full: string): { given: string; family: string } {
  const parts = full.trim().split(/\s+/).filter(Boolean);
  return { given: parts[0] ?? '', family: parts.slice(1).join(' ') };
}
