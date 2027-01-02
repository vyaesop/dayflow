import { and, eq, inArray } from 'drizzle-orm';
import type { Executor } from '../../db/db.module';
import { boardAgileSettings, columns, columnValues, statusWorkflows } from '../../db/schema';
import { ensureRanks, labelsOf, loadAgileSettings } from './agile-store';
import type { ItemTypeDef } from './item-types';
import { normalizeWorkflow, type TransitionRule, type WorkflowConfig } from './workflow';

/**
 * Agile configuration inside a board template, by column *title* (templates
 * carry no ids). Applied right after the template's columns exist; exported
 * from a board when it is saved as a template; copied (by id map) when a
 * board is duplicated.
 */
export interface AgileBlueprint {
  sprintsEnabled?: boolean;
  /** Titles of the columns the features point at. */
  estimateColumn?: string;
  statusColumn?: string;
  sprintColumn?: string;
  itemTypeColumn?: string;
  itemTypes?: Array<Omit<ItemTypeDef, 'requiredColumnIds'> & { requiredColumns?: string[] }>;
  defaultItemTypeId?: string;
  workflows?: Array<{
    column: string;
    initialLabelIds?: string[];
    doneLabelIds?: string[];
    allowClear?: boolean;
    transitions: Array<{
      from: string;
      to: string[];
      conditions?: { onlyAssignees?: boolean; onlyBoardOwners?: boolean; requiredColumns?: string[] };
    }>;
  }>;
}

/** Instantiates a blueprint on a freshly created board (inside its creation transaction). */
export async function applyAgileBlueprint(
  tx: Executor,
  boardId: string,
  blueprint: AgileBlueprint | undefined,
  /** How the blueprint names columns: by title (templates, the default) or by id (solution packs, keys already mapped). */
  refersBy: 'title' | 'id' = 'title',
): Promise<void> {
  if (!blueprint) return;
  const cols = await tx.select().from(columns).where(and(eq(columns.boardId, boardId), eq(columns.scope, 'items')));
  const byTitle = (title: string | undefined) => (title ? cols.find((c) => (refersBy === 'id' ? c.id : c.title) === title) : undefined);
  const idsOf = (titles: string[] | undefined) =>
    (titles ?? []).map((t) => byTitle(t)?.id).filter((id): id is string => !!id);

  const itemTypes: ItemTypeDef[] = (blueprint.itemTypes ?? []).map((t) => ({
    id: t.id,
    name: t.name,
    icon: t.icon,
    color: t.color,
    requiredColumnIds: idsOf(t.requiredColumns),
  }));
  await tx.insert(boardAgileSettings).values({
    boardId,
    sprintsEnabled: blueprint.sprintsEnabled ?? false,
    sprintColumnId: (byTitle(blueprint.sprintColumn) ?? cols.find((c) => c.type === 'sprint'))?.id ?? null,
    estimateColumnId: byTitle(blueprint.estimateColumn)?.id ?? null,
    statusColumnId: byTitle(blueprint.statusColumn)?.id ?? null,
    itemTypeColumnId: (byTitle(blueprint.itemTypeColumn) ?? cols.find((c) => c.type === 'item_type'))?.id ?? null,
    itemTypes,
    defaultItemTypeId: blueprint.defaultItemTypeId ?? null,
  });
  if (blueprint.sprintsEnabled) await ensureRanks(tx, boardId);

  const columnMap = new Map(cols.map((c) => [c.id, { type: c.type }]));
  for (const spec of blueprint.workflows ?? []) {
    const column = byTitle(spec.column);
    if (!column || column.type !== 'status') continue;
    const workflow = normalizeWorkflow(
      {
        initialLabelIds: spec.initialLabelIds,
        doneLabelIds: spec.doneLabelIds,
        allowClear: spec.allowClear,
        transitions: spec.transitions.map((r) => ({
          from: r.from,
          to: r.to,
          conditions: r.conditions
            ? { onlyAssignees: r.conditions.onlyAssignees, onlyBoardOwners: r.conditions.onlyBoardOwners, requiredColumnIds: idsOf(r.conditions.requiredColumns) }
            : undefined,
        })),
      },
      labelsOf(column),
      columnMap,
    );
    await tx.insert(statusWorkflows).values({ columnId: column.id, boardId, config: workflow });
  }
}

