import { BadRequestException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, count, eq, inArray, isNull, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import {
  accountMembers,
  activityLog,
  boards,
  columns,
  columnValues,
  files,
  groups,
  items,
  teamMembers,
  teams,
  updates,
} from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService, type ItemRow } from '../access/board-context.service';
import { AgileHooksService } from '../agile/agile-hooks.service';
import type { TransitionMode } from '../agile/workflow.service';
import { EventsService } from '../events/events.service';
import type { EventInput, FormVia } from '../events/event-types';
import { NotifierService } from '../notifications/notifier.service';
import { planColumnMapping, remapCellValue } from './board-transfer';
import { assignedTeamIds, assignedUserIds, defaultSettingsFor, normalizeColumnValue, type ColumnSettings } from './column-values';
import { bumpVersion, itemVersionGuard, StaleVersionError, staleVersionConflict } from './concurrency';
import { neighboursFor, needsRebalance, positionAtEnd, positionBetween, rebalanced } from './positioning';
import { presentItem, type ItemPayload } from './presenters';
import { DependenciesService } from '../relations/dependencies.service';
import { LinksService } from '../relations/links.service';
import { RelationsService } from '../relations/relations.service';
import { LINK_COLUMN_TYPES } from '../relations/computed';
import { copyItemConnections, moveItemRelations } from '../relations/relations-transfer';
import { assertColumnUnlocked } from '../approvals/approval-locks';

export type BatchAction = 'archive' | 'trash' | 'restore' | 'duplicate' | 'move' | 'set_cell' | 'delete_permanent';

/** Default column set created with a board's first subitem, as on monday. */
const DEFAULT_SUBITEM_COLUMNS = [
  { type: 'status', title: 'Status' },
  { type: 'people', title: 'Owner' },
  { type: 'date', title: 'Date' },
] as const;

/**
 * Item-level writes: items and subitems, cells, archive/trash/restore,
 * duplicate, batch actions and moving items between boards.
 *
 * Every write runs in one transaction that also records its domain events
 * (realtime, automations and webhooks are fed from those) and any in-app
 * notifications, so none of them can exist for a change that rolled back.
 */
