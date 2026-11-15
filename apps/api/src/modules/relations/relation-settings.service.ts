import { BadRequestException, Inject, Injectable } from '@nestjs/common';
import { and, asc, eq, inArray } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { boards, columns } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService } from '../access/board-context.service';
import type { EventInput } from '../events/event-types';
import { presentColumn } from '../boards/presenters';
import { positionAtEnd } from '../boards/positioning';
import { compileFormula, findFormulaCycle, prepareFormula, type ResolvedRef } from './formula';
import { DEFAULT_MIRROR_AGGREGATION, MIRROR_AGGREGATIONS, mirrorKindOf, type MirrorKind } from './mirror';

type ColumnRow = typeof columns.$inferSelect;

export const RELATION_COLUMN_TYPES: ReadonlySet<string> = new Set([
  'dependency',
  'connect_boards',
  'mirror',
  'formula',
  'time_tracking',
  'progress',
]);
/** Types that only make sense on top-level items. */
const ITEMS_ONLY = new Set(['dependency', 'connect_boards', 'mirror']);

function settingsOf(column: { settings: unknown }): Record<string, unknown> {
  const s = column.settings;
  return typeof s === 'object' && s !== null ? (s as Record<string, unknown>) : {};
}

/**
 * Database-level validation for relation/computed column settings, run after
 * the pure shape check (`normalizeColumnSettings`) on column create/update:
 * referenced boards and columns exist and are visible, formulas compile
 * (references, functions, types, no cycles across formula columns), mirror
 * targets share a kind. Also maintains two-way connect pairings.
 */