/** The board's agile configuration as a title-based blueprint (save as template). */
export async function exportAgileBlueprint(
  exec: Executor,
  boardId: string,
  /** How to name a column in the blueprint (default: its title). Solution-pack export passes its key. */
  nameOf?: (column: { id: string; title: string }) => string | undefined,
): Promise<AgileBlueprint | undefined> {
  const [row] = await exec.select({ boardId: boardAgileSettings.boardId }).from(boardAgileSettings).where(eq(boardAgileSettings.boardId, boardId)).limit(1);
  const workflowRows = await exec.select().from(statusWorkflows).where(eq(statusWorkflows.boardId, boardId));
  if (!row && workflowRows.length === 0) return undefined;
  const settings = await loadAgileSettings(exec, boardId);
  const cols = await exec.select({ id: columns.id, title: columns.title }).from(columns).where(eq(columns.boardId, boardId));
  const title = (id: string | null) => {
    const column = id ? cols.find((c) => c.id === id) : undefined;
    return column ? (nameOf ? nameOf(column) : column.title) : undefined;
  };
  const titles = (ids: string[] | undefined) => (ids ?? []).map((id) => title(id)).filter((t): t is string => !!t);
  return {
    sprintsEnabled: settings.sprintsEnabled,
    estimateColumn: title(settings.estimateColumnId),
    statusColumn: title(settings.statusColumnId),
    sprintColumn: title(settings.sprintColumnId),
    itemTypeColumn: title(settings.itemTypeColumnId),
    itemTypes: settings.itemTypes.map((t) => ({ id: t.id, name: t.name, icon: t.icon, color: t.color, requiredColumns: titles(t.requiredColumnIds) })),
    defaultItemTypeId: settings.defaultItemTypeId ?? undefined,
    workflows: workflowRows
      .map((w) => ({ column: title(w.columnId), config: w.config as WorkflowConfig }))
      .filter((w): w is { column: string; config: WorkflowConfig } => !!w.column)
      .map((w) => ({
        column: w.column,
        initialLabelIds: w.config.initialLabelIds,
        doneLabelIds: w.config.doneLabelIds,
        allowClear: w.config.allowClear,
        transitions: w.config.transitions.map((r: TransitionRule) => ({
          from: r.from,
          to: r.to,
          conditions: r.conditions
            ? { onlyAssignees: r.conditions.onlyAssignees, onlyBoardOwners: r.conditions.onlyBoardOwners, requiredColumns: titles(r.conditions.requiredColumnIds) }
            : undefined,
        })),
      })),
  };
}

/**
 * Duplicating a board copies its agile configuration through the column id
 * map. Sprints and releases are not copied, so copied sprint cells (which
 * point at the source board's sprints) are cleared — the copy starts with
 * everything in the backlog.
 */
export async function copyAgileConfig(tx: Executor, sourceBoardId: string, targetBoardId: string, columnIdMap: Map<string, string>): Promise<void> {
  const map = (id: string | null) => (id ? (columnIdMap.get(id) ?? null) : null);
  const [settings] = await tx.select().from(boardAgileSettings).where(eq(boardAgileSettings.boardId, sourceBoardId)).limit(1);
  if (settings) {
    await tx.insert(boardAgileSettings).values({
      boardId: targetBoardId,
      sprintsEnabled: settings.sprintsEnabled,
      sprintColumnId: map(settings.sprintColumnId),
      estimateColumnId: map(settings.estimateColumnId),
      itemTypeColumnId: map(settings.itemTypeColumnId),
      statusColumnId: map(settings.statusColumnId),
      itemTypes: (settings.itemTypes as ItemTypeDef[]).map((t) => ({
        ...t,
        requiredColumnIds: t.requiredColumnIds.map((id) => columnIdMap.get(id)).filter((id): id is string => !!id),
      })),
      defaultItemTypeId: settings.defaultItemTypeId,
    });
  }
  const workflows = await tx.select().from(statusWorkflows).where(eq(statusWorkflows.boardId, sourceBoardId));
  for (const w of workflows) {
    const columnId = columnIdMap.get(w.columnId);
    if (!columnId) continue;
    const config = w.config as WorkflowConfig;
    const remapped: WorkflowConfig = {
      ...config,
      transitions: config.transitions.map((r) => ({
        ...r,
        conditions: r.conditions
          ? {
              ...r.conditions,
              assigneeColumnId: r.conditions.assigneeColumnId ? map(r.conditions.assigneeColumnId) : r.conditions.assigneeColumnId,
              requiredColumnIds: r.conditions.requiredColumnIds?.map((id) => columnIdMap.get(id)).filter((id): id is string => !!id),
            }
          : undefined,
      })),
    };
    await tx.insert(statusWorkflows).values({ columnId, boardId: targetBoardId, config: remapped });
  }
  const sprintColumns = await tx
    .select({ id: columns.id })
    .from(columns)
    .where(and(eq(columns.boardId, targetBoardId), eq(columns.type, 'sprint')));
  if (sprintColumns.length) {
    await tx.delete(columnValues).where(
      inArray(
        columnValues.columnId,
        sprintColumns.map((c) => c.id),
      ),
    );
  }
}
