import { BadRequestException, ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, asc, eq, inArray, ne, or, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { boardIsLive, itemIsLive } from '../../db/live';
import { boards, columns, itemLinks, items } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService, type ItemRow } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import type { EventInput } from '../events/event-types';
import { bumpVersion } from '../boards/concurrency';
import { DependenciesService } from './dependencies.service';
import { RelationsService, type ChildProgress, type StatusSummary } from './relations.service';

type ColumnRow = typeof columns.$inferSelect;
type LinkKind = (typeof itemLinks.$inferSelect)['kind'];

/** Link types as seen from one item. */
export const LINK_TYPES = [
  'blocks',
  'is_blocked_by',
  'relates_to',
  'duplicates',
  'is_duplicated_by',
  'clones',
  'is_cloned_by',
  /** The other item is this item's parent. */
  'parent',
  /** The other item is this item's child. */
  'child',
] as const;
export type LinkType = (typeof LINK_TYPES)[number];

/** Longest parent → child chain, counting both ends (Epic → Story → Task … ). */
export const MAX_HIERARCHY_DEPTH = 5;

/** Stored orientation of a link type created from `thisId`. */
export function canonicalLink(type: LinkType, thisId: string, otherId: string): { kind: LinkKind; sourceItemId: string; targetItemId: string } {
  switch (type) {
    case 'blocks':
      return { kind: 'blocks', sourceItemId: thisId, targetItemId: otherId };
    case 'is_blocked_by':
      return { kind: 'blocks', sourceItemId: otherId, targetItemId: thisId };
    case 'relates_to':
      return { kind: 'relates_to', sourceItemId: thisId, targetItemId: otherId };
    case 'duplicates':
      return { kind: 'duplicates', sourceItemId: thisId, targetItemId: otherId };
    case 'is_duplicated_by':
      return { kind: 'duplicates', sourceItemId: otherId, targetItemId: thisId };
    case 'clones':
      return { kind: 'clones', sourceItemId: thisId, targetItemId: otherId };
    case 'is_cloned_by':
      return { kind: 'clones', sourceItemId: otherId, targetItemId: thisId };
    case 'child':
      return { kind: 'parent', sourceItemId: thisId, targetItemId: otherId };
    case 'parent':
      return { kind: 'parent', sourceItemId: otherId, targetItemId: thisId };
  }
}

/** How a stored link reads from one of its ends. */
export function linkTypeFor(kind: LinkKind, thisIsSource: boolean): string {
  switch (kind) {
    case 'blocks':
      return thisIsSource ? 'blocks' : 'is_blocked_by';
    case 'relates_to':
      return 'relates_to';
    case 'duplicates':
      return thisIsSource ? 'duplicates' : 'is_duplicated_by';
    case 'clones':
      return thisIsSource ? 'clones' : 'is_cloned_by';
    case 'parent':
      return thisIsSource ? 'child' : 'parent';
    case 'connect':
      return thisIsSource ? 'connects_to' : 'connected_from';
  }
}

export interface LinkedItemSummary {
  id: string;
  name: string;
  boardId: string;
  boardName: string;
  status: StatusSummary | null;
}

export type LinkPayload =
  | { id: string; type: string; columnId: string | null; createdAt: string; restricted: false; item: LinkedItemSummary }
  | { id: string; type: string; columnId: string | null; createdAt: string; restricted: true };

export interface ItemLinksPayload {
  itemId: string;
  links: LinkPayload[];
  childProgress: ChildProgress | null;
}

function settingsOf(column: { settings: unknown }): Record<string, unknown> {
  const s = column.settings;
  return typeof s === 'object' && s !== null ? (s as Record<string, unknown>) : {};
}

function rowsOf<T>(result: unknown): T[] {
  const r = result as { rows?: T[] } | T[];
  return Array.isArray(r) ? r : (r.rows ?? []);
}

