import { BadRequestException, ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, count, eq, inArray, sql } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { accountMembers, teamMembers, teams, userProfiles, users } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { forbidden } from '../access/board-access.service';
import { EventsService } from '../events/events.service';

export const TEAM_COLORS = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo', 'grey'] as const;
export type TeamRole = 'owner' | 'member';

/** `/v1/files/<uuid>/content` (an uploaded image) or an https URL. */
const AVATAR_URL = /^(\/v1\/files\/[0-9a-f-]{36}\/content|https:\/\/[^\s]{1,2000})$/i;

export interface TeamSummary {
  id: string;
  name: string;
  description: string | null;
  color: string;
  avatarUrl: string | null;
  memberCount: number;
  /** The caller's role in the team, or null when not a member. */
  myRole: TeamRole | null;
  /** Admins and team owners. */
  canManage: boolean;
  createdAt: string;
}

export interface TeamMemberPayload {
  userId: string;
  fullName: string;
  email: string;
  avatarUrl: string | null;
  role: TeamRole;
  accountRole: string;
  status: string;
  isYou: boolean;
}

export interface TeamDetail extends TeamSummary {
  members: TeamMemberPayload[];
}

/**
 * Teams within an account. Account admins create, edit and delete teams;
 * team owners edit their team and manage its membership; anyone may leave a
 * team. Guests only see the teams they belong to.
 *
 * Teams are referenced by board membership (`board_team_members`), People
 * cells (`teamIds`) and `@[Team](team:<id>)` mentions; deleting a team drops
 * its board memberships (cascade) while People cells keep the stale id
 * (it simply no longer resolves, like a removed user).
 *
 * This is the team model SCIM Groups map onto (`teams` / `team_members`).
 */
