import { Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, eq } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import { boards, columns, groups, items } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService, forbidden, type BoardAccessProfile } from './board-access.service';
import { canEditColumn, canViewColumn } from './column-permissions';
import { boardCapabilities, type WriteAction } from './permissions';

export interface BoardRow {
  id: string;
  accountId: string;
  workspaceId: string;
  name: string;
  type: 'main' | 'shareable' | 'private';
  archivedAt: Date | null;
  trashedAt: Date | null;
}

export interface ItemRow {
  id: string;
  boardId: string;
  groupId: string;
  name: string;
  position: number;
  serial: number;
  parentItemId: string | null;
  archivedAt: Date | null;
  trashedAt: Date | null;
}

export type ColumnRow = typeof columns.$inferSelect;
export type GroupRow = typeof groups.$inferSelect;

/**
 * Resolves boards, groups, items and columns for write paths with every check
 * applied in one place: tenancy, board visibility, live (not archived/trashed),
 * the caller's role and the board's permission mode (see access/permissions.ts).
 * Shared by the boards, items, views, files and activity modules so the rules
 * cannot drift between them.
 *
 * Every write names what it touches (`WriteAction`): `writableBoard` defaults
 * to `structure` (the strictest, so a new write path fails closed),
 * `writableItem` to `edit_item`, groups and columns are always `structure`,
 * and cell writes go through `writableCell` (adds column permissions).
 * Refusals are 403 with a `code`; invisible things are 404.
 */