interface LinkCellWrite {
  previous: Record<string, unknown> | null;
  value: Record<string, unknown> | null;
  /** Events for other items (paired connect cells, links, strict shifts); record after all row writes. */
  events: EventInput[];
}

/**
 * Typed links between items (same or different boards of one account), and
 * the cells backed by them: the Dependency column (same-board `blocks`
 * links) and the Connect boards column (`connect` links with a column id,
 * two-way when a paired column on the other board exists).
 */
@Injectable()
export class LinksService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly ctx: BoardContextService,
    private readonly relations: RelationsService,
    private readonly dependencies: DependenciesService,
  ) {}

  // ------------------------------------------------------------------ API

  async list(auth: AuthContext, itemId: string, options: { includeConnect?: boolean } = {}): Promise<ItemLinksPayload> {
    await this.ctx.visibleItem(auth, itemId);
    const rows = await this.db
      .select()
      .from(itemLinks)
      .where(
        and(
          or(eq(itemLinks.sourceItemId, itemId), eq(itemLinks.targetItemId, itemId)),
          options.includeConnect ? undefined : ne(itemLinks.kind, 'connect'),
        ),
      )
      .orderBy(asc(itemLinks.createdAt), asc(itemLinks.id));

    const otherIds = [...new Set(rows.map((r) => (r.sourceItemId === itemId ? r.targetItemId : r.sourceItemId)))];
    const others = otherIds.length
      ? await this.db
          .select({
            id: items.id,
            name: items.name,
            boardId: items.boardId,
            boardName: boards.name,
            visible: this.relations.visibleExpr(auth),
          })
          .from(items)
          .innerJoin(boards, eq(items.boardId, boards.id))
          .where(and(inArray(items.id, otherIds), eq(boards.accountId, auth.accountId), itemIsLive(), boardIsLive()))
      : [];
    const byId = new Map(others.map((o) => [o.id, o] as const));
    const visibleIds = others.filter((o) => isTrue(o.visible)).map((o) => o.id);
    const [statuses, progress] = await Promise.all([
      this.relations.statusSummaries(this.db, visibleIds),
      this.relations.childProgress(this.db, [itemId]),
    ]);

    const links: LinkPayload[] = [];
    for (const r of rows) {
      const otherId = r.sourceItemId === itemId ? r.targetItemId : r.sourceItemId;
      const other = byId.get(otherId);
      if (!other) continue; // archived, trashed or deleted on the other side
      const base = {
        id: r.id,
        type: linkTypeFor(r.kind, r.sourceItemId === itemId),
        columnId: r.columnId,
        createdAt: r.createdAt.toISOString(),
      };
      if (!isTrue(other.visible)) {
        links.push({ ...base, restricted: true });
        continue;
      }
      links.push({
        ...base,
        restricted: false,
        item: { id: other.id, name: other.name, boardId: other.boardId, boardName: other.boardName, status: statuses.get(other.id) ?? null },
      });
    }
    return { itemId, links, childProgress: progress.get(itemId) ?? null };
  }

  async add(auth: AuthContext, itemId: string, dto: { type: LinkType; itemId: string }): Promise<ItemLinksPayload> {
    const item = await this.ctx.writableItem(auth, itemId);
    if (dto.itemId === itemId) throw new BadRequestException('An item cannot be linked to itself');
    const other = await this.ctx.visibleItem(auth, dto.itemId);
    const link = canonicalLink(dto.type, itemId, other.id);

    await this.events.transaction(async (tx) => {
      // Serialise link writes touching either item (and their cycle checks).
      await tx.execute(sql`select id from ${items} where id in (${item.id}, ${other.id}) order by id for update`);
      const existing = await tx
        .select({ id: itemLinks.id })
        .from(itemLinks)
        .where(
          and(
            sql`${itemLinks.columnId} is null`,
            eq(itemLinks.kind, link.kind),
            link.kind === 'relates_to'
              ? or(
                  and(eq(itemLinks.sourceItemId, link.sourceItemId), eq(itemLinks.targetItemId, link.targetItemId)),
                  and(eq(itemLinks.sourceItemId, link.targetItemId), eq(itemLinks.targetItemId, link.sourceItemId)),
                )
              : and(eq(itemLinks.sourceItemId, link.sourceItemId), eq(itemLinks.targetItemId, link.targetItemId)),
          ),
        )
        .limit(1);
      if (existing.length) throw linkError(ConflictException, 'link_duplicate', 'These items are already linked that way');

      if (link.kind === 'blocks') await this.assertNoBlockCycle(tx, link.sourceItemId, link.targetItemId);
      if (link.kind === 'parent') await this.assertHierarchy(tx, link.sourceItemId, link.targetItemId);

      const [row] = await tx
        .insert(itemLinks)
        .values({ accountId: auth.accountId, ...link, createdByUserId: auth.userId })
        .returning();
      const events: EventInput[] = [];
      if (link.kind === 'blocks') {
        const rows = new Map([
          [item.id, item],
          [other.id, other],
        ]);
        events.push(...(await this.blocksChanged(tx, auth, rows.get(link.sourceItemId)!, rows.get(link.targetItemId)!, true)));
      }
      events.push(...this.linkEvents('item.link_added', row, item, other));
      await this.events.recordAll(tx, auth, events);
    });
    return this.list(auth, itemId);
  }

  async remove(auth: AuthContext, linkId: string): Promise<{ ok: true }> {
    const [row] = await this.db
      .select({ link: itemLinks })
      .from(itemLinks)
      .where(and(eq(itemLinks.id, linkId), eq(itemLinks.accountId, auth.accountId)))
      .limit(1);
    if (!row) throw new NotFoundException('Link not found');
    const link = row.link;
    if (link.kind === 'connect') throw new BadRequestException('Connect-boards links are edited through their column');

    // Either end will do, as long as the caller may edit it.
    let anchor: ItemRow | null = null;
    for (const id of [link.sourceItemId, link.targetItemId]) {
      try {
        anchor = await this.ctx.writableItem(auth, id, { includeInactive: true });
        break;
      } catch {
        // try the other end
      }
    }
    if (!anchor) throw new NotFoundException('Link not found');
    const ends = await this.db
      .select({ id: items.id, boardId: items.boardId, parentItemId: items.parentItemId })
      .from(items)
      .where(inArray(items.id, [link.sourceItemId, link.targetItemId]));
    const source = ends.find((e) => e.id === link.sourceItemId)!;
    const target = ends.find((e) => e.id === link.targetItemId)!;

    await this.events.transaction(async (tx) => {
      const deleted = await tx.delete(itemLinks).where(eq(itemLinks.id, linkId)).returning();
      if (deleted.length === 0) return;
      const events: EventInput[] = [];
      if (link.kind === 'blocks') events.push(...(await this.blocksChanged(tx, auth, source, target, false)));
      events.push(...this.linkEvents('item.link_removed', link, source, target));
      await this.events.recordAll(tx, auth, events);
    });
    return { ok: true };
  }

  /** dependent → blockers for the given items (any board); for agile reports and scheduling. */
  async blockersOf(exec: Executor, itemIds: string[]): Promise<Map<string, string[]>> {
    const out = new Map<string, string[]>();
    if (itemIds.length === 0) return out;
    const rows = await exec
      .select({ source: itemLinks.sourceItemId, target: itemLinks.targetItemId })
      .from(itemLinks)
      .where(and(eq(itemLinks.kind, 'blocks'), inArray(itemLinks.targetItemId, itemIds)));
    for (const r of rows) out.set(r.target, [...(out.get(r.target) ?? []), r.source]);
    return out;
  }

  // ----------------------------------------------------------- link cells

  /** The ids a connect/dependency cell holds (all linked items, any visibility or state). */
  async readLinkCell(exec: Executor, itemId: string, column: ColumnRow): Promise<string[]> {
    if (column.type === 'dependency') {
      const rows = await exec
        .select({ id: itemLinks.sourceItemId })
        .from(itemLinks)
        .innerJoin(items, eq(items.id, itemLinks.sourceItemId))
        .where(and(eq(itemLinks.kind, 'blocks'), eq(itemLinks.targetItemId, itemId), eq(items.boardId, column.boardId)))
        .orderBy(asc(itemLinks.createdAt), asc(itemLinks.id));
      return rows.map((r) => r.id);
    }
    const paired = settingsOf(column).pairedColumnId;
    const rows = await exec
      .select({ source: itemLinks.sourceItemId, target: itemLinks.targetItemId, columnId: itemLinks.columnId })
      .from(itemLinks)
      .where(
        or(
          and(eq(itemLinks.columnId, column.id), eq(itemLinks.sourceItemId, itemId)),
          typeof paired === 'string' ? and(eq(itemLinks.columnId, paired), eq(itemLinks.targetItemId, itemId)) : undefined,
        ),
      )
      .orderBy(asc(itemLinks.createdAt), asc(itemLinks.id));
    const ids: string[] = [];
    for (const r of rows) {
      const other = r.columnId === column.id && r.source === itemId ? r.target : r.source;
      if (!ids.includes(other)) ids.push(other);
    }
    return ids;
  }

  /**
   * Replaces the cell's links with `next.itemIds`. Links the writer cannot
   * see (restricted boards, archived items) are kept untouched; only newly
   * added ids are validated, so an undo can restore a previous value.
   */
  async writeLinkCell(
    exec: Executor,
    auth: AuthContext,
    item: ItemRow,
    column: ColumnRow,
    next: Record<string, unknown> | null,
  ): Promise<LinkCellWrite> {
    if (item.parentItemId) throw new BadRequestException('Link columns belong to top-level items');
    const wanted = (next?.itemIds as string[] | undefined) ?? [];
    const existing = await this.readLinkCell(exec, item.id, column);
    const existingInfo = await this.itemInfo(exec, auth, existing);
    const editable = (id: string) => {
      const info = existingInfo.get(id);
      return !!info && info.live && info.visible;
    };
    const kept = existing.filter((id) => !editable(id));
    const toRemove = existing.filter((id) => editable(id) && !wanted.includes(id));
    const toAdd = wanted.filter((id) => !existing.includes(id));
    if (wanted.includes(item.id)) throw new BadRequestException('An item cannot be linked to itself');

    const events: EventInput[] = [];
    if (column.type === 'dependency') {
      await this.validateDependencyTargets(exec, auth, item, toAdd);
      for (const id of toRemove) {
        const removed = await exec
          .delete(itemLinks)
          .where(and(eq(itemLinks.kind, 'blocks'), eq(itemLinks.sourceItemId, id), eq(itemLinks.targetItemId, item.id)))
          .returning();
        for (const r of removed) events.push(...this.linkEvents('item.link_removed', r, { id, boardId: item.boardId }, item));
      }
      for (const id of toAdd) {
        await this.assertNoBlockCycle(exec, id, item.id);
        const [row] = await exec
          .insert(itemLinks)
          .values({ accountId: auth.accountId, kind: 'blocks', sourceItemId: id, targetItemId: item.id, createdByUserId: auth.userId, createdAt: sql`clock_timestamp()` })
          .onConflictDoNothing()
          .returning();
        if (row) events.push(...this.linkEvents('item.link_added', row, { id, boardId: item.boardId }, item));
      }
      if (toAdd.length) events.push(...(await this.dependencies.enforceDependent(exec, auth, item.boardId, item.id)));
    } else {
      const settings = settingsOf(column);
      const paired = typeof settings.pairedColumnId === 'string' ? settings.pairedColumnId : null;
      const targets = await this.validateConnectTargets(exec, auth, item, column, toAdd);
      if (settings.allowMultiple === false && kept.length + wanted.length > 1) {
        throw new BadRequestException('This column links a single item');
      }
      const touched = new Map<string, { id: string; boardId: string }>();
      for (const id of toRemove) {
        const removed = await exec
          .delete(itemLinks)
          .where(
            or(
              and(eq(itemLinks.columnId, column.id), eq(itemLinks.sourceItemId, item.id), eq(itemLinks.targetItemId, id)),
              paired ? and(eq(itemLinks.columnId, paired), eq(itemLinks.sourceItemId, id), eq(itemLinks.targetItemId, item.id)) : undefined,
            ),
          )
          .returning();
        const info = existingInfo.get(id)!;
        touched.set(id, { id, boardId: info.boardId });
        for (const r of removed) {
          const [s, t] = r.sourceItemId === item.id ? [item, { id, boardId: info.boardId }] : [{ id, boardId: info.boardId }, item];
          events.push(...this.linkEvents('item.link_removed', r, s, t));
        }
      }
      for (const target of targets) {
        const [row] = await exec
          .insert(itemLinks)
          .values({
            accountId: auth.accountId,
            kind: 'connect',
            sourceItemId: item.id,
            targetItemId: target.id,
            columnId: column.id,
            createdByUserId: auth.userId,
            // Distinct timestamps within the transaction keep the cell's order.
            createdAt: sql`clock_timestamp()`,
          })
          .onConflictDoNothing()
          .returning();
        touched.set(target.id, target);
        if (row) events.push(...this.linkEvents('item.link_added', row, item, target));
      }
      // Two-way: the other items' paired cells changed too.
      if (paired && touched.size) {
        const [pairedColumn] = await exec.select().from(columns).where(eq(columns.id, paired)).limit(1);
        if (pairedColumn) events.push(...(await this.pairedCellEvents(exec, auth, [...touched.values()], pairedColumn)));
      }
    }

    const after = await this.readLinkCell(exec, item.id, column);
    return {
      previous: existing.length ? { itemIds: existing } : null,
      value: after.length ? { itemIds: after } : null,
      events,
    };
  }

  // ------------------------------------------------------------- helpers

  private async itemInfo(
    exec: Executor,
    auth: AuthContext,
    ids: string[],
  ): Promise<Map<string, { id: string; boardId: string; parentItemId: string | null; live: boolean; visible: boolean }>> {
    const out = new Map<string, { id: string; boardId: string; parentItemId: string | null; live: boolean; visible: boolean }>();
    if (ids.length === 0) return out;
    const rows = await exec
      .select({
        id: items.id,
        boardId: items.boardId,
        parentItemId: items.parentItemId,
        live: sql<boolean>`(${items.archivedAt} is null and ${items.trashedAt} is null and ${boards.archivedAt} is null and ${boards.trashedAt} is null)`,
        visible: this.relations.visibleExpr(auth),
      })
      .from(items)
      .innerJoin(boards, eq(items.boardId, boards.id))
      .where(and(inArray(items.id, ids), eq(boards.accountId, auth.accountId)));
    for (const r of rows) out.set(r.id, { ...r, live: isTrue(r.live), visible: isTrue(r.visible) });
    return out;
  }

  private async validateDependencyTargets(exec: Executor, auth: AuthContext, item: ItemRow, ids: string[]): Promise<void> {
    if (ids.length === 0) return;
    const info = await this.itemInfo(exec, auth, ids);
    for (const id of ids) {
      const target = info.get(id);
      if (!target || !target.live || target.boardId !== item.boardId || target.parentItemId) {
        throw new BadRequestException(`Item ${id} is not a live item on this board`);
      }
    }
  }

  private async validateConnectTargets(
    exec: Executor,
    auth: AuthContext,
    item: ItemRow,
    column: ColumnRow,
    ids: string[],
  ): Promise<Array<{ id: string; boardId: string }>> {
    if (ids.length === 0) return [];
    const boardIds = (settingsOf(column).boardIds as string[] | undefined) ?? [];
    if (boardIds.length === 0) throw new BadRequestException('Choose the boards this column connects to first');
    const info = await this.itemInfo(exec, auth, ids);
    return ids.map((id) => {
      const target = info.get(id);
      if (!target || !target.live || !target.visible) throw new BadRequestException(`Item ${id} was not found`);
      if (!boardIds.includes(target.boardId)) throw new BadRequestException(`Item ${id} is not on a board this column connects to`);
      if (target.parentItemId) throw new BadRequestException('Subitems cannot be connected');
      return { id: target.id, boardId: target.boardId };
    });
  }

  /** Refuses `blocker → dependent` when the dependent already (transitively) blocks the blocker. */
  private async assertNoBlockCycle(exec: Executor, blockerId: string, dependentId: string): Promise<void> {
    if (blockerId === dependentId) throw new BadRequestException('An item cannot block itself');
    const rows = await exec.execute(sql`
      with recursive downstream(id) as (
        select target_item_id from ${itemLinks} where kind = 'blocks' and source_item_id = ${dependentId}
        union
        select l.target_item_id from ${itemLinks} l join downstream d on l.source_item_id = d.id where l.kind = 'blocks'
      )
      select 1 as hit from downstream where id = ${blockerId} limit 1`);
    if (rowsOf(rows).length) {
      throw linkError(BadRequestException, 'link_cycle', 'That dependency would create a cycle: the item already (indirectly) blocks its blocker');
    }
  }

  /** One parent per item, no cycles, at most MAX_HIERARCHY_DEPTH levels. */
  private async assertHierarchy(exec: Executor, parentId: string, childId: string): Promise<void> {
    const [hasParent] = await exec
      .select({ id: itemLinks.id })
      .from(itemLinks)
      .where(and(eq(itemLinks.kind, 'parent'), eq(itemLinks.targetItemId, childId)))
      .limit(1);
    if (hasParent) throw linkError(ConflictException, 'link_has_parent', 'That item already has a parent; remove it first');

    const up = rowsOf<{ id: string }>(
      await exec.execute(sql`
        with recursive ancestors(id, depth) as (
          select ${parentId}::uuid, 1
          union all
          select l.source_item_id, a.depth + 1 from ${itemLinks} l join ancestors a on l.target_item_id = a.id
          where l.kind = 'parent' and a.depth < 50
        )
        select id from ancestors`),
    );
    if (up.some((r) => r.id === childId)) {
      throw linkError(BadRequestException, 'link_cycle', 'That would create a cycle: the item is already an ancestor of its new parent');
    }
    const [down] = rowsOf<{ height: number }>(
      await exec.execute(sql`
        with recursive descendants(id, depth) as (
          select ${childId}::uuid, 1
          union all
          select l.target_item_id, d.depth + 1 from ${itemLinks} l join descendants d on l.source_item_id = d.id
          where l.kind = 'parent' and d.depth < 50
        )
        select max(depth)::int as height from descendants`),
    );
    if (up.length + Number(down?.height ?? 1) > MAX_HIERARCHY_DEPTH) {
      throw linkError(BadRequestException, 'link_max_depth', `A hierarchy may be at most ${MAX_HIERARCHY_DEPTH} levels deep`, { maxDepth: MAX_HIERARCHY_DEPTH });
    }
  }

  /** A blocks link between two items changed: their board's dependency cells and strict scheduling. */
  private async blocksChanged(
    exec: Executor,
    auth: AuthContext,
    blocker: { id: string; boardId: string },
    dependent: { id: string; boardId: string },
    added: boolean,
  ): Promise<EventInput[]> {
    if (blocker.boardId !== dependent.boardId) return [];
    const depColumns = await exec
      .select()
      .from(columns)
      .where(and(eq(columns.boardId, dependent.boardId), eq(columns.type, 'dependency')));
    if (depColumns.length === 0) return [];
    const events: EventInput[] = [];
    const [stamped] = await exec
      .update(items)
      .set({ updatedAt: new Date(), updatedByUserId: auth.userId, version: bumpVersion() })
      .where(eq(items.id, dependent.id))
      .returning({ version: items.version });
    for (const column of depColumns) {
      const ids = await this.readLinkCell(exec, dependent.id, column);
      const previous = added ? ids.filter((id) => id !== blocker.id) : [...ids, blocker.id];
      events.push({
        type: 'cell.changed',
        boardId: dependent.boardId,
        itemId: dependent.id,
        payload: {
          itemId: dependent.id,
          columnId: column.id,
          columnType: column.type,
          value: ids.length ? { itemIds: ids } : null,
          previous: previous.length ? { itemIds: previous } : null,
          version: stamped?.version ?? 0,
        },
      });
    }
    if (added) events.push(...(await this.dependencies.enforceDependent(exec, auth, dependent.boardId, dependent.id)));
    return events;
  }

  /** cell.changed for the other side of a two-way connection. */
  private async pairedCellEvents(
    exec: Executor,
    auth: AuthContext,
    others: Array<{ id: string; boardId: string }>,
    pairedColumn: ColumnRow,
  ): Promise<EventInput[]> {
    const events: EventInput[] = [];
    for (const other of [...others].sort((a, b) => a.id.localeCompare(b.id))) {
      if (other.boardId !== pairedColumn.boardId) continue;
      const [stamped] = await exec
        .update(items)
        .set({ updatedAt: new Date(), updatedByUserId: auth.userId, version: bumpVersion() })
        .where(eq(items.id, other.id))
        .returning({ version: items.version });
      if (!stamped) continue;
      const ids = await this.readLinkCell(exec, other.id, pairedColumn);
      events.push({
        type: 'cell.changed',
        boardId: other.boardId,
        itemId: other.id,
        payload: {
          itemId: other.id,
          columnId: pairedColumn.id,
          columnType: pairedColumn.type,
          value: ids.length ? { itemIds: ids } : null,
          previous: null,
          version: stamped.version,
        },
      });
    }
    return events;
  }

  private linkEvents(
    type: 'item.link_added' | 'item.link_removed',
    link: typeof itemLinks.$inferSelect,
    a: { id: string; boardId: string },
    b: { id: string; boardId: string },
  ): EventInput[] {
    const source = a.id === link.sourceItemId ? a : b;
    const target = a.id === link.sourceItemId ? b : a;
    const payload = {
      linkId: link.id,
      kind: link.kind,
      sourceItemId: link.sourceItemId,
      targetItemId: link.targetItemId,
      columnId: link.columnId,
    };
    const out: EventInput[] = [{ type, boardId: source.boardId, itemId: source.id, payload }];
    if (target.boardId !== source.boardId) out.push({ type, boardId: target.boardId, itemId: target.id, payload });
    return out;
  }
}

/** Postgres booleans from `sql<boolean>` may arrive as strings through some drivers. */
export function isTrue(v: unknown): boolean {
  return v === true || v === 'true' || v === 't';
}

/** A refused link with a machine-readable `code` (clients localize it; see docs/api/relations.md). */
function linkError(
  Kind: typeof BadRequestException | typeof ConflictException,
  code: 'link_cycle' | 'link_max_depth' | 'link_has_parent' | 'link_duplicate',
  message: string,
  extra: Record<string, unknown> = {},
): BadRequestException | ConflictException {
  const status = Kind === ConflictException ? 409 : 400;
  return new Kind({ statusCode: status, error: status === 409 ? 'Conflict' : 'Bad Request', code, message, ...extra });
}
