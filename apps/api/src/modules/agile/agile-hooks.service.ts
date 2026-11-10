import { BadRequestException, Injectable } from '@nestjs/common';
import { and, eq, inArray, max } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { columns, columnValues, itemFixVersions, itemRanks, itemStatusHistory, sprints, sprintScopeChanges } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { ColumnRow, ItemRow } from '../access/board-context.service';
import {
  type AgileSettings,
  labelIdOf,
  labelsOf,
  loadAgileSettings,
  loadBoardWorkflows,
  loadItemCells,
  numberOf,
  sprintIdOf,
  typeIdOf,
  unprocessable,
} from './agile-store';
import { matchTypeByName, missingRequiredColumns } from './item-types';
import { evaluateTransition } from './workflow';
import { WorkflowService, type TransitionMode } from './workflow.service';

type CellValue = Record<string, unknown> | null;

export interface CellWrite {
  item: Pick<ItemRow, 'id' | 'boardId' | 'parentItemId'>;
  column: Pick<ColumnRow, 'id' | 'type' | 'title' | 'settings' | 'boardId' | 'scope'>;
  previous: CellValue;
  value: CellValue;
  mode?: TransitionMode;
}

/**
 * The agile side effects and checks of item writes, called by the boards
 * write services inside their transactions:
 *
 * - status: workflow enforcement (`WorkflowService.assertTransition`) and the
 *   `item_status_history` row the reports read;
 * - item type: the type exists and its required columns are filled; a
 *   required cell of the item's type cannot be cleared;
 * - sprint: the sprint is on the board and not closed; joining/leaving an
 *   active sprint and estimate changes inside one become scope changes.
 *
 * Status history lives in its own table, not derived from `domain_events`:
 * those do carry before/after (`cell.changed`), but the outbox is purged
 * after 30 days, while velocity/flow reports need months of history.
 */
@Injectable()
export class AgileHooksService {
  constructor(private readonly workflows: WorkflowService) {}

  /** Runs after a cell's value was written (same transaction); throws to roll the write back. */
  async onCellWritten(exec: Executor, auth: AuthContext, write: CellWrite): Promise<void> {
    const { item, column, previous, value } = write;
    let settings: AgileSettings | null = null;
    const agile = async () => (settings ??= await loadAgileSettings(exec, item.boardId));

    switch (column.type) {
      case 'status': {
        const from = labelIdOf(previous);
        const to = labelIdOf(value);
        if (from === to) break;
        await this.workflows.assertTransition(exec, auth, { item, column, fromLabelId: from, toLabelId: to, mode: write.mode });
        await exec.insert(itemStatusHistory).values({
          boardId: item.boardId,
          itemId: item.id,
          columnId: column.id,
          fromLabelId: from,
          toLabelId: to,
          actorUserId: auth.userId,
          source: 'write',
        });
        break;
      }
      case 'item_type': {
        const typeId = typeIdOf(value);
        if (!typeId || typeId === typeIdOf(previous)) break;
        const type = (await agile()).itemTypes.find((t) => t.id === typeId);
        if (!type) throw new BadRequestException(`Unknown item type "${typeId}" for this board`);
        const missing = missingRequiredColumns(type, new Set((await loadItemCells(exec, item.id)).keys()));
        if (missing.length) {
          throw unprocessable('item_type_required_columns', `A ${type.name} needs ${missing.length} more column(s) filled in`, {
            itemId: item.id,
            typeId,
            missingColumnIds: missing,
          });
        }
        break;
      }
      case 'sprint': {
        const fromSprint = sprintIdOf(previous);
        const toSprint = sprintIdOf(value);
        if (fromSprint === toSprint) break;
        if (toSprint) {
          if (item.parentItemId) throw new BadRequestException('Subitems follow their parent; put the parent in the sprint');
          const [sprint] = await exec
            .select({ id: sprints.id, state: sprints.state })
            .from(sprints)
            .where(and(eq(sprints.id, toSprint), eq(sprints.boardId, item.boardId)))
            .limit(1);
          if (!sprint) throw new BadRequestException('That sprint is not on this board');
          if (sprint.state === 'closed') throw unprocessable('sprint_closed', 'Closed sprints cannot take new items', { sprintId: toSprint });
        }
        await this.recordSprintMove(exec, auth, item.id, await agile(), fromSprint, toSprint);
        break;
      }
    }

    // Column-independent rules — only boards with agile settings pay for them.
    const s = await agile();
    if (column.id === s.estimateColumnId && numberOf(previous) !== numberOf(value)) {
      await this.recordEstimateChange(exec, auth, item.id, s, numberOf(previous), numberOf(value));
    }
    if (value === null && previous !== null && s.itemTypeColumnId && s.itemTypes.some((t) => t.requiredColumnIds.includes(column.id))) {
      const cells = await loadItemCells(exec, item.id);
      const type = s.itemTypes.find((t) => t.id === typeIdOf(cells.get(s.itemTypeColumnId!)));
      if (type?.requiredColumnIds.includes(column.id)) {
        throw unprocessable('item_type_required_columns', `"${column.title}" is required for a ${type.name}`, {
          itemId: item.id,
          typeId: type.id,
          missingColumnIds: [column.id],
        });
      }
    }
  }