@Injectable()
export class BoardContextService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
  ) {}

  /** Viewers and guests never write. */
  assertEditorRole(auth: AuthContext): void {
    if (auth.role === 'viewer' || auth.role === 'guest') {
      throw forbidden('account_read_only', 'Your account role cannot modify boards');
    }
  }

  /** A visible board in the caller's account, live unless `includeInactive`. */
  async visibleBoard(auth: AuthContext, boardId: string, options?: { includeInactive?: boolean }): Promise<BoardRow> {
    const [board] = await this.db
      .select({
        id: boards.id,
        accountId: boards.accountId,
        workspaceId: boards.workspaceId,
        name: boards.name,
        type: boards.type,
        archivedAt: boards.archivedAt,
        trashedAt: boards.trashedAt,
      })
      .from(boards)
      .where(
        and(
          eq(boards.id, boardId),
          eq(boards.accountId, auth.accountId),
          options?.includeInactive ? undefined : boardIsLive(),
          this.boardAccess.visibleTo(auth),
        ),
      )
      .limit(1);
    if (!board) throw new NotFoundException('Board not found');
    return board;
  }

  /**
   * Visible + live + the caller may perform `action` (default `structure`).
   * Use `create_item` for adding items, `post_update` for the board
   * discussion and `precheck` when the caller re-checks each row itself.
   */
  async writableBoard(
    auth: AuthContext,
    boardId: string,
    options?: { includeInactive?: boolean; action?: WriteAction },
  ): Promise<BoardRow> {
    const board = await this.visibleBoard(auth, boardId, options);
    this.assertEditorRole(auth);
    await this.boardAccess.assertWrite(auth, boardId, options?.action ?? 'structure');
    return board;
  }

  /** Board owners (direct or via a team) and account admins. */
  async isBoardManager(auth: AuthContext, boardId: string): Promise<boolean> {
    return this.boardAccess.isManager(auth, boardId);
  }

  /** Whether the caller can edit items here at all (every item, or the assigned ones). */
  async canEdit(auth: AuthContext, boardId: string): Promise<boolean> {
    if (auth.role === 'viewer' || auth.role === 'guest') return false;
    if (auth.role === 'admin') return true;
    const profile = await this.boardAccess.profile(auth, boardId);
    return boardCapabilities(auth.role, profile.role, profile.mode).canEditItems;
  }

  async writableGroup(auth: AuthContext, groupId: string): Promise<GroupRow> {
    const [row] = await this.db
      .select({ group: groups })
      .from(groups)
      .innerJoin(boards, eq(groups.boardId, boards.id))
      .where(
        and(
          eq(groups.id, groupId),
          eq(boards.accountId, auth.accountId),
          boardIsLive(),
          this.boardAccess.visibleTo(auth),
        ),
      )
      .limit(1);
    if (!row) throw new NotFoundException('Group not found');
    this.assertEditorRole(auth);
    await this.boardAccess.assertWrite(auth, row.group.boardId, 'structure');
    return row.group;
  }

  /**
   * An item the caller may modify (`edit_item`: under `edit_assigned_rows`
   * only assigned rows), or comment on (`post_update`). Live by default;
   * `includeInactive` admits archived/trashed items (restore, permanent
   * delete), while the board itself must always be live.
   */
  async writableItem(
    auth: AuthContext,
    itemId: string,
    options?: { includeInactive?: boolean; action?: 'edit_item' | 'post_update' },
  ): Promise<ItemRow> {
    const row = await this.visibleItem(auth, itemId, options);
    this.assertEditorRole(auth);
    await this.boardAccess.assertWrite(auth, row.boardId, options?.action ?? 'edit_item', { itemId: row.id });
    return row;
  }

  /**
   * Item + column for a cell write: the item must be editable and the column
   * a column of the item's board that the caller may edit (column
   * permissions). Scope (items vs subitems) is checked by the caller.
   */
  async writableCell(
    auth: AuthContext,
    itemId: string,
    columnId: string,
  ): Promise<{ item: ItemRow; column: ColumnRow; profile: BoardAccessProfile }> {
    const item = await this.visibleItem(auth, itemId);
    this.assertEditorRole(auth);
    const profile = await this.boardAccess.assertWrite(auth, item.boardId, 'edit_item', { itemId: item.id });
    const [column] = await this.db
      .select()
      .from(columns)
      .where(and(eq(columns.id, columnId), eq(columns.boardId, item.boardId)))
      .limit(1);
    if (!column) throw new NotFoundException('Column not found on this board');
    await this.assertColumnEditable(auth, column, profile);
    return { item, column, profile };
  }

  /** Column permissions for a cell write (403 `column_view_restricted` / `column_edit_restricted`). */
  async assertColumnEditable(auth: AuthContext, column: ColumnRow, profile?: BoardAccessProfile): Promise<void> {
    if (column.permissions == null || auth.role === 'admin') return;
    const viewer = await this.boardAccess.columnViewer(auth, column.boardId, profile);
    if (!canViewColumn(column.permissions, viewer)) {
      throw forbidden('column_view_restricted', 'You do not have access to this column');
    }
    if (!canEditColumn(column.permissions, viewer)) {
      throw forbidden('column_edit_restricted', 'Only selected people can edit this column');
    }
  }

  async visibleItem(auth: AuthContext, itemId: string, options?: { includeInactive?: boolean }): Promise<ItemRow> {
    const [row] = await this.db
      .select({
        id: items.id,
        boardId: items.boardId,
        groupId: items.groupId,
        name: items.name,
        position: items.position,
        serial: items.serial,
        parentItemId: items.parentItemId,
        archivedAt: items.archivedAt,
        trashedAt: items.trashedAt,
      })
      .from(items)
      .innerJoin(boards, eq(items.boardId, boards.id))
      .where(
        and(
          eq(items.id, itemId),
          eq(boards.accountId, auth.accountId),
          options?.includeInactive ? undefined : itemIsLive(),
          boardIsLive(),
          this.boardAccess.visibleTo(auth),
        ),
      )
      .limit(1);
    if (!row) throw new NotFoundException('Item not found');
    return row;
  }

  /** A column the caller may restructure (rename, settings, move, delete). */
  async writableColumn(auth: AuthContext, columnId: string): Promise<ColumnRow> {
    const [row] = await this.db
      .select({ column: columns })
      .from(columns)
      .innerJoin(boards, eq(columns.boardId, boards.id))
      .where(
        and(
          eq(columns.id, columnId),
          eq(boards.accountId, auth.accountId),
          boardIsLive(),
          this.boardAccess.visibleTo(auth),
        ),
      )
      .limit(1);
    if (!row) throw new NotFoundException('Column not found');
    this.assertEditorRole(auth);
    const profile = await this.boardAccess.assertWrite(auth, row.column.boardId, 'structure');
    // A column hidden from the caller does not exist for them.
    if (row.column.permissions != null && !canViewColumn(row.column.permissions, await this.boardAccess.columnViewer(auth, row.column.boardId, profile))) {
      throw new NotFoundException('Column not found');
    }
    return row.column;
  }
}
