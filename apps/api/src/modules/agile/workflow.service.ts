import { BadRequestException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, eq, inArray, isNull } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { columns, items, statusWorkflows } from '../../db/schema';
import { LinksService } from '../relations/links.service';
import { RelationsService } from '../relations/relations.service';
import type { AuthContext } from '../../common/auth-context';
import { BoardContextService, type ColumnRow } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import { labelIdOf, labelsOf, loadItemCells, loadWorkflow, unprocessable } from './agile-store';
import {
  allowedTransitions,
  evaluateTransition,
  type ConditionFailure,
  normalizeWorkflow,
  type TransitionContext,
  type WorkflowConfig,
} from './workflow';

/**
 * Who is making a status change.
 * - `user`: a person through the API — every condition applies.
 * - `automation`: rules engines and other system writers — transitions and
 *   required columns still apply, assignee/owner conditions are skipped.
 */
export type TransitionMode = 'user' | 'automation';

export interface AssertTransitionArgs {
  item: { id: string; boardId: string };
  column: Pick<ColumnRow, 'id' | 'type' | 'settings'>;
  fromLabelId: string | null;
  toLabelId: string | null;
  mode?: TransitionMode;
  /** Pass when already loaded, to save a query. */
  workflow?: WorkflowConfig | null;
}

/**
 * Status workflows: configuration endpoints plus the single enforcement
 * point, `assertTransition`, which every write path that sets a status calls
 * inside its transaction (cell writes and batch set_cell via
 * `ItemWritesService.writeCell`, item creation, move to board).
 *
 * **Automations / importers:** write statuses through
 * `ItemWritesService.writeCellsInTx` (which calls this for you), or call
 * `assertTransition(tx, actor, {…, mode: 'automation'})` yourself before
 * writing `column_values` directly — and record the status history via
 * `AgileHooksService.onCellWritten`.
 */
