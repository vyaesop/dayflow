import { ConflictException, UnprocessableEntityException } from '@nestjs/common';
import { and, eq, inArray, sql } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { boardAgileSettings, columns, columnValues, itemRanks, items, statusWorkflows } from '../../db/schema';
import type { StatusLabel } from '../boards/column-values';
import type { ItemTypeDef } from './item-types';
import { pruneWorkflow, type WorkflowConfig } from './workflow';

/** Board agile settings with defaults for boards that never configured any. */
export interface AgileSettings {
  boardId: string;
  sprintsEnabled: boolean;
  sprintColumnId: string | null;
  estimateColumnId: string | null;
  itemTypeColumnId: string | null;
  statusColumnId: string | null;
  itemTypes: ItemTypeDef[];
  defaultItemTypeId: string | null;
}

export async function loadAgileSettings(exec: Executor, boardId: string): Promise<AgileSettings> {
  const [row] = await exec.select().from(boardAgileSettings).where(eq(boardAgileSettings.boardId, boardId)).limit(1);
  return {
    boardId,
    sprintsEnabled: row?.sprintsEnabled ?? false,
    sprintColumnId: row?.sprintColumnId ?? null,
    estimateColumnId: row?.estimateColumnId ?? null,
    itemTypeColumnId: row?.itemTypeColumnId ?? null,
    statusColumnId: row?.statusColumnId ?? null,
    itemTypes: Array.isArray(row?.itemTypes) ? (row!.itemTypes as ItemTypeDef[]) : [],
    defaultItemTypeId: row?.defaultItemTypeId ?? null,
  };
}

export function labelsOf(column: { settings: unknown }): StatusLabel[] {
  const labels = (column.settings as { labels?: StatusLabel[] } | null)?.labels;
  return Array.isArray(labels) ? labels : [];
}

/** The workflow of a status column, pruned against its current labels; null when none or disabled. */
export async function loadWorkflow(
  exec: Executor,
  column: { id: string; settings: unknown },
  options: { includeDisabled?: boolean } = {},
): Promise<WorkflowConfig | null> {
  const [row] = await exec.select({ config: statusWorkflows.config }).from(statusWorkflows).where(eq(statusWorkflows.columnId, column.id)).limit(1);
  if (!row) return null;
  const workflow = pruneWorkflow(row.config as WorkflowConfig, labelsOf(column));
  return workflow.enabled || options.includeDisabled ? workflow : null;
}

/** Workflows of every status column on a board, keyed by column id (enabled ones only). */
export async function loadBoardWorkflows(exec: Executor, boardId: string): Promise<Map<string, WorkflowConfig>> {
  const rows = await exec
    .select({ columnId: statusWorkflows.columnId, config: statusWorkflows.config, settings: columns.settings })
    .from(statusWorkflows)
    .innerJoin(columns, eq(statusWorkflows.columnId, columns.id))
    .where(eq(statusWorkflows.boardId, boardId));
  const out = new Map<string, WorkflowConfig>();
  for (const row of rows) {
    const workflow = pruneWorkflow(row.config as WorkflowConfig, labelsOf({ settings: row.settings }));
    if (workflow.enabled) out.set(row.columnId, workflow);
  }
  return out;
}

/** Every stored cell of one item, by column id. */
export async function loadItemCells(exec: Executor, itemId: string): Promise<Map<string, Record<string, unknown>>> {
  const rows = await exec.select({ columnId: columnValues.columnId, value: columnValues.value }).from(columnValues).where(eq(columnValues.itemId, itemId));
  const out = new Map<string, Record<string, unknown>>();
  for (const r of rows) if (r.value !== null) out.set(r.columnId, r.value as Record<string, unknown>);
  return out;
}

/** Cells of several items for some columns: itemId → columnId → value. */
export async function loadCells(
  exec: Executor,
  itemIds: string[],
  columnIds: string[],
): Promise<Map<string, Map<string, Record<string, unknown>>>> {
  const out = new Map<string, Map<string, Record<string, unknown>>>();
  if (!itemIds.length || !columnIds.length) return out;
  const rows = await exec
    .select({ itemId: columnValues.itemId, columnId: columnValues.columnId, value: columnValues.value })
    .from(columnValues)
    .where(and(inArray(columnValues.itemId, itemIds), inArray(columnValues.columnId, columnIds)));
  for (const r of rows) {
    if (r.value === null) continue;
    const bag = out.get(r.itemId) ?? new Map<string, Record<string, unknown>>();
    bag.set(r.columnId, r.value as Record<string, unknown>);
    out.set(r.itemId, bag);
  }
  return out;
}

export function numberOf(value: Record<string, unknown> | null | undefined): number | null {
  const n = value?.number;
  return typeof n === 'number' && Number.isFinite(n) ? n : null;
}

export function labelIdOf(value: Record<string, unknown> | null | undefined): string | null {
  return typeof value?.labelId === 'string' ? value.labelId : null;
}

export function sprintIdOf(value: Record<string, unknown> | null | undefined): string | null {
  return typeof value?.sprintId === 'string' ? value.sprintId : null;
}

export function typeIdOf(value: Record<string, unknown> | null | undefined): string | null {
  return typeof value?.typeId === 'string' ? value.typeId : null;
}

/** 422 with a machine-readable `code` (and any extra fields the UI needs). */
export function unprocessable(code: string, message: string, extra: Record<string, unknown> = {}): UnprocessableEntityException {
  return new UnprocessableEntityException({ statusCode: 422, error: 'Unprocessable Entity', code, message, ...extra });
}

export function conflict(code: string, message: string, extra: Record<string, unknown> = {}): ConflictException {
  return new ConflictException({ statusCode: 409, error: 'Conflict', code, message, ...extra });
}

/** The status column reports run on: the configured one, else the board's first item-level status column. */
export async function primaryStatusColumn(exec: Executor, boardId: string, settings: AgileSettings) {
  const rows = await exec.select().from(columns).where(and(eq(columns.boardId, boardId), eq(columns.type, 'status'), eq(columns.scope, 'items')));
  rows.sort((a, b) => a.position - b.position);
  return rows.find((c) => c.id === settings.statusColumnId) ?? rows[0] ?? null;
}

/**
 * Gives every live top-level item of the board a rank, appending unranked
 * ones after the current last rank in serial order. Takes the board's
 * settings row lock first so concurrent rankers serialise.
 */
export async function ensureRanks(exec: Executor, boardId: string): Promise<void> {
  await exec.execute(sql`select 1 from ${boardAgileSettings} where board_id = ${boardId} for update`);
  await exec.execute(sql`
    insert into ${itemRanks} (item_id, board_id, rank)
    select i.id, i.board_id,
           coalesce((select max(r.rank) from ${itemRanks} r where r.board_id = ${boardId}), 0)
             + row_number() over (order by i.serial)
    from ${items} i
    where i.board_id = ${boardId} and i.parent_item_id is null and i.trashed_at is null
      and not exists (select 1 from ${itemRanks} r where r.item_id = i.id)
    on conflict (item_id) do nothing
  `);
}