  /**
   * After an item is created (same transaction): new items enter each
   * workflow at its first initial label, get the board's default item type,
   * and are ranked at the bottom of the backlog. Returns true when it wrote
   * any cell (the caller then reloads the item payload).
   */
  async onItemCreated(exec: Executor, auth: AuthContext, item: Pick<ItemRow, 'id' | 'boardId' | 'parentItemId'>): Promise<boolean> {
    const [settings, workflows, cells] = await Promise.all([
      loadAgileSettings(exec, item.boardId),
      loadBoardWorkflows(exec, item.boardId),
      loadItemCells(exec, item.id),
    ]);
    let wrote = false;
    const scope = item.parentItemId ? 'subitems' : 'items';
    if (workflows.size) {
      const statusColumns = await exec
        .select({ id: columns.id, scope: columns.scope })
        .from(columns)
        .where(and(eq(columns.boardId, item.boardId), inArray(columns.id, [...workflows.keys()])));
      for (const column of statusColumns) {
        const initial = workflows.get(column.id)?.initialLabelIds[0];
        if (column.scope !== scope || !initial || cells.has(column.id)) continue;
        await exec.insert(columnValues).values({ itemId: item.id, columnId: column.id, value: { labelId: initial }, updatedByUserId: auth.userId });
        await exec.insert(itemStatusHistory).values({
          boardId: item.boardId,
          itemId: item.id,
          columnId: column.id,
          fromLabelId: null,
          toLabelId: initial,
          actorUserId: auth.userId,
          source: 'create',
        });
        wrote = true;
      }
    }
    if (
      !item.parentItemId &&
      settings.itemTypeColumnId &&
      settings.defaultItemTypeId &&
      !cells.has(settings.itemTypeColumnId) &&
      settings.itemTypes.some((t) => t.id === settings.defaultItemTypeId)
    ) {
      await exec
        .insert(columnValues)
        .values({ itemId: item.id, columnId: settings.itemTypeColumnId, value: { typeId: settings.defaultItemTypeId }, updatedByUserId: auth.userId });
      wrote = true;
    }
    if (!item.parentItemId && settings.sprintsEnabled) {
      const [top] = await exec.select({ rank: max(itemRanks.rank) }).from(itemRanks).where(eq(itemRanks.boardId, item.boardId));
      await exec.insert(itemRanks).values({ itemId: item.id, boardId: item.boardId, rank: (top?.rank ?? 0) + 1 }).onConflictDoNothing();
    }
    return wrote;
  }

  /**
   * Moving items to another board: drops sprint cells (sprints are per
   * board), maps the item type by name, applies `statusLabels` overrides,
   * checks the arriving statuses against the target workflows (entering from
   * "no status"), fills initial labels, and clears board-scoped agile data
   * (rank, fix versions). Returns the cell values to insert on the target.
   */
  async onMoveToBoard(
    exec: Executor,
    auth: AuthContext,
    move: {
      parentItemId: string;
      movingIds: string[];
      sourceBoardId: string;
      targetBoardId: string;
      targetColumns: ColumnRow[];
      values: Array<{ itemId: string; columnId: string; value: Record<string, unknown>; updatedByUserId: string }>;
      statusLabels?: Record<string, string | null>;
    },
  ) {
    const [source, target, targetWorkflows] = await Promise.all([
      loadAgileSettings(exec, move.sourceBoardId),
      loadAgileSettings(exec, move.targetBoardId),
      loadBoardWorkflows(exec, move.targetBoardId),
    ]);
    const byId = new Map(move.targetColumns.map((c) => [c.id, c]));

    // Leaving an active sprint on the source board is a scope change there.
    if (source.sprintColumnId) {
      const cells = await loadItemCells(exec, move.parentItemId);
      await this.recordSprintMove(exec, auth, move.parentItemId, source, sprintIdOf(cells.get(source.sprintColumnId)), null);
    }

    let values = move.values.flatMap((v) => {
      const column = byId.get(v.columnId);
      if (!column || column.type === 'sprint') return [];
      if (column.type === 'item_type') {
        const mapped = typeIdOf(v.value) ? matchTypeByName(source.itemTypes, target.itemTypes, typeIdOf(v.value)!) : null;
        return mapped ? [{ ...v, value: { typeId: mapped } }] : [];
      }
      return [v];
    });

    for (const [columnId, labelId] of Object.entries(move.statusLabels ?? {})) {
      const column = byId.get(columnId);
      if (!column || column.type !== 'status' || column.scope !== 'items') {
        throw new BadRequestException(`statusLabels: "${columnId}" is not a status column on the target board`);
      }
      if (labelId !== null && !labelsOf(column).some((l) => l.id === labelId)) {
        throw new BadRequestException(`statusLabels: unknown label "${labelId}"`);
      }
      values = values.filter((v) => !(v.itemId === move.parentItemId && v.columnId === columnId));
      if (labelId !== null) values.push({ itemId: move.parentItemId, columnId, value: { labelId }, updatedByUserId: auth.userId });
    }

    const subitemIds = move.movingIds.filter((id) => id !== move.parentItemId);
    for (const [columnId, workflow] of targetWorkflows) {
      const column = byId.get(columnId);
      if (!column) continue;
      const owners = column.scope === 'items' ? [move.parentItemId] : subitemIds;
      for (const itemId of owners) {
        const existing = values.find((v) => v.itemId === itemId && v.columnId === columnId);
        const to = labelIdOf(existing?.value);
        if (to === null) {
          const initial = workflow.initialLabelIds[0];
          if (initial) values.push({ itemId, columnId, value: { labelId: initial }, updatedByUserId: auth.userId });
          continue;
        }
        const context = await this.workflows.contextFor(exec, auth, { id: itemId, boardId: move.targetBoardId }, 'user');
        const verdict = evaluateTransition(workflow, null, to, context);
        if (!verdict.allowed) {
          throw unprocessable('workflow_transition_not_allowed', `"${column.title}" on the target board cannot start at that status`, {
            itemId,
            columnId,
            fromLabelId: null,
            toLabelId: to,
            failures: verdict.failures,
            allowedLabelIds: workflow.initialLabelIds.length ? workflow.initialLabelIds : labelsOf(column).map((l) => l.id),
            hint: 'Send statusLabels: {columnId: labelId} to choose the arriving status',
          });
        }
      }
    }

    await exec.delete(itemRanks).where(inArray(itemRanks.itemId, move.movingIds));
    await exec.delete(itemFixVersions).where(inArray(itemFixVersions.itemId, move.movingIds));
    if (target.sprintsEnabled) {
      const [top] = await exec.select({ rank: max(itemRanks.rank) }).from(itemRanks).where(eq(itemRanks.boardId, move.targetBoardId));
      await exec.insert(itemRanks).values({ itemId: move.parentItemId, boardId: move.targetBoardId, rank: (top?.rank ?? 0) + 1 });
    }
    return values;
  }

