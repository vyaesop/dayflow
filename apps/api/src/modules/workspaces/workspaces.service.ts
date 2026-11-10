import { BadRequestException, ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, count, desc, eq, inArray, ne } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive } from '../../db/live';
import {
  accountMembers,
  boardFavorites,
  boards,
  folders,
  userProfiles,
  users,
  workspaceMembers,
  workspaces,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import { positionAtEnd } from '../boards/positioning';
import { EventsService } from '../events/events.service';

export type WorkspaceKind = 'open' | 'closed';
export type WorkspaceRole = 'owner' | 'member';

export const FOLDER_COLORS = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo', 'grey'] as const;

export interface FolderPayload {
  id: string;
  name: string;
  color: string;
  parentFolderId: string | null;
  position: number;
}

export interface WorkspaceBoardPayload {
  id: string;
  name: string;
  type: string;
  folderId: string | null;
  updatedAt: string;
  isFavorite: boolean;
}

export interface WorkspacePayload {
  id: string;
  name: string;
  description: string | null;
  kind: WorkspaceKind;
  /** Your role: owner (incl. admins and the creator), member, or null. */
  myRole: WorkspaceRole | null;
  /** False when you only see this (closed) workspace through boards you were added to. */
  isMember: boolean;
  canManage: boolean;
  canAddBoards: boolean;
  folders: FolderPayload[];
  boards: WorkspaceBoardPayload[];
}

export interface WorkspaceMemberPayload {
  userId: string;
  fullName: string;
  email: string;
  avatarUrl: string | null;
  role: WorkspaceRole;
  isYou: boolean;
}

/**
 * Workspaces, their members and folders, and moving boards between them.
 *
 * - Open workspaces are visible to every non-guest account member.
 * - Closed workspaces (and their `main` boards) only to workspace members,
 *   the creator and account admins; private/shareable boards inside keep
 *   their own board-member rule (see BoardAccessService.visibleTo). Someone
 *   who only reaches a closed workspace through such a board sees it with
 *   `isMember: false` and just those boards.
 * - Settings and membership: workspace owners (members with role owner, the
 *   creator) and account admins. Folders and boards: anyone who may add
 *   boards (any editor in an open workspace, members in a closed one).
 */
@Injectable()
export class WorkspacesService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly access: BoardAccessService,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
  ) {}

  async list(auth: AuthContext): Promise<WorkspacePayload[]> {
    const [wsRows, memberships, boardRows, favRows, folderRows] = await Promise.all([
      this.db.select().from(workspaces).where(eq(workspaces.accountId, auth.accountId)).orderBy(asc(workspaces.createdAt)),
      this.db
        .select({ workspaceId: workspaceMembers.workspaceId, role: workspaceMembers.role })
        .from(workspaceMembers)
        .innerJoin(workspaces, eq(workspaces.id, workspaceMembers.workspaceId))
        .where(and(eq(workspaceMembers.userId, auth.userId), eq(workspaces.accountId, auth.accountId))),
      this.db
        .select({
          id: boards.id,
          name: boards.name,
          workspaceId: boards.workspaceId,
          folderId: boards.folderId,
          type: boards.type,
          updatedAt: boards.updatedAt,
        })
        .from(boards)
        .where(and(eq(boards.accountId, auth.accountId), boardIsLive(), this.access.visibleTo(auth)))
        .orderBy(desc(boards.updatedAt)),
      this.db.select({ boardId: boardFavorites.boardId }).from(boardFavorites).where(eq(boardFavorites.userId, auth.userId)),
      this.db.select().from(folders).where(eq(folders.accountId, auth.accountId)).orderBy(asc(folders.position)),
    ]);
    const favs = new Set(favRows.map((f) => f.boardId));
    const roleByWs = new Map(memberships.map((m) => [m.workspaceId, m.role]));

    const out: WorkspacePayload[] = [];
    for (const ws of wsRows) {
      const standing = this.standing(auth, ws, roleByWs.get(ws.id) ?? null);
      const wsBoards = boardRows.filter((b) => b.workspaceId === ws.id);
      if (!standing.canSee && wsBoards.length === 0) continue;
      out.push({
        id: ws.id,
        name: ws.name,
        description: ws.description,
        kind: ws.kind,
        myRole: standing.role,
        isMember: standing.canSee,
        canManage: standing.isOwner,
        canAddBoards: standing.canAddBoards,
        // Folder structure of a closed workspace stays with its members.
        folders: standing.canSee ? folderRows.filter((f) => f.workspaceId === ws.id).map(presentFolder) : [],
        boards: wsBoards.map((b) => ({
          id: b.id,
          name: b.name,
          type: b.type,
          folderId: standing.canSee ? b.folderId : null,
          updatedAt: b.updatedAt.toISOString(),
          isFavorite: favs.has(b.id),
        })),
      });
    }
    return out;
  }

  async get(auth: AuthContext, workspaceId: string): Promise<WorkspacePayload & { members: WorkspaceMemberPayload[] }> {
    const all = await this.list(auth);
    const ws = all.find((w) => w.id === workspaceId);
    if (!ws) throw new NotFoundException('Workspace not found');
    return { ...ws, members: ws.isMember ? await this.membersOf(auth, workspaceId) : [] };
  }

  async create(auth: AuthContext, dto: { name: string; description?: string; kind?: WorkspaceKind }): Promise<WorkspacePayload> {
    this.ctx.assertEditorRole(auth);
    const ws = await this.events.transaction(async (tx) => {
      const [row] = await tx
        .insert(workspaces)
        .values({
          accountId: auth.accountId,
          name: dto.name.trim(),
          description: dto.description?.trim() || null,
          kind: dto.kind ?? 'open',
          createdByUserId: auth.userId,
        })
        .returning();
      await tx.insert(workspaceMembers).values({ workspaceId: row.id, userId: auth.userId, role: 'owner' });
      await this.events.record(tx, auth, { type: 'account.workspace_changed', payload: { workspaceId: row.id, change: 'created' } });
      return row;
    });
    return {
      id: ws.id,
      name: ws.name,
      description: ws.description,
      kind: ws.kind,
      myRole: 'owner',
      isMember: true,
      canManage: true,
      canAddBoards: true,
      folders: [],
      boards: [],
    };
  }

  async update(
    auth: AuthContext,
    workspaceId: string,
    dto: { name?: string; description?: string | null; kind?: WorkspaceKind },
  ): Promise<WorkspacePayload> {
    await this.access.assertWorkspaceOwner(auth, workspaceId);
    const patch: Partial<typeof workspaces.$inferInsert> = { updatedAt: new Date() };
    if (dto.name !== undefined) patch.name = dto.name.trim();
    if (dto.description !== undefined) patch.description = dto.description?.trim() || null;
    if (dto.kind !== undefined) patch.kind = dto.kind;
    await this.events.transaction(async (tx) => {
      await tx.update(workspaces).set(patch).where(eq(workspaces.id, workspaceId));
      await this.events.record(tx, auth, { type: 'account.workspace_changed', payload: { workspaceId, change: 'updated' } });
    });
    return this.get(auth, workspaceId);
  }

  /**
   * Deletes a workspace. Boards in it (live, archived or trashed) must first
   * go somewhere: pass `moveBoardsTo`, or the request answers 409
   * `workspace_not_empty`. The account's last workspace cannot be deleted.
   */
  async remove(auth: AuthContext, workspaceId: string, moveBoardsTo?: string): Promise<{ ok: true; movedBoards: number }> {
    await this.access.assertWorkspaceOwner(auth, workspaceId);
    const [others] = await this.db
      .select({ n: count() })
      .from(workspaces)
      .where(and(eq(workspaces.accountId, auth.accountId), ne(workspaces.id, workspaceId)));
    if (Number(others?.n ?? 0) === 0) throw new BadRequestException('An account must keep at least one workspace');

    const boardRows = await this.db.select({ id: boards.id }).from(boards).where(eq(boards.workspaceId, workspaceId));
    if (boardRows.length && !moveBoardsTo) {
      throw new ConflictException({
        statusCode: 409,
        error: 'Conflict',
        code: 'workspace_not_empty',
        message: 'Move this workspace\'s boards elsewhere first (pass moveBoardsTo)',
        boardCount: boardRows.length,
      });
    }
    if (moveBoardsTo) {
      if (moveBoardsTo === workspaceId) throw new BadRequestException('moveBoardsTo must be another workspace');
      await this.access.assertCanAddBoards(auth, moveBoardsTo);
    }
    await this.events.transaction(async (tx) => {
      if (boardRows.length) {
        await tx
          .update(boards)
          .set({ workspaceId: moveBoardsTo!, folderId: null, updatedAt: new Date() })
          .where(eq(boards.workspaceId, workspaceId));
        for (const board of boardRows) {
          await this.events.record(tx, auth, {
            type: 'board.updated',
            boardId: board.id,
            payload: { patch: { workspaceId: moveBoardsTo, folderId: null } },
          });
        }
      }
      await tx.delete(workspaces).where(eq(workspaces.id, workspaceId));
      await this.events.record(tx, auth, { type: 'account.workspace_changed', payload: { workspaceId, change: 'deleted' } });
    });
    return { ok: true, movedBoards: boardRows.length };
  }

  // ------------------------------------------------------------------ members

  async listMembers(auth: AuthContext, workspaceId: string): Promise<{ members: WorkspaceMemberPayload[]; canManage: boolean }> {
    const standing = await this.access.workspaceAccess(auth, workspaceId);
    if (!standing.canSee) throw new NotFoundException('Workspace not found');
    return { members: await this.membersOf(auth, workspaceId), canManage: standing.isOwner };
  }

  async addMembers(auth: AuthContext, workspaceId: string, userIds: string[], role: WorkspaceRole) {
    await this.access.assertWorkspaceOwner(auth, workspaceId);
    const ids = [...new Set(userIds)];
    const targets = await this.db
      .select({ userId: accountMembers.userId, role: accountMembers.role, status: accountMembers.status })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, auth.accountId), inArray(accountMembers.userId, ids)));
    if (targets.length !== ids.length || targets.some((t) => t.status !== 'active')) {
      throw new NotFoundException('Some of those people are not active members of this account');
    }
    if (targets.some((t) => t.role === 'guest')) {
      throw new BadRequestException('Guests cannot join workspaces; add them to shareable boards instead');
    }
    if (role === 'owner' && targets.some((t) => t.role === 'viewer')) {
      throw new BadRequestException('Viewers cannot be workspace owners');
    }
    await this.events.transaction(async (tx) => {
      for (const userId of ids) {
        await tx
          .insert(workspaceMembers)
          .values({ workspaceId, userId, role })
          .onConflictDoUpdate({ target: [workspaceMembers.workspaceId, workspaceMembers.userId], set: { role } });
      }
      await this.events.record(tx, auth, { type: 'account.workspace_changed', payload: { workspaceId, change: 'members_changed' } });
    });
    return this.listMembers(auth, workspaceId);
  }

  async removeMember(auth: AuthContext, workspaceId: string, userId: string) {
    if (userId === auth.userId) {
      await this.access.workspaceAccess(auth, workspaceId);
    } else {
      await this.access.assertWorkspaceOwner(auth, workspaceId);
    }
    await this.events.transaction(async (tx) => {
      const deleted = await tx
        .delete(workspaceMembers)
        .where(and(eq(workspaceMembers.workspaceId, workspaceId), eq(workspaceMembers.userId, userId)))
        .returning({ id: workspaceMembers.id });
      if (deleted.length === 0) throw new NotFoundException('That person is not a member of this workspace');
      await this.events.record(tx, auth, { type: 'account.workspace_changed', payload: { workspaceId, change: 'members_changed' } });
    });
    const standing = await this.access.workspaceAccess(auth, workspaceId);
    if (!standing.canSee) return { members: [], canManage: false };
    return this.listMembers(auth, workspaceId);
  }

  // ------------------------------------------------------------------ folders

  async createFolder(
    auth: AuthContext,
    workspaceId: string,
    dto: { name: string; color?: string; parentFolderId?: string | null },
  ): Promise<FolderPayload> {
    await this.access.assertCanAddBoards(auth, workspaceId);
    const color = folderColor(dto.color);
    if (dto.parentFolderId) await this.assertCanParent(auth, workspaceId, dto.parentFolderId, null);
    const siblings = await this.db
      .select({ position: folders.position })
      .from(folders)
      .where(eq(folders.workspaceId, workspaceId));
    const row = await this.events.transaction(async (tx) => {
      const [created] = await tx
        .insert(folders)
        .values({
          accountId: auth.accountId,
          workspaceId,
          parentFolderId: dto.parentFolderId ?? null,
          name: dto.name.trim(),
          color,
          position: positionAtEnd(siblings.map((s) => s.position)),
          createdByUserId: auth.userId,
        })
        .returning();
      await this.events.record(tx, auth, { type: 'account.workspace_changed', payload: { workspaceId, change: 'folders_changed' } });
      return created;
    });
    return presentFolder(row);
  }

  async updateFolder(
    auth: AuthContext,
    folderId: string,
    dto: { name?: string; color?: string; parentFolderId?: string | null; position?: number },
  ): Promise<FolderPayload> {
    const folder = await this.folderInAccount(auth, folderId);
    await this.access.assertCanAddBoards(auth, folder.workspaceId);
    const patch: Partial<typeof folders.$inferInsert> = {};
    if (dto.name !== undefined) patch.name = dto.name.trim();
    if (dto.color !== undefined) patch.color = folderColor(dto.color);
    if (dto.position !== undefined) patch.position = dto.position;
    if (dto.parentFolderId !== undefined) {
      if (dto.parentFolderId) await this.assertCanParent(auth, folder.workspaceId, dto.parentFolderId, folder.id);
      patch.parentFolderId = dto.parentFolderId;
    }
    if (Object.keys(patch).length === 0) return presentFolder(folder);
    const row = await this.events.transaction(async (tx) => {
      const [updated] = await tx.update(folders).set(patch).where(eq(folders.id, folderId)).returning();
      await this.events.record(tx, auth, {
        type: 'account.workspace_changed',
        payload: { workspaceId: folder.workspaceId, change: 'folders_changed' },
      });
      return updated;
    });
    return presentFolder(row);
  }

  /** Deletes a folder; its boards and sub-folders move up one level (nothing is lost). */
  async deleteFolder(auth: AuthContext, folderId: string): Promise<{ ok: true }> {
    const folder = await this.folderInAccount(auth, folderId);
    await this.access.assertCanAddBoards(auth, folder.workspaceId);
    await this.events.transaction(async (tx) => {
      await tx.update(boards).set({ folderId: folder.parentFolderId }).where(eq(boards.folderId, folderId));
      await tx.update(folders).set({ parentFolderId: null }).where(eq(folders.parentFolderId, folderId));
      await tx.delete(folders).where(eq(folders.id, folderId));
      await this.events.record(tx, auth, {
        type: 'account.workspace_changed',
        payload: { workspaceId: folder.workspaceId, change: 'folders_changed' },
      });
    });
    return { ok: true };
  }

  // -------------------------------------------------------------- move board

  /**
   * Moves a board to another workspace and/or folder (board owners and
   * admins; the target workspace must accept new boards from the caller).
   * `folderId: null` puts it at the workspace root.
   */
  async moveBoard(auth: AuthContext, boardId: string, dto: { workspaceId?: string; folderId?: string | null }) {
    const board = await this.ctx.visibleBoard(auth, boardId, { includeInactive: true });
    this.ctx.assertEditorRole(auth);
    await this.access.assertCanManage(auth, boardId);
    const targetWorkspaceId = dto.workspaceId ?? board.workspaceId;
    if (targetWorkspaceId !== board.workspaceId) await this.access.assertCanAddBoards(auth, targetWorkspaceId);
    // Unspecified folder: stays put within the workspace, root of a new one.
    let folderId: string | null | undefined;
    if (dto.folderId === undefined) {
      folderId = targetWorkspaceId === board.workspaceId ? undefined : null;
    } else {
      folderId = dto.folderId === null ? null : await this.access.folderInWorkspace(auth, dto.folderId, targetWorkspaceId);
    }
    const patch: Partial<typeof boards.$inferInsert> = { workspaceId: targetWorkspaceId, updatedAt: new Date() };
    if (folderId !== undefined) patch.folderId = folderId;
    await this.events.transaction(async (tx) => {
      await tx.update(boards).set(patch).where(eq(boards.id, boardId));
      await this.events.record(tx, auth, {
        type: 'board.updated',
        boardId,
        payload: { patch: { workspaceId: targetWorkspaceId, ...(folderId !== undefined ? { folderId } : {}) } },
      });
      await this.events.record(tx, auth, {
        type: 'account.workspace_changed',
        payload: { workspaceId: targetWorkspaceId, change: 'board_moved', boardId },
      });
    });
    const [row] = await this.db
      .select({ id: boards.id, workspaceId: boards.workspaceId, folderId: boards.folderId })
      .from(boards)
      .where(eq(boards.id, boardId))
      .limit(1);
    return row;
  }

  // ------------------------------------------------------------------ helpers

  private standing(
    auth: AuthContext,
    ws: typeof workspaces.$inferSelect,
    role: WorkspaceRole | null,
  ): { role: WorkspaceRole | null; isOwner: boolean; canSee: boolean; canAddBoards: boolean } {
    const isOwner = auth.role === 'admin' || (auth.role === 'member' && (role === 'owner' || ws.createdByUserId === auth.userId));
    const isMember = isOwner || role !== null;
    const canSee = auth.role !== 'guest' && (ws.kind === 'open' || isMember);
    return {
      role: isOwner ? 'owner' : role,
      isOwner,
      canSee,
      canAddBoards: (auth.role === 'admin' || auth.role === 'member') && (ws.kind === 'open' || isMember),
    };
  }

  private async membersOf(auth: AuthContext, workspaceId: string): Promise<WorkspaceMemberPayload[]> {
    const rows = await this.db
      .select({
        userId: workspaceMembers.userId,
        role: workspaceMembers.role,
        email: users.email,
        fullName: userProfiles.fullName,
        avatarUrl: userProfiles.avatarUrl,
      })
      .from(workspaceMembers)
      .innerJoin(users, eq(users.id, workspaceMembers.userId))
      .innerJoin(
        accountMembers,
        and(eq(accountMembers.userId, workspaceMembers.userId), eq(accountMembers.accountId, auth.accountId)),
      )
      .leftJoin(userProfiles, eq(userProfiles.userId, workspaceMembers.userId))
      .where(eq(workspaceMembers.workspaceId, workspaceId))
      .orderBy(asc(workspaceMembers.createdAt));
    return rows.map((r) => ({
      userId: r.userId,
      fullName: r.fullName ?? r.email,
      email: r.email,
      avatarUrl: r.avatarUrl,
      role: r.role,
      isYou: r.userId === auth.userId,
    }));
  }

  private async folderInAccount(auth: AuthContext, folderId: string): Promise<typeof folders.$inferSelect> {
    const [row] = await this.db
      .select()
      .from(folders)
      .where(and(eq(folders.id, folderId), eq(folders.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Folder not found');
    const standing = await this.access.workspaceAccess(auth, row.workspaceId);
    if (!standing.canSee) throw new NotFoundException('Folder not found');
    return row;
  }

  /** Folders nest one level: the parent must be top-level, and a folder with sub-folders cannot become one. */
  private async assertCanParent(auth: AuthContext, workspaceId: string, parentId: string, childId: string | null): Promise<void> {
    if (parentId === childId) throw new BadRequestException('A folder cannot contain itself');
    const [parent] = await this.db
      .select({ parentFolderId: folders.parentFolderId })
      .from(folders)
      .where(and(eq(folders.id, parentId), eq(folders.workspaceId, workspaceId), eq(folders.accountId, auth.accountId)))
      .limit(1);
    if (!parent) throw new NotFoundException('Parent folder not found in this workspace');
    if (parent.parentFolderId) throw new BadRequestException('Folders can only be nested one level deep');
    if (childId) {
      const [child] = await this.db.select({ n: count() }).from(folders).where(eq(folders.parentFolderId, childId));
      if (Number(child?.n ?? 0) > 0) throw new BadRequestException('A folder with sub-folders cannot be nested');
    }
  }
}

function presentFolder(row: typeof folders.$inferSelect): FolderPayload {
  return { id: row.id, name: row.name, color: row.color, parentFolderId: row.parentFolderId, position: row.position };
}

function folderColor(value: string | undefined): string {
  if (value === undefined) return 'grey';
  if (!(FOLDER_COLORS as readonly string[]).includes(value)) {
    throw new BadRequestException(`color must be one of: ${FOLDER_COLORS.join(', ')}`);
  }
  return value;
}