@Injectable()
export class RelationSettingsService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
  ) {}

  /** The settings to store; non-relation types pass through unchanged. */
  async prepare(
    auth: AuthContext,
    boardId: string,
    type: string,
    scope: string,
    settings: Record<string, unknown>,
    columnId?: string,
    /**
     * Solution-pack installs run inside one transaction: `exec` is that
     * transaction, and `trustedBoardIds` are boards it created (the caller
     * already owns them, and they are invisible outside the transaction).
     */
    opts: { exec?: Executor; trustedBoardIds?: ReadonlySet<string> } = {},
  ): Promise<Record<string, unknown>> {
    if (!RELATION_COLUMN_TYPES.has(type)) return settings;
    const db = opts.exec ?? this.db;
    const trusted = opts.trustedBoardIds ?? new Set<string>();
    const visible = async (id: string) => {
      if (!trusted.has(id)) await this.ctx.visibleBoard(auth, id);
    };
    if (ITEMS_ONLY.has(type) && scope !== 'items') {
      throw new BadRequestException(`${type} columns belong to top-level items`);
    }
    const boardColumns = await db
      .select()
      .from(columns)
      .where(eq(columns.boardId, boardId))
      .orderBy(asc(columns.position));
    const sameScope = boardColumns.filter((c) => c.scope === scope);
    const out = { ...settings };

    switch (type) {
      case 'dependency': {
        if (typeof out.dateColumnId === 'string') {
          const date = sameScope.find((c) => c.id === out.dateColumnId);
          if (!date || (date.type !== 'date' && date.type !== 'timeline')) {
            throw new BadRequestException('dateColumnId must be a date or timeline column of this board');
          }
        } else {
          const fallback = sameScope.find((c) => c.type === 'timeline') ?? sameScope.find((c) => c.type === 'date');
          if (fallback) out.dateColumnId = fallback.id;
        }
        return out;
      }

      case 'connect_boards': {
        const boardIds = (out.boardIds as string[]) ?? [];
        for (const id of boardIds) await visible(id);
        if (typeof out.pairedColumnId === 'string') {
          const [paired] = await db.select().from(columns).where(eq(columns.id, out.pairedColumnId)).limit(1);
          const pairedBoards = paired ? ((settingsOf(paired).boardIds as string[] | undefined) ?? []) : [];
          if (
            !paired ||
            paired.type !== 'connect_boards' ||
            paired.id === columnId ||
            !boardIds.includes(paired.boardId) ||
            !pairedBoards.includes(boardId)
          ) {
            throw new BadRequestException(
              'pairedColumnId must be a connect-boards column on a connected board that connects back to this board',
            );
          }
          await this.ctx.writableBoard(auth, paired.boardId);
          delete out.twoWay;
        } else if (out.twoWay === true) {
          if (boardIds.length !== 1 || boardIds[0] === boardId) {
            throw new BadRequestException('A two-way connection needs exactly one connected board other than this one');
          }
          await this.ctx.writableBoard(auth, boardIds[0]);
        }
        return out;
      }

      case 'mirror': {
        const targets = (out.targets as Record<string, string>) ?? {};
        if (typeof out.connectColumnId !== 'string') {
          if (Object.keys(targets).length) throw new BadRequestException('Choose the connect-boards column before mirror targets');
          return out;
        }
        const connect = boardColumns.find((c) => c.id === out.connectColumnId && c.type === 'connect_boards');
        if (!connect) throw new BadRequestException('connectColumnId must be a connect-boards column of this board');
        const connected = (settingsOf(connect).boardIds as string[] | undefined) ?? [];
        const targetIds = Object.values(targets);
        const targetCols = targetIds.length ? await db.select().from(columns).where(inArray(columns.id, targetIds)) : [];
        let kind: MirrorKind | null = null;
        for (const [targetBoardId, targetColumnId] of Object.entries(targets)) {
          if (!connected.includes(targetBoardId)) {
            throw new BadRequestException(`Board ${targetBoardId} is not connected through that column`);
          }
          await visible(targetBoardId);
          const target = targetCols.find((c) => c.id === targetColumnId);
          if (!target || target.boardId !== targetBoardId || target.scope !== 'items') {
            throw new BadRequestException(`Column ${targetColumnId} is not on board ${targetBoardId}`);
          }
          const targetKind = mirrorKindOf(target.type);
          if (!targetKind) throw new BadRequestException(`A ${target.type} column cannot be mirrored`);
          if (kind && kind !== targetKind) {
            throw new BadRequestException('Every mirrored column must be of the same kind (number, status, date, people or text)');
          }
          kind = targetKind;
        }
        if (kind) {
          out.resultKind = kind;
          if (out.aggregation !== undefined && !MIRROR_AGGREGATIONS[kind].includes(out.aggregation as string)) {
            throw new BadRequestException(`aggregation for ${kind} mirrors must be one of ${MIRROR_AGGREGATIONS[kind].join(', ')}`);
          }
          out.aggregation ??= DEFAULT_MIRROR_AGGREGATION[kind];
        } else {
          delete out.resultKind;
        }
        return out;
      }

      case 'formula': {
        const source = String(out.formula ?? '');
        if (!source.trim()) {
          out.resultType = 'any';
          return out;
        }
        const compiled = compileFormula(source, sameScope, { selfId: columnId });
        if (!compiled.ok) throw new BadRequestException(`Formula error: ${compiled.message}`);
        if (columnId) {
          const graph = new Map<string, string[]>();
          for (const c of sameScope) {
            if (c.type !== 'formula' || c.id === columnId) continue;
            const prepared = prepareFormula(String(settingsOf(c).formula ?? ''), sameScope);
            graph.set(
              c.id,
              [...prepared.refs.values()].filter((r): r is ResolvedRef => !('kind' in r)).map((r) => r.columnId),
            );
          }
          graph.set(columnId, compiled.dependencies);
          const cycle = findFormulaCycle(graph, columnId);
          if (cycle) {
            const titles = cycle.map((id) => sameScope.find((c) => c.id === id)?.title ?? id);
            throw new BadRequestException(`Formula error: circular reference (${titles.join(' → ')})`);
          }
        }
        out.formula = compiled.canonical;
        out.resultType = compiled.resultType;
        return out;
      }

      case 'progress': {
        for (const entry of (out.columns as Array<{ columnId: string }>) ?? []) {
          const status = sameScope.find((c) => c.id === entry.columnId);
          if (!status || status.type !== 'status') {
            throw new BadRequestException('Progress columns track status columns of the same board and level');
          }
        }
        return out;
      }

      default:
        return out;
    }
  }

  /**
   * Keeps two-way connect pairings symmetric after a connect column was
   * created or updated (`previous` = its settings before, null on create):
   * creates the reciprocal column for `twoWay`, points the partner back at
   * this column and releases a former partner. Returns the column as stored
   * now and the events for other columns touched.
   */
  async afterSave(
    exec: Executor,
    auth: AuthContext,
    column: ColumnRow,
    previous: Record<string, unknown> | null,
  ): Promise<{ column: ColumnRow; events: EventInput[] }> {
    if (column.type !== 'connect_boards') return { column, events: [] };
    const events: EventInput[] = [];
    let settings = settingsOf(column);
    let current = column;

    if (settings.twoWay === true && typeof settings.pairedColumnId !== 'string') {
      const otherBoardId = (settings.boardIds as string[])[0];
      const [board] = await exec.select({ name: boards.name }).from(boards).where(eq(boards.id, column.boardId)).limit(1);
      const existing = await exec
        .select({ position: columns.position })
        .from(columns)
        .where(and(eq(columns.boardId, otherBoardId), eq(columns.scope, 'items')));
      const [partner] = await exec
        .insert(columns)
        .values({
          boardId: otherBoardId,
          type: 'connect_boards',
          scope: 'items',
          title: (board?.name ?? 'Connected items').slice(0, 120),
          settings: { boardIds: [column.boardId], pairedColumnId: column.id },
          position: positionAtEnd(existing.map((c) => c.position)),
        })
        .returning();
      events.push({ type: 'column.created', boardId: otherBoardId, payload: { column: presentColumn(partner) } });
      settings = { ...settings, pairedColumnId: partner.id };
    }
    if ('twoWay' in settings) {
      settings = { ...settings };
      delete settings.twoWay;
    }
    if (JSON.stringify(settings) !== JSON.stringify(settingsOf(column))) {
      [current] = await exec.update(columns).set({ settings }).where(eq(columns.id, column.id)).returning();
    }

    const before = typeof previous?.pairedColumnId === 'string' ? previous.pairedColumnId : null;
    const now = typeof settings.pairedColumnId === 'string' ? settings.pairedColumnId : null;
    if (before && before !== now) events.push(...(await this.setPartner(exec, before, column.id, null)));
    if (now) events.push(...(await this.setPartner(exec, now, null, column.id)));
    void auth;
    return { column: current, events };
  }

  /** Releases the pairing of a deleted connect column. */
  async afterDelete(exec: Executor, column: ColumnRow): Promise<EventInput[]> {
    if (column.type !== 'connect_boards') return [];
    const paired = settingsOf(column).pairedColumnId;
    return typeof paired === 'string' ? this.setPartner(exec, paired, column.id, null) : [];
  }

  /**
   * Sets `partnerId`'s pairedColumnId to `next` — only when it currently
   * points at `expected` (or anything, when expected is null and next is set).
   */
  private async setPartner(exec: Executor, partnerId: string, expected: string | null, next: string | null): Promise<EventInput[]> {
    const [partner] = await exec.select().from(columns).where(eq(columns.id, partnerId)).limit(1);
    if (!partner || partner.type !== 'connect_boards') return [];
    const settings = settingsOf(partner);
    const currentPair = typeof settings.pairedColumnId === 'string' ? settings.pairedColumnId : null;
    if (expected !== null && currentPair !== expected) return [];
    if (currentPair === next) return [];
    const events: EventInput[] = [];
    // The partner's old partner (if any) loses its pairing.
    if (next && currentPair && currentPair !== next) events.push(...(await this.setPartner(exec, currentPair, partnerId, null)));
    const updated = { ...settings };
    if (next) updated.pairedColumnId = next;
    else delete updated.pairedColumnId;
    await exec.update(columns).set({ settings: updated }).where(eq(columns.id, partnerId));
    events.push({ type: 'column.updated', boardId: partner.boardId, payload: { columnId: partnerId, patch: { settings: updated } } });
    return events;
  }
}