  /** History rows for statuses an item arrived with on a board (after the values are inserted). */
  async recordArrivalStatuses(
    exec: Executor,
    auth: AuthContext,
    boardId: string,
    columnsById: Map<string, Pick<ColumnRow, 'type'>>,
    values: Array<{ itemId: string; columnId: string; value: Record<string, unknown> }>,
  ): Promise<void> {
    const rows = values
      .filter((v) => columnsById.get(v.columnId)?.type === 'status' && labelIdOf(v.value))
      .map((v) => ({
        boardId,
        itemId: v.itemId,
        columnId: v.columnId,
        fromLabelId: null,
        toLabelId: labelIdOf(v.value),
        actorUserId: auth.userId,
        source: 'move',
      }));
    if (rows.length) await exec.insert(itemStatusHistory).values(rows);
  }

  private async recordSprintMove(
    exec: Executor,
    auth: AuthContext,
    itemId: string,
    settings: AgileSettings,
    fromSprint: string | null,
    toSprint: string | null,
  ): Promise<void> {
    const ids = [fromSprint, toSprint].filter((id): id is string => !!id);
    if (!ids.length) return;
    const active = await exec.select({ id: sprints.id }).from(sprints).where(and(inArray(sprints.id, ids), eq(sprints.state, 'active')));
    if (!active.length) return;
    const points = await this.estimateOf(exec, itemId, settings);
    const activeIds = new Set(active.map((s) => s.id));
    if (fromSprint && activeIds.has(fromSprint)) {
      await exec.insert(sprintScopeChanges).values({ sprintId: fromSprint, itemId, kind: 'removed', points, actorUserId: auth.userId });
    }
    if (toSprint && activeIds.has(toSprint)) {
      await exec.insert(sprintScopeChanges).values({ sprintId: toSprint, itemId, kind: 'added', points, actorUserId: auth.userId });
    }
  }

  private async recordEstimateChange(
    exec: Executor,
    auth: AuthContext,
    itemId: string,
    settings: AgileSettings,
    previous: number | null,
    next: number | null,
  ): Promise<void> {
    if (!settings.sprintColumnId) return;
    const [cell] = await exec
      .select({ value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.itemId, itemId), eq(columnValues.columnId, settings.sprintColumnId)))
      .limit(1);
    const sprintId = sprintIdOf(cell?.value as CellValue);
    if (!sprintId) return;
    const [sprint] = await exec.select({ state: sprints.state }).from(sprints).where(eq(sprints.id, sprintId)).limit(1);
    if (sprint?.state !== 'active') return;
    await exec
      .insert(sprintScopeChanges)
      .values({ sprintId, itemId, kind: 'estimate', points: next, previousPoints: previous, actorUserId: auth.userId });
  }

  async estimateOf(exec: Executor, itemId: string, settings: AgileSettings): Promise<number | null> {
    if (!settings.estimateColumnId) return null;
    const [cell] = await exec
      .select({ value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.itemId, itemId), eq(columnValues.columnId, settings.estimateColumnId)))
      .limit(1);
    return numberOf(cell?.value as CellValue);
  }
}