@Injectable()
export class WorkflowService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
    private readonly links: LinksService,
    private readonly relations: RelationsService,
  ) {}

  /**
   * Throws 422 when moving the item's status in `column` from `fromLabelId`
   * to `toLabelId` is not allowed, with
   * `{code: 'workflow_transition_not_allowed' | 'workflow_condition_failed',
   * failures, allowedLabelIds, blocked}` so the UI can offer valid moves.
   * A no-op (same label) or a column without workflow always passes.
   */
  async assertTransition(exec: Executor, actor: AuthContext, args: AssertTransitionArgs): Promise<void> {
    if (args.column.type !== 'status' || args.fromLabelId === args.toLabelId) return;
    const workflow = args.workflow !== undefined ? args.workflow : await loadWorkflow(exec, args.column);
    if (!workflow) return;
    const context = await this.contextFor(exec, actor, args.item, args.mode ?? 'user');
    const verdict = evaluateTransition(workflow, args.fromLabelId, args.toLabelId, context);
    if (verdict.allowed) return;

    const labels = labelsOf(args.column);
    const options = allowedTransitions(workflow, labels, args.fromLabelId, context);
    const name = (id: string | null) => (id === null ? 'no status' : `"${labels.find((l) => l.id === id)?.label ?? id}"`);
    throw unprocessable(
      verdict.code!,
      verdict.code === 'workflow_condition_failed'
        ? `Moving from ${name(args.fromLabelId)} to ${name(args.toLabelId)} needs: ${describeFailures(verdict.failures)}`
        : `The workflow does not allow moving from ${name(args.fromLabelId)} to ${name(args.toLabelId)}`,
      {
        itemId: args.item.id,
        columnId: args.column.id,
        fromLabelId: args.fromLabelId,
        toLabelId: args.toLabelId,
        failures: verdict.failures,
        allowedLabelIds: options.allowed,
        blocked: options.blocked,
        canClear: options.canClear,
      },
    );
  }

  /** The facts conditions are evaluated against: the item's cells and the actor. */
  async contextFor(exec: Executor, actor: AuthContext, item: { id: string; boardId: string }, mode: TransitionMode): Promise<TransitionContext> {
    const cells = await loadItemCells(exec, item.id);
    const peopleColumns = await exec
      .select({ id: columns.id })
      .from(columns)
      .where(and(eq(columns.boardId, item.boardId), eq(columns.type, 'people')));
    const peopleByColumn = new Map<string, string[]>();
    for (const { id } of peopleColumns) {
      const ids = cells.get(id)?.userIds;
      peopleByColumn.set(id, Array.isArray(ids) ? (ids as string[]) : []);
    }
    const approvalColumns = await exec
      .select({ id: columns.id })
      .from(columns)
      .where(and(eq(columns.boardId, item.boardId), eq(columns.type, 'approval')));
    const approvedColumnIds = new Set(approvalColumns.filter(({ id }) => cells.get(id)?.state === 'approved').map(({ id }) => id));
    return {
      approvedColumnIds,
      filledColumnIds: new Set(cells.keys()),
      peopleByColumn,
      actorUserId: actor.userId,
      actorIsBoardOwner: mode === 'automation' ? true : await this.ctx.isBoardManager(actor, item.boardId),
      skipActorConditions: mode === 'automation',
      openBlockerIds: await this.openBlockers(exec, item.id),
    };
  }

  /** Live items blocking `itemId` (blocks links, any board) whose status is not done. */
  private async openBlockers(exec: Executor, itemId: string): Promise<string[]> {
    const blockers = (await this.links.blockersOf(exec, [itemId])).get(itemId) ?? [];
    if (blockers.length === 0) return [];
    const live = await exec
      .select({ id: items.id })
      .from(items)
      .where(and(inArray(items.id, blockers), isNull(items.archivedAt), isNull(items.trashedAt)));
    const statuses = await this.relations.statusSummaries(exec, live.map((r) => r.id));
    return live.map((r) => r.id).filter((id) => !statuses.get(id)?.isDone);
  }

  // ------------------------------------------------------------ endpoints

  async getForColumn(auth: AuthContext, columnId: string) {
    const column = await this.visibleStatusColumn(auth, columnId);
    const workflow = await loadWorkflow(this.db, column, { includeDisabled: true });
    return { columnId, labels: labelsOf(column), workflow };
  }

  /** Board owners / admins only — a workflow constrains everyone else's edits. */
  async setForColumn(auth: AuthContext, columnId: string, raw: unknown) {
    const column = await this.ctx.writableColumn(auth, columnId);
    if (column.type !== 'status') throw new BadRequestException('Workflows apply to status columns only');
    await this.assertManager(auth, column.boardId);
    const boardColumns = await this.db.select({ id: columns.id, type: columns.type }).from(columns).where(eq(columns.boardId, column.boardId));
    const workflow = normalizeWorkflow(raw, labelsOf(column), new Map(boardColumns.map((c) => [c.id, { type: c.type }])));
    await this.events.transaction(async (tx) => {
      await tx
        .insert(statusWorkflows)
        .values({ columnId, boardId: column.boardId, config: workflow, updatedByUserId: auth.userId })
        .onConflictDoUpdate({ target: statusWorkflows.columnId, set: { config: workflow, updatedByUserId: auth.userId, updatedAt: new Date() } });
      await this.events.record(tx, auth, { type: 'board.updated', boardId: column.boardId, payload: { patch: { agile: 'workflow', columnId } } });
    });
    return { columnId, labels: labelsOf(column), workflow };
  }

  async deleteForColumn(auth: AuthContext, columnId: string) {
    const column = await this.ctx.writableColumn(auth, columnId);
    await this.assertManager(auth, column.boardId);
    await this.events.transaction(async (tx) => {
      await tx.delete(statusWorkflows).where(eq(statusWorkflows.columnId, columnId));
      await this.events.record(tx, auth, { type: 'board.updated', boardId: column.boardId, payload: { patch: { agile: 'workflow', columnId } } });
    });
    return { ok: true as const };
  }

  /**
   * Allowed next labels for an item on each workflow-governed status column
   * (or just `columnId`), as the caller — for offering only valid moves.
   */
  async transitionsForItem(auth: AuthContext, itemId: string, columnId?: string) {
    const item = await this.ctx.visibleItem(auth, itemId);
    const scope = item.parentItemId ? 'subitems' : 'items';
    const statusColumns = (
      await this.db.select().from(columns).where(and(eq(columns.boardId, item.boardId), eq(columns.type, 'status'), eq(columns.scope, scope)))
    ).filter((c) => !columnId || c.id === columnId);
    if (columnId && statusColumns.length === 0) throw new BadRequestException('Not a status column of this item');
    const context = await this.contextFor(this.db, auth, item, 'user');
    const cells = await loadItemCells(this.db, item.id);
    const canEdit = await this.ctx.canEdit(auth, item.boardId);
    const out = [];
    for (const column of statusColumns.sort((a, b) => a.position - b.position)) {
      const workflow = await loadWorkflow(this.db, column);
      const labels = labelsOf(column);
      const current = labelIdOf(cells.get(column.id));
      const options = allowedTransitions(workflow, labels, current, context);
      out.push({
        columnId: column.id,
        title: column.title,
        hasWorkflow: !!workflow,
        currentLabelId: current,
        allowedLabelIds: canEdit ? options.allowed : [],
        blocked: canEdit ? options.blocked : [],
        canClear: canEdit && options.canClear,
      });
    }
    return { itemId, columns: out };
  }

  private async visibleStatusColumn(auth: AuthContext, columnId: string): Promise<ColumnRow> {
    const [column] = await this.db.select().from(columns).where(eq(columns.id, columnId)).limit(1);
    if (!column) throw new NotFoundException('Column not found');
    await this.ctx.visibleBoard(auth, column.boardId);
    if (column.type !== 'status') throw new BadRequestException('Workflows apply to status columns only');
    return column;
  }

  private async assertManager(auth: AuthContext, boardId: string): Promise<void> {
    if (!(await this.ctx.isBoardManager(auth, boardId))) throw new ForbiddenException('Only board owners can change workflows');
  }
}

function describeFailures(failures: ConditionFailure[]): string {
  return failures
    .map((f) => {
      switch (f.kind) {
        case 'only_assignees':
          return 'only assignees may do this';
        case 'only_board_owners':
          return 'only board owners may do this';
        case 'required_columns':
          return `fill in ${f.columnIds.length} required column(s) first`;
        case 'blocked':
          return `finish the ${f.blockerIds.length} item(s) blocking this one first`;
        case 'approval_required':
          return `get ${f.columnIds.length} approval(s) approved first`;
      }
    })
    .join('; ');
}
