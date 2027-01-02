import {
  BadRequestException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { and, asc, count, eq, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import {
  accountMembers,
  boardMembers,
  boards,
  boardTeamMembers,
  teamMembers,
  teams,
  userProfiles,
  users,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { NotifierService } from '../notifications/notifier.service';
import { EventsService } from '../events/events.service';

export type BoardMemberRole = 'owner' | 'member' | 'viewer';

export interface BoardMemberList {
  members: BoardMemberPayload[];
  /** Teams on the board; each member of a team gets (at least) the team's role. */
  teams: BoardTeamPayload[];
  canManage: boolean;
}

export interface BoardTeamPayload {
  teamId: string;
  name: string;
  color: string;
  avatarUrl: string | null;
  role: string;
  memberCount: number;
  /** Whether the caller belongs to the team. */
  isMine: boolean;
}

export interface BoardMemberPayload {
  userId: string;
  fullName: string;
  email: string;
  avatarUrl: string | null;
  /** Role on this board (owner / member / viewer). */
  role: string;
  /** Role in the account, so clients can apply the ownership rules. */
  accountRole: string;
  isYou: boolean;
}

/**
 * Board membership management, monday-style: the creator is the first owner,
 * owners (and account admins) invite teammates with a role each, ownership is
 * limited to account admins/members, and guests may only be added to
 * shareable boards. A board always keeps at least one owner.
 */
@Injectable()
export class BoardMembersService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
    private readonly notifier: NotifierService,
    private readonly events: EventsService,
  ) {}

  async list(auth: AuthContext, boardId: string): Promise<BoardMemberList> {
    await this.boardAccess.assertVisible(auth, boardId);
    const [members, teamList, canManage] = await Promise.all([
      this.membersOf(auth, boardId),
      this.teamsOf(auth, boardId),
      this.boardAccess.isManager(auth, boardId),
    ]);
    return { members, teams: teamList, canManage };
  }

  /**
   * Adds a team to a board with a role (or changes the role of a team
   * already on it). Every member of the team then has at least that role.
   * Team members newly gaining access are notified once.
   */
  async addTeam(
    auth: AuthContext,
    boardId: string,
    teamId: string,
    role: BoardMemberRole,
    options?: { mustExist?: boolean },
  ): Promise<BoardMemberList> {
    const board = await this.boardForManage(auth, boardId);
    const [team] = await this.db
      .select({ id: teams.id, name: teams.name })
      .from(teams)
      .where(and(eq(teams.id, teamId), eq(teams.accountId, auth.accountId)))
      .limit(1);
    if (!team) throw new NotFoundException('Team not found');
    const [existing] = await this.db
      .select({ role: boardTeamMembers.role })
      .from(boardTeamMembers)
      .where(and(eq(boardTeamMembers.boardId, boardId), eq(boardTeamMembers.teamId, teamId)))
      .limit(1);
    if (options?.mustExist && !existing) throw new NotFoundException('That team is not on this board');

    // Guests can never reach non-shareable boards, and read-only account
    // roles are clamped to viewer by the access rules — so a team holding
    // them is fine; ownership via a team is only effective for members/admins.
    const memberRows = await this.db
      .select({ userId: teamMembers.userId })
      .from(teamMembers)
      .innerJoin(
        accountMembers,
        and(eq(accountMembers.userId, teamMembers.userId), eq(accountMembers.accountId, auth.accountId)),
      )
      .where(and(eq(teamMembers.teamId, teamId), eq(accountMembers.status, 'active')));

    await this.events.transaction(async (tx) => {
      await tx
        .insert(boardTeamMembers)
        .values({ boardId, teamId, role })
        .onConflictDoUpdate({ target: [boardTeamMembers.boardId, boardTeamMembers.teamId], set: { role } });
      if (!existing) {
        const recipients = memberRows.map((m) => m.userId).filter((id) => id !== auth.userId);
        if (recipients.length) {
          await this.notifier.dispatch(
            recipients.map((userId) => ({
              accountId: auth.accountId,
              userId,
              type: 'board_invite' as const,
              actorUserId: auth.userId,
              payload: { boardId, boardName: board.name, teamId, teamName: team.name },
            })),
            { tx },
          );
        }
      }
      await this.events.record(tx, auth, {
        type: 'board.updated',
        boardId,
        payload: { patch: { membersChanged: true, team: { teamId, role, change: existing ? 'role_changed' : 'added' } } },
      });
    });
    return this.list(auth, boardId);
  }

  async removeTeam(auth: AuthContext, boardId: string, teamId: string): Promise<BoardMemberList> {
    await this.boardForManage(auth, boardId);
    await this.events.transaction(async (tx) => {
      const deleted = await tx
        .delete(boardTeamMembers)
        .where(and(eq(boardTeamMembers.boardId, boardId), eq(boardTeamMembers.teamId, teamId)))
        .returning({ role: boardTeamMembers.role });
      if (deleted.length === 0) throw new NotFoundException('That team is not on this board');
      await this.events.record(tx, auth, {
        type: 'board.updated',
        boardId,
        payload: { patch: { membersChanged: true, team: { teamId, role: deleted[0].role, change: 'removed' } } },
      });
    });
    // Removing your own team can end your visibility of a restricted board.
    try {
      return await this.list(auth, boardId);
    } catch (err) {
      if (err instanceof NotFoundException) return { members: [], teams: [], canManage: false };
      throw err;
    }
  }

  async add(
    auth: AuthContext,
    boardId: string,
    userId: string,
    role: BoardMemberRole,
  ): Promise<BoardMemberList> {
    const board = await this.boardForManage(auth, boardId);

    const [target] = await this.db
      .select({ accountRole: accountMembers.role, status: accountMembers.status })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, auth.accountId), eq(accountMembers.userId, userId)))
      .limit(1);
    if (!target || target.status !== 'active') {
      throw new NotFoundException('That person is not an active member of this account');
    }
    this.assertRoleAllowed(role, target.accountRole, board.type);

    await this.events.transaction(async (tx) => {
      const inserted = await tx
        .insert(boardMembers)
        .values({ boardId, userId, role })
        .onConflictDoUpdate({ target: [boardMembers.boardId, boardMembers.userId], set: { role } })
        .returning({ createdAt: boardMembers.createdAt });

      // Only a genuinely new addition notifies — role tweaks don't re-ping.
      const isNew = inserted[0] && Date.now() - inserted[0].createdAt.getTime() < 5_000;
      if (isNew && userId !== auth.userId) {
        await this.notifier.dispatch(
          [
            {
              accountId: auth.accountId,
              userId,
              type: 'board_invite',
              actorUserId: auth.userId,
              payload: { boardId, boardName: board.name },
            },
          ],
          { tx },
        );
      }
      await this.recordMembersChanged(tx, auth, boardId, { userId, role, change: isNew ? 'added' : 'role_changed' });
    });
    return this.list(auth, boardId);
  }

  async changeRole(
    auth: AuthContext,
    boardId: string,
    userId: string,
    role: BoardMemberRole,
  ): Promise<BoardMemberList> {
    const board = await this.boardForManage(auth, boardId);

    const [existing] = await this.db
      .select({ role: boardMembers.role, accountRole: accountMembers.role })
      .from(boardMembers)
      .innerJoin(
        accountMembers,
        and(eq(accountMembers.userId, boardMembers.userId), eq(accountMembers.accountId, auth.accountId)),
      )
      .where(and(eq(boardMembers.boardId, boardId), eq(boardMembers.userId, userId)))
      .limit(1);
    if (!existing) throw new NotFoundException('That person is not on this board');

    this.assertRoleAllowed(role, existing.accountRole, board.type);
    if (existing.role === 'owner' && role !== 'owner') {
      await this.assertNotLastOwner(boardId);
    }

    await this.events.transaction(async (tx) => {
      await tx
        .update(boardMembers)
        .set({ role })
        .where(and(eq(boardMembers.boardId, boardId), eq(boardMembers.userId, userId)));
      await this.recordMembersChanged(tx, auth, boardId, { userId, role, change: 'role_changed' });
    });
    return this.list(auth, boardId);
  }

  /** Owners/admins remove anyone; anyone may remove themselves (leave the board). */
  async remove(auth: AuthContext, boardId: string, userId: string): Promise<BoardMemberList> {
    if (userId === auth.userId) {
      await this.boardAccess.assertVisible(auth, boardId);
    } else {
      await this.boardForManage(auth, boardId);
    }

    const [existing] = await this.db
      .select({ role: boardMembers.role })
      .from(boardMembers)
      .where(and(eq(boardMembers.boardId, boardId), eq(boardMembers.userId, userId)))
      .limit(1);
    if (!existing) throw new NotFoundException('That person is not on this board');
    if (existing.role === 'owner') {
      await this.assertNotLastOwner(boardId);
    }

    await this.events.transaction(async (tx) => {
      await tx
        .delete(boardMembers)
        .where(and(eq(boardMembers.boardId, boardId), eq(boardMembers.userId, userId)));
      await this.recordMembersChanged(tx, auth, boardId, { userId, role: existing.role, change: 'removed' });
    });
    // Leaving a restricted board can end your own visibility of it.
    if (userId === auth.userId) {
      try {
        return await this.list(auth, boardId);
      } catch (err) {
        if (err instanceof NotFoundException) return { members: [], teams: [], canManage: false };
        throw err;
      }
    }
    return this.list(auth, boardId);
  }

  // ------------------------------------------------------------------ helpers

  private async teamsOf(auth: AuthContext, boardId: string): Promise<BoardTeamPayload[]> {
    const rows = await this.db
      .select({
        teamId: boardTeamMembers.teamId,
        role: boardTeamMembers.role,
        name: teams.name,
        color: teams.color,
        avatarUrl: teams.avatarUrl,
        memberCount: sql<number>`(select count(*)::int from ${teamMembers} tm where tm.team_id = ${teams.id})`,
        isMine: sql<boolean>`exists(select 1 from ${teamMembers} tm where tm.team_id = ${teams.id} and tm.user_id = ${auth.userId})`,
      })
      .from(boardTeamMembers)
      .innerJoin(teams, eq(teams.id, boardTeamMembers.teamId))
      .where(and(eq(boardTeamMembers.boardId, boardId), eq(teams.accountId, auth.accountId)))
      .orderBy(asc(teams.name));
    return rows.map((r) => ({ ...r, memberCount: Number(r.memberCount), isMine: Boolean(r.isMine) }));
  }

  private async membersOf(auth: AuthContext, boardId: string): Promise<BoardMemberPayload[]> {
    const rows = await this.db
      .select({
        userId: boardMembers.userId,
        role: boardMembers.role,
        accountRole: accountMembers.role,
        fullName: userProfiles.fullName,
        avatarUrl: userProfiles.avatarUrl,
        email: users.email,
      })
      .from(boardMembers)
      .innerJoin(users, eq(boardMembers.userId, users.id))
      .innerJoin(
        accountMembers,
        and(eq(accountMembers.userId, boardMembers.userId), eq(accountMembers.accountId, auth.accountId)),
      )
      .leftJoin(userProfiles, eq(boardMembers.userId, userProfiles.userId))
      .where(eq(boardMembers.boardId, boardId))
      .orderBy(asc(boardMembers.createdAt));

    return rows.map((r) => ({
      userId: r.userId,
      fullName: r.fullName ?? r.email,
      email: r.email,
      avatarUrl: r.avatarUrl,
      role: r.role,
      accountRole: r.accountRole,
      isYou: r.userId === auth.userId,
    }));
  }

  private async boardForManage(auth: AuthContext, boardId: string) {
    const [board] = await this.db
      .select({ id: boards.id, name: boards.name, type: boards.type })
      .from(boards)
      .where(and(eq(boards.id, boardId), eq(boards.accountId, auth.accountId), this.boardAccess.visibleTo(auth)))
      .limit(1);
    if (!board) throw new NotFoundException('Board not found');
    await this.boardAccess.assertCanManage(auth, boardId);
    return board;
  }

  /** The role matrix from the research: guests only on shareable boards; viewers/guests never own. */
  private assertRoleAllowed(role: BoardMemberRole, accountRole: string, boardType: string): void {
    if (accountRole === 'guest' && boardType !== 'shareable') {
      throw new BadRequestException('Guests can only be added to shareable boards');
    }
    if (role === 'owner' && (accountRole === 'viewer' || accountRole === 'guest')) {
      throw new ForbiddenException('Viewers and guests cannot be board owners');
    }
  }

  private async assertNotLastOwner(boardId: string): Promise<void> {
    const [owners] = await this.db
      .select({ n: count() })
      .from(boardMembers)
      .where(and(eq(boardMembers.boardId, boardId), eq(boardMembers.role, 'owner')));
    if (Number(owners?.n ?? 0) <= 1) {
      throw new BadRequestException('A board must keep at least one owner');
    }
  }

  private async recordMembersChanged(
    tx: Executor,
    auth: AuthContext,
    boardId: string,
    member: { userId: string; role: string; change: 'added' | 'role_changed' | 'removed' },
  ): Promise<void> {
    // Other viewers refetch on board.updated; someone who just lost access
    // gets a 404 from that refetch and falls back gracefully.
    await this.events.record(tx, auth, {
      type: 'board.updated',
      boardId,
      payload: { patch: { membersChanged: true, member } },
    });
  }
}