@Injectable()
export class TeamsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
  ) {}

  async list(auth: AuthContext): Promise<TeamSummary[]> {
    const rows = await this.db
      .select({
        team: teams,
        // Explicitly qualified: drizzle drops the table name in single-table selects.
        memberCount: sql<number>`(select count(*)::int from ${teamMembers} tm where tm.team_id = "teams"."id")`,
        myRole: sql<TeamRole | null>`(select tm.role from ${teamMembers} tm where tm.team_id = "teams"."id" and tm.user_id = ${auth.userId})`,
      })
      .from(teams)
      .where(eq(teams.accountId, auth.accountId))
      .orderBy(asc(teams.name));
    return rows
      .filter((r) => auth.role !== 'guest' || r.myRole !== null)
      .map((r) => this.summary(auth, r.team, Number(r.memberCount), r.myRole ?? null));
  }

  async get(auth: AuthContext, teamId: string): Promise<TeamDetail> {
    const team = await this.teamInAccount(auth, teamId);
    const members = await this.membersOf(auth, teamId);
    const me = members.find((m) => m.userId === auth.userId);
    if (auth.role === 'guest' && !me) throw new NotFoundException('Team not found');
    return { ...this.summary(auth, team, members.length, me?.role ?? null), members };
  }

  async create(
    auth: AuthContext,
    dto: { name: string; description?: string; color?: string; avatarUrl?: string | null; memberIds?: string[] },
  ): Promise<TeamDetail> {
    this.assertAdmin(auth);
    const name = dto.name.trim();
    await this.assertNameFree(auth, name);
    const color = this.color(dto.color);
    const avatarUrl = this.avatar(dto.avatarUrl);
    const memberIds = [...new Set(dto.memberIds ?? [])];
    await this.assertActiveMembers(auth, memberIds);

    const team = await this.events.transaction(async (tx) => {
      const [row] = await tx
        .insert(teams)
        .values({
          accountId: auth.accountId,
          name,
          description: dto.description?.trim() || null,
          color,
          avatarUrl,
          createdByUserId: auth.userId,
        })
        .returning();
      if (memberIds.length) {
        await tx.insert(teamMembers).values(memberIds.map((userId) => ({ teamId: row.id, userId, role: 'member' as const })));
      }
      await this.events.record(tx, auth, { type: 'account.team_created', payload: { teamId: row.id, name: row.name } });
      for (const userId of memberIds) {
        await this.events.record(tx, auth, {
          type: 'account.team_members_changed',
          payload: { teamId: row.id, userId, role: 'member', change: 'added' },
        });
      }
      return row;
    });
    return this.get(auth, team.id);
  }

  async update(
    auth: AuthContext,
    teamId: string,
    dto: { name?: string; description?: string | null; color?: string; avatarUrl?: string | null },
  ): Promise<TeamDetail> {
    const team = await this.teamInAccount(auth, teamId);
    await this.assertCanManage(auth, teamId);
    const patch: Partial<typeof teams.$inferInsert> = { updatedAt: new Date() };
    const eventPatch: Record<string, unknown> = {};
    if (dto.name !== undefined) {
      const name = dto.name.trim();
      if (name.toLowerCase() !== team.name.toLowerCase()) await this.assertNameFree(auth, name);
      patch.name = eventPatch.name = name;
    }
    if (dto.description !== undefined) patch.description = eventPatch.description = dto.description?.trim() || null;
    if (dto.color !== undefined) patch.color = eventPatch.color = this.color(dto.color);
    if (dto.avatarUrl !== undefined) patch.avatarUrl = eventPatch.avatarUrl = this.avatar(dto.avatarUrl);
    await this.events.transaction(async (tx) => {
      await tx.update(teams).set(patch).where(eq(teams.id, teamId));
      await this.events.record(tx, auth, { type: 'account.team_updated', payload: { teamId, patch: eventPatch } });
    });
    return this.get(auth, teamId);
  }

  async remove(auth: AuthContext, teamId: string): Promise<{ ok: true }> {
    const team = await this.teamInAccount(auth, teamId);
    this.assertAdmin(auth);
    await this.events.transaction(async (tx) => {
      await tx.delete(teams).where(eq(teams.id, teamId));
      await this.events.record(tx, auth, { type: 'account.team_deleted', payload: { teamId, name: team.name } });
    });
    return { ok: true };
  }

  /** Adds people (or changes their team role). Team owners and admins. */
  async addMembers(auth: AuthContext, teamId: string, userIds: string[], role: TeamRole = 'member'): Promise<TeamDetail> {
    await this.teamInAccount(auth, teamId);
    await this.assertCanManage(auth, teamId);
    const ids = [...new Set(userIds)];
    if (ids.length === 0) throw new BadRequestException('userIds must not be empty');
    await this.assertActiveMembers(auth, ids);
    if (role === 'owner') await this.assertCanOwn(auth, ids);
    const existing = await this.db
      .select({ userId: teamMembers.userId })
      .from(teamMembers)
      .where(and(eq(teamMembers.teamId, teamId), inArray(teamMembers.userId, ids)));
    const had = new Set(existing.map((e) => e.userId));

    await this.events.transaction(async (tx) => {
      for (const userId of ids) {
        await tx
          .insert(teamMembers)
          .values({ teamId, userId, role })
          .onConflictDoUpdate({ target: [teamMembers.teamId, teamMembers.userId], set: { role } });
        await this.events.record(tx, auth, {
          type: 'account.team_members_changed',
          payload: { teamId, userId, role, change: had.has(userId) ? 'role_changed' : 'added' },
        });
      }
    });
    return this.get(auth, teamId);
  }

  async changeMemberRole(auth: AuthContext, teamId: string, userId: string, role: TeamRole): Promise<TeamDetail> {
    await this.teamInAccount(auth, teamId);
    await this.assertCanManage(auth, teamId);
    const [existing] = await this.db
      .select({ role: teamMembers.role })
      .from(teamMembers)
      .where(and(eq(teamMembers.teamId, teamId), eq(teamMembers.userId, userId)))
      .limit(1);
    if (!existing) throw new NotFoundException('That person is not in this team');
    if (role === 'owner') await this.assertCanOwn(auth, [userId]);
    await this.events.transaction(async (tx) => {
      await tx.update(teamMembers).set({ role }).where(and(eq(teamMembers.teamId, teamId), eq(teamMembers.userId, userId)));
      await this.events.record(tx, auth, {
        type: 'account.team_members_changed',
        payload: { teamId, userId, role, change: 'role_changed' },
      });
    });
    return this.get(auth, teamId);
  }

  /** Owners/admins remove anyone; anyone may leave a team themselves. */
  async removeMember(auth: AuthContext, teamId: string, userId: string): Promise<TeamDetail | { ok: true }> {
    await this.teamInAccount(auth, teamId);
    if (userId !== auth.userId) await this.assertCanManage(auth, teamId);
    await this.events.transaction(async (tx) => {
      const deleted = await tx
        .delete(teamMembers)
        .where(and(eq(teamMembers.teamId, teamId), eq(teamMembers.userId, userId)))
        .returning({ id: teamMembers.id });
      if (deleted.length === 0) throw new NotFoundException('That person is not in this team');
      await this.events.record(tx, auth, {
        type: 'account.team_members_changed',
        payload: { teamId, userId, role: null, change: 'removed' },
      });
    });
    if (userId === auth.userId && auth.role === 'guest') return { ok: true };
    return this.get(auth, teamId);
  }

  // ------------------------------------------------------------------ helpers

  private summary(auth: AuthContext, team: typeof teams.$inferSelect, memberCount: number, myRole: TeamRole | null): TeamSummary {
    return {
      id: team.id,
      name: team.name,
      description: team.description,
      color: team.color,
      avatarUrl: team.avatarUrl,
      memberCount,
      myRole,
      canManage: auth.role === 'admin' || (myRole === 'owner' && auth.role === 'member'),
      createdAt: team.createdAt.toISOString(),
    };
  }

  private async membersOf(auth: AuthContext, teamId: string): Promise<TeamMemberPayload[]> {
    const rows = await this.db
      .select({
        userId: teamMembers.userId,
        role: teamMembers.role,
        email: users.email,
        fullName: userProfiles.fullName,
        avatarUrl: userProfiles.avatarUrl,
        accountRole: accountMembers.role,
        status: accountMembers.status,
      })
      .from(teamMembers)
      .innerJoin(users, eq(users.id, teamMembers.userId))
      // Only people still in this account count as team members.
      .innerJoin(
        accountMembers,
        and(eq(accountMembers.userId, teamMembers.userId), eq(accountMembers.accountId, auth.accountId)),
      )
      .leftJoin(userProfiles, eq(userProfiles.userId, teamMembers.userId))
      .where(eq(teamMembers.teamId, teamId))
      .orderBy(asc(teamMembers.createdAt));
    return rows.map((r) => ({
      userId: r.userId,
      fullName: r.fullName ?? r.email,
      email: r.email,
      avatarUrl: r.avatarUrl,
      role: r.role,
      accountRole: r.accountRole,
      status: r.status,
      isYou: r.userId === auth.userId,
    }));
  }

  private async teamInAccount(auth: AuthContext, teamId: string): Promise<typeof teams.$inferSelect> {
    const [team] = await this.db
      .select()
      .from(teams)
      .where(and(eq(teams.id, teamId), eq(teams.accountId, auth.accountId)))
      .limit(1);
    if (!team) throw new NotFoundException('Team not found');
    return team;
  }

  private assertAdmin(auth: AuthContext): void {
    if (auth.role !== 'admin') throw forbidden('admin_required', 'Only account admins can create or delete teams');
  }

  private async assertCanManage(auth: AuthContext, teamId: string): Promise<void> {
    if (auth.role === 'admin') return;
    if (auth.role === 'member') {
      const [row] = await this.db
        .select({ role: teamMembers.role })
        .from(teamMembers)
        .where(and(eq(teamMembers.teamId, teamId), eq(teamMembers.userId, auth.userId)))
        .limit(1);
      if (row?.role === 'owner') return;
    }
    throw forbidden('team_manager_required', 'Only team owners and admins can manage this team');
  }

  /** Viewers and guests cannot own teams (ownership manages other people). */
  private async assertCanOwn(auth: AuthContext, userIds: string[]): Promise<void> {
    const rows = await this.db
      .select({ role: accountMembers.role })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, auth.accountId), inArray(accountMembers.userId, userIds)));
    if (rows.some((r) => r.role === 'viewer' || r.role === 'guest')) {
      throw new BadRequestException('Viewers and guests cannot be team owners');
    }
  }

  private async assertActiveMembers(auth: AuthContext, userIds: string[]): Promise<void> {
    if (userIds.length === 0) return;
    const [row] = await this.db
      .select({ n: count() })
      .from(accountMembers)
      .where(
        and(eq(accountMembers.accountId, auth.accountId), eq(accountMembers.status, 'active'), inArray(accountMembers.userId, userIds)),
      );
    if (Number(row?.n ?? 0) !== userIds.length) {
      throw new NotFoundException('Some of those people are not active members of this account');
    }
  }

  private async assertNameFree(auth: AuthContext, name: string): Promise<void> {
    if (!name) throw new BadRequestException('A team needs a name');
    const [clash] = await this.db
      .select({ id: teams.id })
      .from(teams)
      .where(and(eq(teams.accountId, auth.accountId), sql`lower(${teams.name}) = ${name.toLowerCase()}`))
      .limit(1);
    if (clash) throw new ConflictException('A team with that name already exists');
  }

  private color(value: string | undefined): string {
    if (value === undefined) return 'blue';
    if (!(TEAM_COLORS as readonly string[]).includes(value)) {
      throw new BadRequestException(`color must be one of: ${TEAM_COLORS.join(', ')}`);
    }
    return value;
  }

  private avatar(value: string | null | undefined): string | null {
    if (value === undefined || value === null || value === '') return null;
    if (!AVATAR_URL.test(value)) throw new BadRequestException('avatarUrl must be an uploaded file URL (/v1/files/<id>/content) or an https URL');
    return value;
  }
}