@Injectable()
export class ItemWritesService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly notifier: NotifierService,
    private readonly ctx: BoardContextService,
    private readonly boardAccess: BoardAccessService,
    private readonly agile: AgileHooksService,
    private readonly links: LinksService,
    private readonly dependencies: DependenciesService,
    private readonly relations: RelationsService,
  ) {
    // Strict dependency shifts are ordinary cell writes through writeCellsInTx.
    this.dependencies.registerWriter((exec, auth, boardId, writes) =>
      this.writeCellsInTx(exec, auth, boardId, writes, { mode: 'automation', cascade: false }),
    );
  }

  private record(tx: Executor, auth: AuthContext, input: EventInput): Promise<unknown> {
    return this.events.record(tx, auth, input);
  }

  // --------------------------------------------------------------------- items

  async createItem(
    auth: AuthContext,
    boardId: string,
    dto: { groupId: string; name: string; afterItemId?: string | null; values?: Record<string, unknown> },
  ): Promise<ItemPayload> {
    await this.ctx.writableBoard(auth, boardId, { action: 'create_item' });
    return this.insertItem(auth, boardId, dto);
  }

  /**
   * Creates an item for a system writer that already did its own checks
   * (public form submissions): no board-access check, no human actor. The
   * actor's `via` (e.g. `{formId}`) is stamped on the activity rows and the
   * events, so automations and webhooks fire as for any created item. Cell
   * writes use the automation transition mode (no assignee/owner conditions).
   */
  async createItemAsSystem(
    actor: { accountId: string; via: FormVia; clientId?: string; userId?: string | null },
    boardId: string,
    dto: { groupId: string; name: string; values?: Record<string, unknown> },
  ): Promise<ItemPayload> {
    const auth = {
      userId: (actor.userId ?? null) as unknown as string,
      accountId: actor.accountId,
      role: 'member',
      actorType: 'system',
      clientId: actor.clientId,
      via: actor.via,
    } as AuthContext & { via: FormVia };
    return this.insertItem(auth, boardId, dto, 'automation');
  }

  private async insertItem(
    auth: AuthContext,
    boardId: string,
    dto: { groupId: string; name: string; afterItemId?: string | null; values?: Record<string, unknown> },
    mode?: TransitionMode,
  ): Promise<ItemPayload> {
    const [group] = await this.db
      .select({ id: groups.id })
      .from(groups)
      .where(and(eq(groups.id, dto.groupId), eq(groups.boardId, boardId)))
      .limit(1);
    if (!group) throw new NotFoundException('Group not found on this board');
    const initialCells = await this.initialCellColumns(boardId, dto.values);

    const payload = await this.events.transaction(async (tx) => {
      const ordered = await this.siblings(tx, { groupId: dto.groupId, parentItemId: null });
      const position =
        dto.afterItemId === undefined
          ? positionAtEnd(ordered.map((i) => i.position))
          : positionBetween(...pair(neighboursFor(ordered, dto.afterItemId)));
      const [row] = await tx
        .insert(items)
        .values({
          boardId,
          groupId: dto.groupId,
          name: dto.name.trim(),
          position,
          serial: await this.nextSerial(tx, boardId),
          createdByUserId: auth.userId,
          updatedByUserId: auth.userId,
        })
        .returning();
      await tx.insert(activityLog).values({
        boardId,
        itemId: row.id,
        actorUserId: auth.userId,
        event: 'item_created',
        payload: { name: row.name, groupId: dto.groupId },
      });
      // Initial values go through the normal cell write (validation,
      // workflow entry, item-type required columns), then the agile defaults.
      for (const { column, raw } of initialCells) await this.writeCell(tx, auth, row, column, raw, undefined, mode);
      const filled = (await this.agile.onItemCreated(tx, auth, row)) || initialCells.length > 0;
      const created = filled ? await this.loadItemPayload(row.id, tx) : presentItem(row, {}, 0);
      await this.record(tx, auth, { type: 'item.created', boardId, itemId: row.id, payload: { groupId: dto.groupId, item: created } });
      return created;
    });

    await this.touchBoard(boardId);
    return payload;
  }

  /** Adds a subitem under `parentId`, creating the board's subitem columns on first use. */
  async createSubitem(auth: AuthContext, parentId: string, dto: { name: string; afterItemId?: string | null }): Promise<ItemPayload> {
    const parent = await this.ctx.writableItem(auth, parentId);
    if (parent.parentItemId) throw new BadRequestException('Subitems cannot have subitems of their own');

    const payload = await this.events.transaction(async (tx) => {
      const columnsCreated = await this.ensureSubitemColumns(tx, parent.boardId);
      const ordered = await this.siblings(tx, { groupId: parent.groupId, parentItemId: parent.id });
      const position =
        dto.afterItemId === undefined
          ? positionAtEnd(ordered.map((i) => i.position))
          : positionBetween(...pair(neighboursFor(ordered, dto.afterItemId)));
      const [row] = await tx
        .insert(items)
        .values({
          boardId: parent.boardId,
          groupId: parent.groupId,
          parentItemId: parent.id,
          name: dto.name.trim(),
          position,
          serial: await this.nextSerial(tx, parent.boardId),
          createdByUserId: auth.userId,
          updatedByUserId: auth.userId,
        })
        .returning();
      await tx.insert(activityLog).values({
        boardId: parent.boardId,
        itemId: row.id,
        actorUserId: auth.userId,
        event: 'item_created',
        payload: { name: row.name, groupId: parent.groupId, parentItemId: parent.id, parentName: parent.name },
      });
      // The parent's own fields are untouched, so its version stays put.
      await tx.update(items).set({ updatedAt: new Date(), updatedByUserId: auth.userId }).where(eq(items.id, parent.id));
      const created = (await this.agile.onItemCreated(tx, auth, row)) ? await this.loadItemPayload(row.id, tx) : presentItem(row, {}, 0);
      await this.record(tx, auth, {
        type: 'item.created',
        boardId: parent.boardId,
        itemId: row.id,
        payload: { groupId: parent.groupId, item: created },
      });
      if (columnsCreated) {
        // Other viewers need the new subitem column set.
        await this.record(tx, auth, { type: 'board.updated', boardId: parent.boardId, payload: { patch: { subitemColumns: true } } });
      }
      return created;
    });

    await this.touchBoard(parent.boardId);
    return payload;
  }

  /** Renames an item; with `expectedVersion`, only if nobody changed it since (409 otherwise). */
  async renameItem(auth: AuthContext, itemId: string, name: string, expectedVersion?: number) {
    const item = await this.ctx.writableItem(auth, itemId);
    const updated = await this.guardVersion(auth, itemId, () =>
      this.events.transaction(async (tx) => {
        const [row] = await tx
          .update(items)
          .set({ name: name.trim(), updatedAt: new Date(), updatedByUserId: auth.userId, version: bumpVersion() })
          .where(itemVersionGuard(itemId, expectedVersion))
          .returning();
        if (!row) throw new StaleVersionError(itemId);
        if (row.name !== item.name) {
          await tx.insert(activityLog).values({
            boardId: item.boardId,
            itemId,
            actorUserId: auth.userId,
            event: 'item_renamed',
            payload: { from: item.name, to: row.name },
          });
        }
        await this.record(tx, auth, {
          type: 'item.updated',
          boardId: item.boardId,
          itemId,
          payload: {
            itemId,
            patch: { name: row.name, updatedAt: row.updatedAt.toISOString(), updatedByUserId: auth.userId, version: row.version },
          },
        });
        return row;
      }),
    );
    await this.touchBoard(item.boardId);
    return { id: updated.id, name: updated.name, version: updated.version };
  }

  /**
   * Moves an item within or between groups on the same board. Subitems only
   * reorder among their siblings; a parent carries its subitems along.
   */
  async moveItem(auth: AuthContext, itemId: string, dto: { groupId?: string; afterItemId?: string | null }) {
    const item = await this.ctx.writableItem(auth, itemId);
    if (item.parentItemId && dto.groupId && dto.groupId !== item.groupId) {
      throw new BadRequestException('Subitems move with their parent; reorder them among their siblings instead');
    }
    const targetGroupId = dto.groupId ?? item.groupId;
    if (targetGroupId !== item.groupId) {
      const [group] = await this.db
        .select({ id: groups.id })
        .from(groups)
        .where(and(eq(groups.id, targetGroupId), eq(groups.boardId, item.boardId)))
        .limit(1);
      if (!group) throw new NotFoundException('Target group is not on this board');
    }

    await this.events.transaction(async (tx) => {
      await this.place(tx, auth, item, targetGroupId, dto.afterItemId === undefined ? null : dto.afterItemId);
      if (targetGroupId !== item.groupId) {
        await tx.insert(activityLog).values({
          boardId: item.boardId,
          itemId,
          actorUserId: auth.userId,
          event: 'item_moved',
          payload: { from: item.groupId, to: targetGroupId, name: item.name },
        });
      }
      await this.record(tx, auth, {
        type: 'item.moved',
        boardId: item.boardId,
        itemId,
        payload: { itemId, groupId: targetGroupId, fromGroupId: item.groupId },
      });
    });
    await this.touchBoard(item.boardId);
    return { ok: true as const };
  }

  async archiveItem(auth: AuthContext, itemId: string) {
    const item = await this.ctx.writableItem(auth, itemId);
    await this.events.transaction(async (tx) => {
      await this.archiveRows(tx, auth, [item], 'archive');
      await this.record(tx, auth, { type: 'item.deleted', boardId: item.boardId, itemId, payload: { itemId, reason: 'archived' } });
    });
    await this.touchBoard(item.boardId);
    return { ok: true as const };
  }

  async trashItem(auth: AuthContext, itemId: string) {
    const item = await this.ctx.writableItem(auth, itemId, { includeInactive: true });
    if (item.trashedAt) return { ok: true as const };
    await this.events.transaction(async (tx) => {
      await this.archiveRows(tx, auth, [item], 'trash');
      await this.record(tx, auth, { type: 'item.deleted', boardId: item.boardId, itemId, payload: { itemId, reason: 'trashed' } });
    });
    await this.touchBoard(item.boardId);
    return { ok: true as const };
  }

  /** Restores from the archive or the trash, subitems included. */
  async restoreItem(auth: AuthContext, itemId: string): Promise<ItemPayload> {
    const item = await this.ctx.writableItem(auth, itemId, { includeInactive: true });
    if (!item.archivedAt && !item.trashedAt) return this.redacted(auth, item.boardId, await this.loadItemPayload(itemId));
    if (item.parentItemId) {
      const [parent] = await this.db
        .select({ archivedAt: items.archivedAt, trashedAt: items.trashedAt })
        .from(items)
        .where(eq(items.id, item.parentItemId))
        .limit(1);
      if (!parent || parent.archivedAt || parent.trashedAt) {
        throw new BadRequestException('Restore the parent item first');
      }
    }
    const payload = await this.events.transaction(async (tx) => {
      await this.restoreRows(tx, auth, [item]);
      const restored = await this.loadItemPayload(itemId, tx);
      await this.record(tx, auth, { type: 'item.created', boardId: item.boardId, itemId, payload: { groupId: item.groupId, item: restored, source: 'restored' } });
      return restored;
    });
    await this.touchBoard(item.boardId);
    return this.redacted(auth, item.boardId, payload);
  }

  /** Hard delete from the trash — board owners and account admins only. */
  async deleteItemPermanently(auth: AuthContext, itemId: string) {
    const item = await this.ctx.writableItem(auth, itemId, { includeInactive: true });
    if (!item.trashedAt) throw new BadRequestException('Move the item to the trash before deleting it permanently');
    if (!(await this.ctx.isBoardManager(auth, item.boardId))) {
      throw new ForbiddenException('Only board owners can permanently delete items');
    }
    await this.events.transaction(async (tx) => {
      await tx.delete(items).where(eq(items.id, itemId));
      await this.record(tx, auth, { type: 'item.deleted', boardId: item.boardId, itemId, payload: { itemId, reason: 'deleted' } });
    });
    return { ok: true as const };
  }

  /** Copies an item, its cell values and its subitems directly below the original. */
  async duplicateItem(auth: AuthContext, itemId: string): Promise<ItemPayload> {
    const item = await this.ctx.writableItem(auth, itemId);
    // A top-level copy is a new item on the board.
    if (!item.parentItemId) await this.boardAccess.assertWrite(auth, item.boardId, 'create_item');
    const payload = await this.events.transaction(async (tx) => {
      const copyId = await this.duplicateRow(tx, auth, item);
      const copy = await this.loadItemPayload(copyId, tx);
      await this.record(tx, auth, { type: 'item.created', boardId: item.boardId, itemId: copyId, payload: { groupId: item.groupId, item: copy } });
      return copy;
    });
    await this.touchBoard(item.boardId);
    return this.redacted(auth, item.boardId, payload);
  }

  // --------------------------------------------------------------------- cells

  /**
   * Sets or clears one cell. The value shape is validated against the column
   * type, files columns are checked against the item's own files, and
   * assigning a person notifies them. With `expectedVersion`, the write only
   * applies to the item version the client last saw (409 otherwise).
   */
  async setCellValue(auth: AuthContext, itemId: string, columnId: string, raw: unknown, expectedVersion?: number) {
    // Item editable (permission mode) and column editable (column permissions).
    const { item, column } = await this.ctx.writableCell(auth, itemId, columnId);
    const expectedScope = item.parentItemId ? 'subitems' : 'items';
    if (column.scope !== expectedScope) {
      throw new BadRequestException(`That column belongs to the board's ${column.scope}, not its ${expectedScope}`);
    }

    const result = await this.guardVersion(auth, itemId, () =>
      this.events.transaction(async (tx) => {
        const written = await this.writeCell(tx, auth, item, column, raw, expectedVersion);
        await this.notifyNewAssignees(tx, auth, {
          boardId: item.boardId,
          itemId,
          itemName: item.name,
          columnType: column.type,
          previous: written.previous,
          next: written.value,
        });
        await this.recordCellChange(tx, auth, item, column, written);
        // Other items the write touched (two-way connections, strict
        // dependency shifts), then anything whose computed values moved.
        await this.events.recordAll(tx, auth, written.effects);
        const touched = [itemId, ...written.effects.map((e) => e.itemId).filter((id): id is string => !!id)];
        await this.events.recordAll(tx, auth, await this.relations.staleComputedEvents(tx, [...new Set(touched)]));
        return written;
      }),
    );
    await this.touchBoard(item.boardId);
    const computed = (await this.relations.computeForBoardItems(this.db, auth, item.boardId, [itemId])).values.get(itemId);
    return { columnId, value: result.value, version: result.version, ...(computed ? { computed } : {}) };
  }

  // --------------------------------------------------------------------- batch

  async batch(
    auth: AuthContext,
    boardId: string,
    dto: { itemIds: string[]; action: BatchAction; groupId?: string; columnId?: string; value?: unknown },
  ): Promise<{ affected: number; items?: ItemPayload[] }> {
    // Role/mode gate first; every row (and the column) is checked below.
    await this.ctx.writableBoard(auth, boardId, { action: 'precheck' });
    const ids = [...new Set(dto.itemIds)];
    const rows = await this.db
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
      .where(and(eq(items.boardId, boardId), inArray(items.id, ids)))
      .orderBy(asc(items.position));
    if (rows.length !== ids.length) throw new NotFoundException('Some items are not on this board');
    const profile = await this.boardAccess.profile(auth, boardId);
    await this.boardAccess.assertItemsEditable(auth, boardId, ids, profile);
    if (dto.action === 'duplicate' && rows.some((r) => !r.parentItemId)) {
      await this.boardAccess.assertWrite(auth, boardId, 'create_item', { profile });
    }

    const live = rows.filter((r) => !r.archivedAt && !r.trashedAt);

    // Everything that can be refused is checked before the transaction opens.
    let column: typeof columns.$inferSelect | undefined;
    switch (dto.action) {
      case 'delete_permanent':
        if (!(await this.ctx.isBoardManager(auth, boardId))) {
          throw new ForbiddenException('Only board owners can permanently delete items');
        }
        break;
      case 'move': {
        if (!dto.groupId) throw new BadRequestException('groupId is required to move items');
        const [group] = await this.db
          .select({ id: groups.id })
          .from(groups)
          .where(and(eq(groups.id, dto.groupId), eq(groups.boardId, boardId)))
          .limit(1);
        if (!group) throw new NotFoundException('Target group is not on this board');
        break;
      }
      case 'set_cell':
        if (!dto.columnId) throw new BadRequestException('columnId is required to set a cell');
        [column] = await this.db
          .select()
          .from(columns)
          .where(and(eq(columns.id, dto.columnId), eq(columns.boardId, boardId)))
          .limit(1);
        if (!column) throw new NotFoundException('Column not found on this board');
        await this.ctx.assertColumnEditable(auth, column, profile);
        break;
    }

    const produced = await this.events.transaction(async (tx) => {
      let out: string[] = [];
      // Events are recorded after every row write: recording takes the board
      // row lock, and item locks must always be taken before it (as single
      // writes do), or a batch and a cell edit could deadlock.
      const pending: EventInput[] = [];
      switch (dto.action) {
        case 'archive':
        case 'trash': {
          const targets = dto.action === 'archive' ? live : rows.filter((r) => !r.trashedAt);
          await this.archiveRows(tx, auth, targets, dto.action);
          for (const r of targets) {
            pending.push({
              type: 'item.deleted',
              boardId,
              itemId: r.id,
              payload: { itemId: r.id, reason: dto.action === 'archive' ? 'archived' : 'trashed' },
            });
          }
          break;
        }
        case 'restore': {
          const targets = rows.filter((r) => r.archivedAt || r.trashedAt);
          await this.restoreRows(tx, auth, targets);
          out = targets.map((r) => r.id);
          break;
        }
        case 'delete_permanent': {
          const trashed = rows.filter((r) => r.trashedAt).map((r) => r.id);
          if (trashed.length) await tx.delete(items).where(inArray(items.id, trashed));
          for (const id of trashed) {
            pending.push({ type: 'item.deleted', boardId, itemId: id, payload: { itemId: id, reason: 'deleted' } });
          }
          break;
        }
        case 'duplicate':
          for (const row of live) out.push(await this.duplicateRow(tx, auth, row));
          break;
        case 'move':
          for (const row of live.filter((r) => !r.parentItemId)) {
            if (row.groupId === dto.groupId) continue;
            await this.place(tx, auth, row, dto.groupId!, undefined);
            await tx.insert(activityLog).values({
              boardId,
              itemId: row.id,
              actorUserId: auth.userId,
              event: 'item_moved',
              payload: { from: row.groupId, to: dto.groupId, name: row.name },
            });
            pending.push({
              type: 'item.moved',
              boardId,
              itemId: row.id,
              payload: { itemId: row.id, groupId: dto.groupId!, fromGroupId: row.groupId },
            });
          }
          break;
        case 'set_cell': {
          const target = column!;
          for (const row of live.filter((r) => (r.parentItemId ? 'subitems' : 'items') === target.scope)) {
            const written = await this.writeCell(tx, auth, row, target, dto.value ?? null);
            await this.notifyNewAssignees(tx, auth, {
              boardId,
              itemId: row.id,
              itemName: row.name,
              columnType: target.type,
              previous: written.previous,
              next: written.value,
            });
            pending.push({
              type: 'cell.changed',
              boardId,
              itemId: row.id,
              payload: {
                itemId: row.id,
                columnId: target.id,
                columnType: target.type,
                value: written.value,
                previous: written.previous,
                version: written.version,
              },
            });
            pending.push(...written.effects);
          }
          pending.push(
            ...(await this.relations.staleComputedEvents(
              tx,
              live.map((r) => r.id),
            )),
          );
          break;
        }
      }
      // Per-item events for subscribers, then one summary event: clients
      // refetch on it rather than replaying N changes.
      pending.push({ type: 'board.updated', boardId, payload: { patch: { batch: dto.action } } });
      await this.events.recordAll(tx, auth, pending);
      return out;
    });

    await this.touchBoard(boardId);
    const affected = dto.action === 'duplicate' || dto.action === 'restore' ? produced.length : rows.length;
    if (produced.length) {
      const payloads = await Promise.all(produced.map((id) => this.loadItemPayload(id)));
      const redactor = await this.boardAccess.redactorFor(auth, [boardId]);
      return { affected, items: payloads.map((p) => redactor.item(boardId, p)) };
    }
    return { affected };
  }

  // ------------------------------------------------------------- move to board

  async movePreview(auth: AuthContext, itemId: string, targetBoardId: string) {
    const item = await this.ctx.visibleItem(auth, itemId);
    if (item.parentItemId) throw new BadRequestException('Move the parent item instead');
    const target = await this.ctx.visibleBoard(auth, targetBoardId);
    if (target.id === item.boardId) throw new BadRequestException('The item is already on that board');

    const [sourceCols, targetCols, targetGroups, subitemCount] = await Promise.all([
      this.db.select().from(columns).where(eq(columns.boardId, item.boardId)).orderBy(asc(columns.position)),
      this.db.select().from(columns).where(eq(columns.boardId, target.id)).orderBy(asc(columns.position)),
      this.db.select().from(groups).where(eq(groups.boardId, target.id)).orderBy(asc(groups.position)),
      this.db
        .select({ n: count() })
        .from(items)
        .where(and(eq(items.parentItemId, item.id), itemIsLive())),
    ]);
    const plan = planColumnMapping(sourceCols, targetCols);
    return {
      targetBoard: { id: target.id, name: target.name },
      groups: targetGroups.map((g) => ({ id: g.id, title: g.title, color: g.color })),
      mapping: plan.mapping,
      dropped: plan.dropped,
      subitemCount: Number(subitemCount[0]?.n ?? 0),
    };
  }

  /**
   * Moves an item (with its subitems, updates, files and activity) to another
   * board, translating cell values through the column mapping.
   */
  async moveToBoard(
    auth: AuthContext,
    itemId: string,
    dto: { boardId: string; groupId: string; statusLabels?: Record<string, string | null> },
  ) {
    const item = await this.ctx.writableItem(auth, itemId);
    if (item.parentItemId) throw new BadRequestException('Move the parent item instead');
    const target = await this.ctx.writableBoard(auth, dto.boardId, { action: 'create_item' });
    if (target.id === item.boardId) throw new BadRequestException('The item is already on that board');
    const [group] = await this.db
      .select({ id: groups.id })
      .from(groups)
      .where(and(eq(groups.id, dto.groupId), eq(groups.boardId, target.id)))
      .limit(1);
    if (!group) throw new NotFoundException('Target group is not on that board');

    const [sourceBoard] = await this.db.select({ name: boards.name }).from(boards).where(eq(boards.id, item.boardId)).limit(1);
    const sourceCols = await this.db.select().from(columns).where(eq(columns.boardId, item.boardId));
    const subitemRows = await this.db
      .select()
      .from(items)
      .where(and(eq(items.parentItemId, item.id), itemIsLive()))
      .orderBy(asc(items.position));

    await this.events.transaction(async (tx) => {
      // Lock order matches every other write — the moving item rows first,
      // then the board rows (both get an event, so a seq bump), boards in id
      // order so two opposite moves cannot deadlock on each other.
      await tx.execute(
        sql`select id from ${items} where id = ${item.id} or parent_item_id = ${item.id} order by id for update`,
      );
      await tx.execute(
        sql`select id from ${boards} where id in (${item.boardId}, ${target.id}) order by id for no key update`,
      );
      if (subitemRows.length) await this.ensureSubitemColumns(tx, target.id);
      const targetCols = await tx.select().from(columns).where(eq(columns.boardId, target.id));
      const plan = planColumnMapping(sourceCols, targetCols);
      const sourceById = new Map(sourceCols.map((c) => [c.id, c]));
      const targetById = new Map(targetCols.map((c) => [c.id, c]));

      const movingIds = [item.id, ...subitemRows.map((s) => s.id)];
      const valueRows = await tx.select().from(columnValues).where(inArray(columnValues.itemId, movingIds));
      await tx.delete(columnValues).where(inArray(columnValues.itemId, movingIds));
      const mapped = valueRows.flatMap((v) => {
        const mapping = plan.mapping.find((m) => m.sourceColumnId === v.columnId);
        const source = sourceById.get(v.columnId);
        if (!mapping?.targetColumnId || !source) return [];
        const targetColumn = targetById.get(mapping.targetColumnId)!;
        const value = remapCellValue(source.type, v.value as Record<string, unknown> | null, source.settings, targetColumn.settings);
        return value ? [{ itemId: v.itemId, columnId: targetColumn.id, value, updatedByUserId: auth.userId }] : [];
      });
      // Sprint/type/workflow rules of the target board (may refuse with 422).
      const translated = await this.agile.onMoveToBoard(tx, auth, {
        parentItemId: item.id,
        movingIds,
        sourceBoardId: item.boardId,
        targetBoardId: target.id,
        targetColumns: targetCols,
        values: mapped,
        statusLabels: dto.statusLabels,
      });
      if (translated.length) await tx.insert(columnValues).values(translated);
      await this.agile.recordArrivalStatuses(tx, auth, target.id, targetById, translated);
      await moveItemRelations(tx, movingIds, plan.mapping, sourceCols, targetCols);

      // New serials on the target board, keeping the parent before its subitems.
      const ordered = await this.siblings(tx, { groupId: dto.groupId, parentItemId: null });
      let serial = await this.nextSerial(tx, target.id);
      await tx
        .update(items)
        .set({
          boardId: target.id,
          groupId: dto.groupId,
          position: positionAtEnd(ordered.map((i) => i.position)),
          serial: serial++,
          updatedAt: new Date(),
          updatedByUserId: auth.userId,
          version: bumpVersion(),
        })
        .where(eq(items.id, item.id));
      for (const sub of subitemRows) {
        await tx
          .update(items)
          .set({
            boardId: target.id,
            groupId: dto.groupId,
            serial: serial++,
            updatedAt: new Date(),
            updatedByUserId: auth.userId,
            version: bumpVersion(),
          })
          .where(eq(items.id, sub.id));
      }

      await tx.update(updates).set({ boardId: target.id }).where(inArray(updates.itemId, movingIds));
      await tx.update(files).set({ boardId: target.id, columnId: null }).where(inArray(files.itemId, movingIds));
      // Files column cells cannot be re-homed (their column ids differ), so
      // moved files stay reachable from the item's Files tab instead.
      const fileColumnIds = targetCols.filter((c) => c.type === 'files').map((c) => c.id);
      if (fileColumnIds.length) {
        await tx
          .delete(columnValues)
          .where(and(inArray(columnValues.itemId, movingIds), inArray(columnValues.columnId, fileColumnIds)));
      }
      await tx.update(activityLog).set({ boardId: target.id }).where(inArray(activityLog.itemId, movingIds));

      await tx.insert(activityLog).values([
        {
          boardId: item.boardId,
          actorUserId: auth.userId,
          event: 'item_moved_to_board',
          payload: { itemId: item.id, itemName: item.name, fromBoardId: item.boardId, toBoardId: target.id, toBoardName: target.name },
        },
        {
          boardId: target.id,
          itemId: item.id,
          actorUserId: auth.userId,
          event: 'item_moved_to_board',
          payload: { itemName: item.name, fromBoardId: item.boardId, fromBoardName: sourceBoard?.name ?? '', toBoardId: target.id },
        },
      ]);

      await this.record(tx, auth, {
        type: 'item.deleted',
        boardId: item.boardId,
        itemId: item.id,
        payload: { itemId: item.id, reason: 'moved_to_board' },
      });
      const moved = await this.loadItemPayload(item.id, tx);
      await this.record(tx, auth, { type: 'item.created', boardId: target.id, itemId: item.id, payload: { groupId: dto.groupId, item: moved, source: 'moved_to_board' } });
    });

    await Promise.all([this.touchBoard(item.boardId), this.touchBoard(target.id)]);
    return { itemId: item.id, boardId: target.id };
  }

  // ------------------------------------------------------- programmatic writes

  /**
   * Writes many cells on one board inside the caller's transaction, through
   * the same path as a user's cell edit (validation, workflow enforcement,
   * status history, sprint/type rules, activity log, version bump, assignee
   * notifications) and records their `cell.changed` events. The entry point
   * for system writers: sprint completion, automations, importers. Use
   * `mode: 'automation'` for writes without a human actor (assignee/owner
   * workflow conditions are skipped; transitions still apply).
   */
  async writeCellsInTx(
    tx: Executor,
    auth: AuthContext,
    boardId: string,
    writes: Array<{ itemId: string; columnId: string; value: unknown }>,
    options: { mode?: TransitionMode; cascade?: boolean } = {},
  ): Promise<Array<{ itemId: string; columnId: string; value: Record<string, unknown> | null; version: number }>> {
    if (writes.length === 0) return [];
    const itemIds = [...new Set(writes.map((w) => w.itemId))];
    const columnIds = [...new Set(writes.map((w) => w.columnId))];
    const [itemRows, columnRows] = await Promise.all([
      tx.select().from(items).where(and(eq(items.boardId, boardId), inArray(items.id, itemIds))),
      tx.select().from(columns).where(and(eq(columns.boardId, boardId), inArray(columns.id, columnIds))),
    ]);
    const itemById = new Map(itemRows.map((r) => [r.id, r]));
    const columnById = new Map(columnRows.map((c) => [c.id, c]));
    const pending: EventInput[] = [];
    const out = [];
    for (const write of writes) {
      const item = itemById.get(write.itemId);
      const column = columnById.get(write.columnId);
      if (!item) throw new NotFoundException('Some items are not on this board');
      if (!column) throw new NotFoundException('Column not found on this board');
      const written = await this.writeCell(tx, auth, item, column, write.value, undefined, options.mode, options.cascade ?? true);
      await this.notifyNewAssignees(tx, auth, {
        boardId,
        itemId: item.id,
        itemName: item.name,
        columnType: column.type,
        previous: written.previous,
        next: written.value,
      });
      pending.push({
        type: 'cell.changed',
        boardId,
        itemId: item.id,
        payload: {
          itemId: item.id,
          columnId: column.id,
          columnType: column.type,
          value: written.value,
          previous: written.previous,
          version: written.version,
        },
      });
      pending.push(...written.effects);
      out.push({ itemId: item.id, columnId: column.id, value: written.value, version: written.version });
    }
    // Item rows are locked above; the board row (seq) only after, as everywhere.
    await this.events.recordAll(tx, auth, pending);
    return out;
  }

  /**
   * Resolves `values` of a create request to columns of the board's item
   * scope, ordered so item-type cells are written last (their required
   * columns must already be in place) and statuses just before them.
   */
  private async initialCellColumns(boardId: string, values: Record<string, unknown> | undefined) {
    const ids = Object.keys(values ?? {});
    if (!ids.length) return [];
    const rows = await this.db.select().from(columns).where(and(eq(columns.boardId, boardId), inArray(columns.id, ids)));
    if (rows.length !== ids.length) throw new NotFoundException('Some value columns are not on this board');
    if (rows.some((c) => c.scope !== 'items')) throw new BadRequestException('Item values must use item-level columns');
    const order = (type: string) => (type === 'item_type' ? 2 : type === 'status' ? 1 : 0);
    return rows.sort((a, b) => order(a.type) - order(b.type)).map((column) => ({ column, raw: values![column.id] }));
  }

  // -------------------------------------------------------------------- shared

  /** Full item payload with values and subitems, for realtime and responses. */
  async loadItemPayload(itemId: string, exec: Executor = this.db): Promise<ItemPayload> {
    const [row] = await exec.select().from(items).where(eq(items.id, itemId)).limit(1);
    if (!row) throw new NotFoundException('Item not found');
    const subRows = row.parentItemId
      ? []
      : await exec
          .select()
          .from(items)
          .where(and(eq(items.parentItemId, itemId), itemIsLive()))
          .orderBy(asc(items.position));
    const ids = [itemId, ...subRows.map((s) => s.id)];
    const valueRows = await exec.select().from(columnValues).where(inArray(columnValues.itemId, ids));
    const updateCounts = await exec
      .select({ itemId: updates.itemId, n: count() })
      .from(updates)
      .where(inArray(updates.itemId, ids))
      .groupBy(updates.itemId);
    const valuesFor = (id: string) => {
      const bag: Record<string, unknown> = {};
      for (const v of valueRows) if (v.itemId === id) bag[v.columnId] = v.value;
      return bag;
    };
    const countFor = (id: string) => Number(updateCounts.find((u) => u.itemId === id)?.n ?? 0);
    return presentItem(
      row,
      valuesFor(itemId),
      countFor(itemId),
      subRows.map((s) => presentItem(s, valuesFor(s.id), countFor(s.id))),
    );
  }

  /**
   * Runs a versioned write; when it lost the race, answers 409 with the item
   * as it stands now (read after the failed transaction rolled back).
   */
  private async guardVersion<T>(auth: AuthContext, itemId: string, write: () => Promise<T>): Promise<T> {
    try {
      return await write();
    } catch (err) {
      if (err instanceof StaleVersionError) {
        const current = await this.loadItemPayload(itemId);
        const [row] = await this.db.select({ boardId: items.boardId }).from(items).where(eq(items.id, itemId)).limit(1);
        throw staleVersionConflict(row ? await this.redacted(auth, row.boardId, current) : current);
      }
      throw err;
    }
  }

  /** An item payload as the caller may see it (column view permissions applied). */
  private async redacted(auth: AuthContext, boardId: string, payload: ItemPayload): Promise<ItemPayload> {
    const redactor = await this.boardAccess.redactorFor(auth, [boardId]);
    return redactor.item(boardId, payload);
  }

  /** `cell.changed` plus the `item.updated` stamp older clients use to refresh "last updated". */
  private async recordCellChange(
    tx: Executor,
    auth: AuthContext,
    item: ItemRow,
    column: typeof columns.$inferSelect,
    written: { previous: Record<string, unknown> | null; value: Record<string, unknown> | null; updatedAt: Date; version: number },
  ): Promise<void> {
    await this.record(tx, auth, {
      type: 'cell.changed',
      boardId: item.boardId,
      itemId: item.id,
      payload: {
        itemId: item.id,
        columnId: column.id,
        columnType: column.type,
        value: written.value,
        previous: written.previous,
        version: written.version,
      },
    });
    await this.record(tx, auth, {
      type: 'item.updated',
      boardId: item.boardId,
      itemId: item.id,
      payload: {
        itemId: item.id,
        patch: { updatedAt: written.updatedAt.toISOString(), updatedByUserId: auth.userId, version: written.version },
      },
    });
  }

  /** Live siblings: items in a group (top level) or under one parent. */
  private siblings(exec: Executor, where: { groupId: string; parentItemId: string | null }) {
    return exec
      .select({ id: items.id, position: items.position })
      .from(items)
      .where(
        and(
          eq(items.groupId, where.groupId),
          where.parentItemId ? eq(items.parentItemId, where.parentItemId) : isNull(items.parentItemId),
          itemIsLive(),
        ),
      )
      .orderBy(asc(items.position));
  }

  private async nextSerial(exec: Executor, boardId: string): Promise<number> {
    const [row] = await exec
      .select({ next: sql<number>`coalesce(max(${items.serial}), 0) + 1` })
      .from(items)
      .where(eq(items.boardId, boardId));
    return Number(row?.next ?? 1);
  }

  /** Creates the default subitem columns when a board has none yet; true when it did. */
  private async ensureSubitemColumns(exec: Executor, boardId: string): Promise<boolean> {
    const [existing] = await exec
      .select({ n: count() })
      .from(columns)
      .where(and(eq(columns.boardId, boardId), eq(columns.scope, 'subitems')));
    if (Number(existing?.n ?? 0) > 0) return false;
    await exec.insert(columns).values(
      DEFAULT_SUBITEM_COLUMNS.map((spec, index) => ({
        boardId,
        type: spec.type,
        scope: 'subitems' as const,
        title: spec.title,
        settings: defaultSettingsFor(spec.type),
        position: index + 1,
      })),
    );
    return true;
  }

  /**
   * Positions `item` in `targetGroupId` after `afterItemId` (null = first,
   * undefined = append) and carries subitems along on a group change.
   */
  private async place(
    exec: Executor,
    auth: AuthContext,
    item: ItemRow,
    targetGroupId: string,
    afterItemId: string | null | undefined,
  ): Promise<void> {
    const ordered = await this.siblings(exec, { groupId: targetGroupId, parentItemId: item.parentItemId });
    if (afterItemId && !ordered.some((i) => i.id === afterItemId)) {
      throw new NotFoundException('afterItemId is not among the target siblings');
    }
    const after = afterItemId === undefined ? (ordered.filter((i) => i.id !== item.id).at(-1)?.id ?? null) : afterItemId;
    const { before, after: next } = neighboursFor(ordered, after, item.id);
    const stamp = { updatedAt: new Date(), updatedByUserId: auth.userId, version: bumpVersion() };

    if (needsRebalance(before, next)) {
      const ids = ordered.map((r) => r.id).filter((id) => id !== item.id);
      ids.splice(after === null ? 0 : ids.indexOf(after) + 1, 0, item.id);
      const positions = rebalanced(ids.length);
      for (const [index, id] of ids.entries()) {
        await exec.update(items).set({ position: positions[index] }).where(eq(items.id, id));
      }
      await exec.update(items).set({ groupId: targetGroupId, ...stamp }).where(eq(items.id, item.id));
    } else {
      await exec
        .update(items)
        .set({ groupId: targetGroupId, position: positionBetween(before, next), ...stamp })
        .where(eq(items.id, item.id));
    }
    if (targetGroupId !== item.groupId && !item.parentItemId) {
      await exec.update(items).set({ groupId: targetGroupId }).where(eq(items.parentItemId, item.id));
    }
  }

  private async archiveRows(exec: Executor, auth: AuthContext, rows: ItemRow[], mode: 'archive' | 'trash'): Promise<void> {
    if (rows.length === 0) return;
    const ids = rows.map((r) => r.id);
    const parents = rows.filter((r) => !r.parentItemId).map((r) => r.id);
    const now = new Date();
    const patch = mode === 'archive' ? { archivedAt: now } : { trashedAt: now };
    await exec.update(items).set({ ...patch, version: bumpVersion() }).where(inArray(items.id, ids));
    if (parents.length) {
      // Subitems follow their parent; ones already in the same state stay put.
      await exec
        .update(items)
        .set({ ...patch, version: bumpVersion() })
        .where(and(inArray(items.parentItemId, parents), isNull(mode === 'archive' ? items.archivedAt : items.trashedAt)));
    }
    await exec.insert(activityLog).values(
      rows.map((r) => ({
        boardId: r.boardId,
        itemId: r.id,
        actorUserId: auth.userId,
        event: (mode === 'archive' ? 'item_archived' : 'item_trashed') as 'item_archived' | 'item_trashed',
        payload: { name: r.name, groupId: r.groupId, parentItemId: r.parentItemId },
      })),
    );
  }

  private async restoreRows(exec: Executor, auth: AuthContext, rows: ItemRow[]): Promise<void> {
    if (rows.length === 0) return;
    const ids = rows.map((r) => r.id);
    const parents = rows.filter((r) => !r.parentItemId).map((r) => r.id);
    const patch = { archivedAt: null, trashedAt: null, updatedAt: new Date(), updatedByUserId: auth.userId, version: bumpVersion() };
    await exec.update(items).set(patch).where(inArray(items.id, ids));
    if (parents.length) await exec.update(items).set(patch).where(inArray(items.parentItemId, parents));
    await exec.insert(activityLog).values(
      rows.map((r) => ({
        boardId: r.boardId,
        itemId: r.id,
        actorUserId: auth.userId,
        event: 'item_restored' as const,
        payload: { name: r.name, from: r.trashedAt ? 'trash' : 'archive' },
      })),
    );
  }

  /** Copies one item (and its subitems) right after the source; returns the copy's id. */
  private async duplicateRow(exec: Executor, auth: AuthContext, item: ItemRow): Promise<string> {
    const ordered = await this.siblings(exec, { groupId: item.groupId, parentItemId: item.parentItemId });
    const { before, after } = neighboursFor(ordered, item.id);
    const [copy] = await exec
      .insert(items)
      .values({
        boardId: item.boardId,
        groupId: item.groupId,
        parentItemId: item.parentItemId,
        name: `${item.name} (copy)`,
        position: positionBetween(before, after),
        serial: await this.nextSerial(exec, item.boardId),
        createdByUserId: auth.userId,
        updatedByUserId: auth.userId,
      })
      .returning({ id: items.id });

    await this.copyValues(exec, auth, item.id, copy.id);
    if (!item.parentItemId) await copyItemConnections(exec, auth.accountId, auth.userId, item.boardId, item.id, copy.id);

    if (!item.parentItemId) {
      const subRows = await exec
        .select()
        .from(items)
        .where(and(eq(items.parentItemId, item.id), itemIsLive()))
        .orderBy(asc(items.position));
      for (const sub of subRows) {
        const [subCopy] = await exec
          .insert(items)
          .values({
            boardId: item.boardId,
            groupId: item.groupId,
            parentItemId: copy.id,
            name: sub.name,
            position: sub.position,
            serial: await this.nextSerial(exec, item.boardId),
            createdByUserId: auth.userId,
            updatedByUserId: auth.userId,
          })
          .returning({ id: items.id });
        await this.copyValues(exec, auth, sub.id, subCopy.id);
      }
    }

    await exec.insert(activityLog).values({
      boardId: item.boardId,
      itemId: copy.id,
      actorUserId: auth.userId,
      event: 'item_duplicated',
      payload: { sourceItemId: item.id, name: item.name },
    });
    return copy.id;
  }

  /** Copies cell values except Files cells, whose file rows belong to the source item. */
  private async copyValues(exec: Executor, auth: AuthContext, fromItemId: string, toItemId: string): Promise<void> {
    const rows = await exec
      .select({ columnId: columnValues.columnId, value: columnValues.value, type: columns.type })
      .from(columnValues)
      .innerJoin(columns, eq(columnValues.columnId, columns.id))
      .where(eq(columnValues.itemId, fromItemId));
    // Approval requests are not duplicated: the copy starts not started.
    const copyable = rows.filter((r) => r.type !== 'files' && r.type !== 'approval');
    if (copyable.length) {
      await exec.insert(columnValues).values(
        copyable.map((v) => ({ itemId: toItemId, columnId: v.columnId, value: v.value, updatedByUserId: auth.userId })),
      );
    }
  }

  /**
   * Writes one cell. The item row is updated (version bumped, and guarded by
   * `expectedVersion` when given) before the value is read, so concurrent
   * writers to the same item serialize on its row lock and `previous` is
   * always the value this write replaced.
   */
  private async writeCell(
    exec: Executor,
    auth: AuthContext,
    item: ItemRow,
    column: typeof columns.$inferSelect,
    raw: unknown,
    expectedVersion?: number,
    mode?: TransitionMode,
    /** False for writes that are themselves part of a strict dependency cascade. */
    cascade = true,
  ): Promise<{
    previous: Record<string, unknown> | null;
    value: Record<string, unknown> | null;
    updatedAt: Date;
    version: number;
    /** Events for other items this write changed; record them after every row write. */
    effects: EventInput[];
  }> {
    const normalized = normalizeColumnValue(column.type, (column.settings ?? {}) as ColumnSettings, raw);
    const linkCell = LINK_COLUMN_TYPES.has(column.type);
    if (cascade) await this.dependencies.assertDateAllowed(exec, item, column, normalized);
    const teamIds = assignedTeamIds(column.type, normalized);
    if (teamIds.length) {
      const found = await exec
        .select({ id: teams.id })
        .from(teams)
        .where(and(eq(teams.accountId, auth.accountId), inArray(teams.id, teamIds)));
      if (found.length !== teamIds.length) throw new BadRequestException('People cells may only reference teams of this account');
    }
    if (column.type === 'files' && normalized) {
      const ids = normalized.fileIds as string[];
      const owned = await exec
        .select({ id: files.id })
        .from(files)
        .where(and(inArray(files.id, ids), eq(files.itemId, item.id)));
      if (owned.length !== ids.length) throw new BadRequestException('Files cells may only reference files uploaded to this item');
    }

    const updatedAt = new Date();
    const [stamped] = await exec
      .update(items)
      .set({ updatedAt, updatedByUserId: auth.userId, version: bumpVersion() })
      .where(itemVersionGuard(item.id, expectedVersion))
      .returning({ version: items.version });
    if (!stamped) throw new StaleVersionError(item.id);
    // Columns locked by a pending approval refuse edits (409 approval_locked).
    await assertColumnUnlocked(exec, item, column.id);

    if (linkCell) {
      // Connect/dependency cells are item links, not stored cells.
      const link = await this.links.writeLinkCell(exec, auth, item, column, normalized);
      if (JSON.stringify(link.previous) !== JSON.stringify(link.value)) {
        await exec.insert(activityLog).values({
          boardId: item.boardId,
          itemId: item.id,
          actorUserId: auth.userId,
          event: 'column_value_changed',
          payload: { columnId: column.id, columnTitle: column.title, from: link.previous, to: link.value },
        });
      }
      return { previous: link.previous, value: link.value, updatedAt, version: stamped.version, effects: link.events };
    }

    const [previous] = await exec
      .select({ value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.itemId, item.id), eq(columnValues.columnId, column.id)))
      .limit(1);

    if (normalized === null) {
      await exec.delete(columnValues).where(and(eq(columnValues.itemId, item.id), eq(columnValues.columnId, column.id)));
    } else {
      await exec
        .insert(columnValues)
        .values({ itemId: item.id, columnId: column.id, value: normalized, updatedByUserId: auth.userId })
        .onConflictDoUpdate({
          target: [columnValues.itemId, columnValues.columnId],
          set: { value: normalized, updatedByUserId: auth.userId, updatedAt: new Date() },
        });
    }
    // Workflow enforcement, status history, item-type and sprint rules.
    await this.agile.onCellWritten(exec, auth, {
      item,
      column,
      previous: (previous?.value ?? null) as Record<string, unknown> | null,
      value: normalized,
      mode,
    });
    await exec.insert(activityLog).values({
      boardId: item.boardId,
      itemId: item.id,
      actorUserId: auth.userId,
      event: 'column_value_changed',
      payload: { columnId: column.id, columnTitle: column.title, from: previous?.value ?? null, to: normalized },
    });
    const before = (previous?.value ?? null) as Record<string, unknown> | null;
    return {
      previous: before,
      value: normalized,
      updatedAt,
      version: stamped.version,
      effects: cascade ? await this.dependencies.afterDateWrite(exec, auth, item, column, before, normalized) : [],
    };
  }

  /** Keeps `boards.updatedAt` meaningful — it orders the board lists. */
  private async touchBoard(boardId: string): Promise<void> {
    await this.db.update(boards).set({ updatedAt: new Date() }).where(eq(boards.id, boardId));
  }

  /** User ids of the members of `teamIds` (teams of the caller's account). */
  private async teamMemberIds(exec: Executor, auth: AuthContext, teamIds: string[]): Promise<string[]> {
    if (teamIds.length === 0) return [];
    const rows = await exec
      .select({ userId: teamMembers.userId })
      .from(teamMembers)
      .innerJoin(teams, eq(teams.id, teamMembers.teamId))
      .where(and(inArray(teamMembers.teamId, teamIds), eq(teams.accountId, auth.accountId)));
    return [...new Set(rows.map((r) => r.userId))];
  }

  /** Notifies people newly added to a people cell (never the actor themselves), in the write's transaction. */
  private async notifyNewAssignees(
    exec: Executor,
    auth: AuthContext,
    ctx: {
      boardId: string;
      itemId: string;
      itemName: string;
      columnType: string;
      previous: Record<string, unknown> | null;
      next: Record<string, unknown> | null;
    },
  ): Promise<void> {
    // People newly assigned directly, plus members of newly assigned teams —
    // minus anyone who was already assigned either way. One notification each.
    const wasTeams = new Set(assignedTeamIds(ctx.columnType, ctx.previous));
    const newTeams = assignedTeamIds(ctx.columnType, ctx.next).filter((id) => !wasTeams.has(id));
    const [previousViaTeams, nextViaTeams] = await Promise.all([
      this.teamMemberIds(exec, auth, [...wasTeams]),
      this.teamMemberIds(exec, auth, newTeams),
    ]);
    const was = new Set([...assignedUserIds(ctx.columnType, ctx.previous), ...previousViaTeams]);
    const added = [...new Set([...assignedUserIds(ctx.columnType, ctx.next), ...nextViaTeams])].filter(
      (id) => !was.has(id) && id !== auth.userId,
    );
    if (added.length === 0) return;

    const members = await exec
      .select({ userId: accountMembers.userId })
      .from(accountMembers)
      .where(
        and(
          eq(accountMembers.accountId, auth.accountId),
          eq(accountMembers.status, 'active'),
          inArray(accountMembers.userId, added),
        ),
      );
    if (members.length === 0) return;

    const [board] = await exec.select({ name: boards.name }).from(boards).where(eq(boards.id, ctx.boardId)).limit(1);
    await this.notifier.dispatch(
      members.map((m) => ({
        accountId: auth.accountId,
        userId: m.userId,
        type: 'assigned' as const,
        actorUserId: auth.userId,
        payload: { boardId: ctx.boardId, boardName: board?.name ?? '', itemId: ctx.itemId, itemName: ctx.itemName },
      })),
      { tx: exec },
    );
  }
}

function pair(n: { before: number | null; after: number | null }): [number | null, number | null] {
  return [n.before, n.after];
}
