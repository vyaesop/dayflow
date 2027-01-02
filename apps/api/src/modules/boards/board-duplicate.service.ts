import { Inject, Injectable, Logger, NotFoundException, OnModuleInit } from '@nestjs/common';
import { and, asc, count, eq, sql } from 'drizzle-orm';
import { randomUUID } from 'node:crypto';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { activityLog, boardDuplications, boardMembers, boards, boardViews, columns, groups, items } from '../../db/schema';
import { runAsAccount } from '../../db/tenant-scope';
import type { AuthContext } from '../../common/auth-context';
import { PlanLimitsService } from '../billing/plan-limits.service';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import { copyAgileConfig } from '../agile/agile-blueprint';
import { EventsService } from '../events/events.service';
import { JobsService, rowsOf, type JobContext } from '../events/jobs.service';
import { NotifierService } from '../notifications/notifier.service';
import { memberAuth } from '../platform/member-auth';
import { copyBoardLinks, remapRelationSettings } from '../relations/relations-transfer';
import { remapViewConfig, type DuplicateMode } from './board-writes.service';

export const BOARD_DUPLICATE_QUEUE = 'boards.duplicate';

/** Boards with more live items than this are duplicated by a background job (`BOARD_DUPLICATE_SYNC_MAX_ITEMS`, default 2,000). */
export function duplicateSyncMaxItems(): number {
  const raw = Number(process.env.BOARD_DUPLICATE_SYNC_MAX_ITEMS);
  return Number.isInteger(raw) && raw >= 0 ? raw : 2000;
}

export interface DuplicateSpec {
  sourceBoardId: string;
  /** The copy's id, chosen up front so a job can report it before the copy exists. */
  boardId: string;
  name: string;
  workspaceId: string;
  mode: DuplicateMode;
}

/** 201: copied in the request. */
export interface DuplicatedBoard {
  id: string;
  name: string;
  workspaceId: string;
}

/** 202 and `GET /boards/duplications/:id`. */
export interface DuplicationStatus {
  jobId: string;
  /** The copy's id. The board exists (and is visible) only once `status` is `completed`. */
  boardId: string;
  sourceBoardId: string;
  name: string;
  workspaceId: string;
  mode: string;
  status: 'queued' | 'running' | 'completed' | 'failed';
  phase: string | null;
  totalItems: number;
  copiedItems: number;
  failureReason: string | null;
  createdAt: string;
  completedAt: string | null;
}

type Phase = 'structure' | 'items' | 'values' | 'updates' | 'finishing';

/**
 * Board duplication. Small boards (≤ {@link duplicateSyncMaxItems} live items)
 * are copied inside the request; bigger ones by the `boards.duplicate` job,
 * which answers 202 `{ jobId, boardId }` at once.
 *
 * Either way the copy is one transaction and set-based: columns, groups and
 * views get ids chosen up front (so relation settings, views and the
 * assigned column are remapped before insert), items, cells and updates are
 * copied with `INSERT … SELECT` through temp id maps, with `account_id`
 * supplied explicitly so the RLS triggers skip their per-row parent lookup
 * (migration 0020), and the copy writes one activity row and one
 * `board.created` event — nothing per item.
 *
 * Because the board row is written in that single transaction, a board
 * being copied in the background does not exist for anyone until it is
 * complete, and a failed or interrupted copy leaves nothing to clean up.
 * The job is idempotent: an advisory lock serialises a reclaimed job with
 * one still running, and the duplication row is marked `completed` in the
 * copy's own transaction, so a retry after commit does nothing.
 */
@Injectable()
export class BoardDuplicateService implements OnModuleInit {
  private readonly logger = new Logger('BoardDuplicate');

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly jobs: JobsService,
    private readonly notifier: NotifierService,
    private readonly boardAccess: BoardAccessService,
    private readonly ctx: BoardContextService,
    private readonly limits: PlanLimitsService,
  ) {}

  onModuleInit(): void {
    this.jobs.register<{ duplicationId: string; accountId: string }>(
      BOARD_DUPLICATE_QUEUE,
      (p, job) => runAsAccount(p.accountId, () => this.run(p.duplicationId, job)),
      { maxAttempts: 3, backoffMs: 30_000 },
    );
  }

  /** `POST /boards/:id/duplicate`: copies now (small boards) or queues the copy. */
  async duplicate(
    auth: AuthContext,
    boardId: string,
    dto: { name?: string; mode: DuplicateMode; workspaceId?: string },
  ): Promise<({ async: false } & DuplicatedBoard) | ({ async: true } & DuplicationStatus)> {
    const source = await this.ctx.visibleBoard(auth, boardId);
    this.ctx.assertEditorRole(auth);
    const workspaceId = dto.workspaceId ?? source.workspaceId;
    await this.boardAccess.assertCanAddBoards(auth, workspaceId);
    const name = (dto.name?.trim() || `${source.name} (copy)`).slice(0, 200);

    const totalItems =
      dto.mode === 'structure'
        ? 0
        : Number((await this.db.select({ n: count() }).from(items).where(and(eq(items.boardId, boardId), itemIsLive())))[0]?.n ?? 0);
    const spec: DuplicateSpec = { sourceBoardId: boardId, boardId: randomUUID(), name, workspaceId, mode: dto.mode };

    if (totalItems <= duplicateSyncMaxItems()) return { async: false, ...(await this.copy(auth, spec)) };

    const row = await this.events.transaction(async (tx) => {
      const [created] = await tx
        .insert(boardDuplications)
        .values({ accountId: auth.accountId, userId: auth.userId, sourceBoardId: boardId, boardId: spec.boardId, workspaceId, name, mode: dto.mode, totalItems })
        .returning();
      await this.jobs.enqueue(tx, BOARD_DUPLICATE_QUEUE, { duplicationId: created.id, accountId: auth.accountId }, { dedupeKey: `board-duplicate:${created.id}` });
      return created;
    });
    return { async: true, ...present(row) };
  }

  /** `GET /boards/duplications/:id` — the requester's own duplications only. */
  async status(auth: AuthContext, duplicationId: string): Promise<DuplicationStatus> {
    const [row] = await this.db
      .select()
      .from(boardDuplications)
      .where(and(eq(boardDuplications.id, duplicationId), eq(boardDuplications.accountId, auth.accountId), eq(boardDuplications.userId, auth.userId)))
      .limit(1);
    if (!row) throw new NotFoundException('Duplication not found');
    return present(row);
  }

  // ------------------------------------------------------------------- job

  /** Job handler (inside `runAsAccount`). */
  async run(duplicationId: string, job?: JobContext): Promise<void> {
    const [row] = await this.db.select().from(boardDuplications).where(eq(boardDuplications.id, duplicationId)).limit(1);
    if (!row || row.status === 'completed' || row.status === 'failed') return;
    await this.db
      .update(boardDuplications)
      .set({ status: 'running', startedAt: row.startedAt ?? new Date(), attempts: row.attempts + 1, phase: 'structure' })
      .where(eq(boardDuplications.id, duplicationId));

    const auth = await memberAuth(this.db, row.accountId, row.userId);
    const spec: DuplicateSpec = { sourceBoardId: row.sourceBoardId, boardId: row.boardId, name: row.name, workspaceId: row.workspaceId, mode: row.mode as DuplicateMode };
    try {
      if (!auth) throw new PermanentFailure('The person who started this copy is no longer an active member');
      // Their access may have changed since the request.
      try {
        await this.ctx.visibleBoard(auth, row.sourceBoardId);
        this.ctx.assertEditorRole(auth);
        await this.boardAccess.assertCanAddBoards(auth, row.workspaceId);
      } catch (err) {
        throw new PermanentFailure(err instanceof Error ? err.message : String(err));
      }
      const started = Date.now();
      await this.copy(auth, spec, { duplicationId, onProgress: (phase, copied) => this.progress(duplicationId, phase, copied) });
      this.logger.log(`Duplicated board ${row.sourceBoardId} → ${row.boardId} (${row.totalItems} items) in ${Date.now() - started} ms`);
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      const lastAttempt = err instanceof PermanentFailure || !job || job.attempt >= job.maxAttempts;
      if (!lastAttempt) {
        // The copy's transaction rolled back; the retry starts from scratch.
        await this.db.update(boardDuplications).set({ status: 'queued', phase: null, copiedItems: 0, failureReason: message.slice(0, 1000) }).where(eq(boardDuplications.id, duplicationId));
        throw err;
      }
      this.logger.warn(`Board duplication ${duplicationId} failed: ${message}`);
      await this.events.transaction(async (tx) => {
        const [failed] = await tx
          .update(boardDuplications)
          .set({ status: 'failed', phase: null, failureReason: message.slice(0, 1000), completedAt: new Date() })
          .where(and(eq(boardDuplications.id, duplicationId), sql`${boardDuplications.status} <> 'completed'`))
          .returning({ id: boardDuplications.id });
        if (!failed) return;
        await this.notifier.dispatch(
          [{ accountId: row.accountId, userId: row.userId, type: 'board_duplicated', actorUserId: null, payload: { kind: 'failed', jobId: duplicationId, boardName: row.name, reason: message.slice(0, 300) } }],
          { tx, email: false },
        );
      });
    }
  }

  /** Progress is written outside the copy's transaction, so pollers see it while the copy runs. */
  private async progress(duplicationId: string, phase: Phase, copiedItems?: number): Promise<void> {
    await this.db
      .update(boardDuplications)
      .set({ phase, ...(copiedItems === undefined ? {} : { copiedItems }) })
      .where(eq(boardDuplications.id, duplicationId))
      .catch(() => undefined);
  }

  // ------------------------------------------------------------------ copy

  /**
   * Copies the board in one transaction. With `job`, the duplication row is
   * marked completed and the requester notified in that same transaction.
   */
  async copy(
    auth: AuthContext,
    spec: DuplicateSpec,
    job?: { duplicationId: string; onProgress: (phase: Phase, copiedItems?: number) => Promise<void> },
  ): Promise<DuplicatedBoard> {
    const { sourceBoardId, boardId: copyId, workspaceId, mode } = spec;
    const hidden = await this.boardAccess.hiddenColumnIds(auth, sourceBoardId);
    const [sourceBoard] = await this.db.select().from(boards).where(eq(boards.id, sourceBoardId)).limit(1);
    if (!sourceBoard) throw new PermanentFailure('The board to copy no longer exists');
    const [cols, groupRows, viewRows] = await Promise.all([
      this.db.select().from(columns).where(eq(columns.boardId, sourceBoardId)).orderBy(asc(columns.position)),
      this.db.select().from(groups).where(eq(groups.boardId, sourceBoardId)).orderBy(asc(groups.position)),
      this.db.select().from(boardViews).where(eq(boardViews.boardId, sourceBoardId)).orderBy(asc(boardViews.position)),
    ]);

    // Ids chosen up front: every reference can be remapped before insert.
    const columnIdMap = new Map(cols.map((c) => [c.id, randomUUID()]));
    const groupIdMap = new Map(groupRows.map((g) => [g.id, randomUUID()]));
    const boardIdMap = new Map([[sourceBoardId, copyId]]);
    // Hidden columns' cells are not the copier's to see; files stay with the source
    // items and approval state with the source requests: copies start empty.
    const valueColumnMap = Object.fromEntries(
      cols.filter((c) => !hidden.has(c.id) && c.type !== 'files' && c.type !== 'approval').map((c) => [c.id, columnIdMap.get(c.id)!]),
    );
    const accountId = auth.accountId;

    return this.events.transaction(async (tx) => {
      if (job) {
        // A reclaimed job waits here for a still-running attempt, then finds it done.
        await tx.execute(sql`select pg_advisory_xact_lock(hashtext(${`board-duplicate:${job.duplicationId}`}))`);
        const [current] = await tx.select({ status: boardDuplications.status }).from(boardDuplications).where(eq(boardDuplications.id, job.duplicationId)).limit(1);
        if (current?.status === 'completed') return { id: copyId, name: spec.name, workspaceId };
      }
      await this.limits.assertBoards(tx, accountId);
      // Child rows below carry account_id explicitly; the RLS triggers trust it (0020).
      await tx.execute(sql`select set_config('dayflow.bulk_account_id', ${accountId}, true)`);

      const [copy] = await tx
        .insert(boards)
        .values({
          id: copyId,
          accountId,
          workspaceId,
          name: spec.name,
          description: sourceBoard.description,
          type: sourceBoard.type,
          permissionMode: sourceBoard.permissionMode,
          folderId: workspaceId === sourceBoard.workspaceId ? sourceBoard.folderId : null,
          assignedColumnId: sourceBoard.assignedColumnId ? (columnIdMap.get(sourceBoard.assignedColumnId) ?? null) : null,
          createdByUserId: auth.userId,
        })
        .returning();
      await tx.insert(boardMembers).values({ boardId: copyId, userId: auth.userId, role: 'owner' });

      if (cols.length) {
        await tx.insert(columns).values(
          cols.map((column) => ({
            id: columnIdMap.get(column.id)!,
            boardId: copyId,
            type: column.type,
            scope: column.scope,
            title: column.title,
            // Relation/computed settings reference column (and board) ids.
            settings: remapRelationSettings(column.type, column.settings, columnIdMap, boardIdMap),
            position: column.position,
            width: column.width,
            permissions: column.permissions,
          })),
        );
      }
      if (groupRows.length) {
        await tx.insert(groups).values(
          groupRows.map((group) => ({ id: groupIdMap.get(group.id)!, boardId: copyId, title: group.title, color: group.color, position: group.position })),
        );
      }
      await tx.insert(boardViews).values(
        viewRows.length
          ? viewRows.map((view) => ({
              boardId: copyId,
              type: view.type,
              name: view.name,
              config: remapViewConfig(view.config, columnIdMap, groupIdMap),
              isDefault: view.isDefault,
              position: view.position,
              createdByUserId: auth.userId,
            }))
          : [{ boardId: copyId, type: 'table' as const, name: 'Main Table', isDefault: true, position: 1, createdByUserId: auth.userId }],
      );

      if (mode !== 'structure') {
        await job?.onProgress('items', 0);
        const copied = await this.copyItems(tx, accountId, auth.userId, sourceBoardId, copyId, groupIdMap);
        await job?.onProgress('values', copied);
        await tx.execute(sql`
          insert into column_values (account_id, item_id, column_id, value, updated_by_user_id)
          select ${accountId}::uuid, m.new_id, cm.value::uuid, v.value, ${auth.userId}::uuid
          from column_values v
          join dup_item_map m on m.old_id = v.item_id
          join jsonb_each_text(${JSON.stringify(valueColumnMap)}::jsonb) cm on cm.key::uuid = v.column_id`);

        const mapRows = rowsOf(await tx.execute(sql`select old_id, new_id from dup_item_map`));
        const itemIdMap = new Map(mapRows.map((r) => [String(r.old_id), String(r.new_id)]));
        await copyBoardLinks(tx, accountId, auth.userId, itemIdMap, columnIdMap);

        if (mode === 'items_and_updates') {
          await job?.onProgress('updates', copied);
          await this.copyUpdates(tx, accountId, sourceBoardId, copyId);
        }
      }

      await job?.onProgress('finishing');
      // Workflows, item types and agile settings follow the columns.
      await copyAgileConfig(tx, sourceBoardId, copyId, columnIdMap);

      // One activity row and one event for the whole copy — never one per item.
      await tx.insert(activityLog).values({
        boardId: copyId,
        actorUserId: auth.userId,
        event: 'board_created',
        payload: { name: copy.name, duplicatedFrom: sourceBoardId, mode },
      });
      await this.events.record(tx, auth, {
        type: 'board.created',
        boardId: copyId,
        payload: { name: copy.name, workspaceId, duplicatedFrom: sourceBoardId },
      });

      if (job) {
        const [{ n }] = rowsOf(await tx.execute(sql`select count(*)::int as n from items where board_id = ${copyId}`)) as Array<{ n: number }>;
        await tx
          .update(boardDuplications)
          .set({ status: 'completed', phase: null, copiedItems: Number(n), failureReason: null, completedAt: new Date() })
          .where(eq(boardDuplications.id, job.duplicationId));
        await this.notifier.dispatch(
          [{ accountId, userId: auth.userId, type: 'board_duplicated', actorUserId: null, payload: { kind: 'completed', jobId: job.duplicationId, boardId: copyId, boardName: copy.name } }],
          { tx, email: false },
        );
      }
      return { id: copy.id, name: copy.name, workspaceId };
    });
  }

  /**
   * Live items and subitems in one `INSERT … SELECT` through a temp id map
   * (`dup_item_map`, dropped at commit). Subitems whose parent is not live
   * are skipped. Returns the number of items copied.
   */
  private async copyItems(tx: Executor, accountId: string, userId: string, sourceBoardId: string, copyId: string, groupIdMap: Map<string, string>): Promise<number> {
    await tx.execute(sql`create temp table dup_item_map (old_id uuid primary key, new_id uuid not null) on commit drop`);
    await tx.execute(sql`
      insert into dup_item_map (old_id, new_id)
      select i.id, gen_random_uuid() from items i
      where i.board_id = ${sourceBoardId} and i.archived_at is null and i.trashed_at is null
        and (i.parent_item_id is null or exists (
          select 1 from items p where p.id = i.parent_item_id and p.archived_at is null and p.trashed_at is null))`);
    const inserted = await tx.execute(sql`
      insert into items (id, account_id, board_id, group_id, parent_item_id, name, position, serial, created_by_user_id, updated_by_user_id)
      select m.new_id, ${accountId}::uuid, ${copyId}::uuid, gm.value::uuid, pm.new_id, i.name, i.position, i.serial, ${userId}::uuid, ${userId}::uuid
      from dup_item_map m
      join items i on i.id = m.old_id
      join jsonb_each_text(${JSON.stringify(Object.fromEntries(groupIdMap))}::jsonb) gm on gm.key::uuid = i.group_id
      left join dup_item_map pm on pm.old_id = i.parent_item_id`);
    return (inserted as { rowCount?: number }).rowCount ?? 0;
  }

  /** Updates and their replies, set-based like items (`dup_update_map`). */
  private async copyUpdates(tx: Executor, accountId: string, sourceBoardId: string, copyId: string): Promise<void> {
    await tx.execute(sql`create temp table dup_update_map (old_id uuid primary key, new_id uuid not null) on commit drop`);
    // Board-level updates and updates on copied items; replies only when their parent is copied too.
    await tx.execute(sql`
      insert into dup_update_map (old_id, new_id)
      select u.id, gen_random_uuid() from updates u
      where u.board_id = ${sourceBoardId}
        and (u.item_id is null or exists (select 1 from dup_item_map m where m.old_id = u.item_id))
        and (u.parent_id is null or exists (
          select 1 from updates p where p.id = u.parent_id
            and (p.item_id is null or exists (select 1 from dup_item_map m where m.old_id = p.item_id))))`);
    await tx.execute(sql`
      insert into updates (id, account_id, board_id, item_id, author_user_id, parent_id, body, body_text, mentioned_user_ids, created_at, edited_at)
      select um.new_id, ${accountId}::uuid, ${copyId}::uuid, im.new_id, u.author_user_id, pm.new_id, u.body, u.body_text, u.mentioned_user_ids, u.created_at, u.edited_at
      from dup_update_map um
      join updates u on u.id = um.old_id
      left join dup_item_map im on im.old_id = u.item_id
      left join dup_update_map pm on pm.old_id = u.parent_id`);
  }
}

/** A failure retrying cannot fix (lost access, source gone). */
class PermanentFailure extends Error {}

function present(row: typeof boardDuplications.$inferSelect): DuplicationStatus {
  return {
    jobId: row.id,
    boardId: row.boardId,
    sourceBoardId: row.sourceBoardId,
    name: row.name,
    workspaceId: row.workspaceId,
    mode: row.mode,
    status: row.status as DuplicationStatus['status'],
    phase: row.phase,
    totalItems: row.totalItems,
    copiedItems: row.copiedItems,
    failureReason: row.failureReason,
    createdAt: row.createdAt.toISOString(),
    completedAt: row.completedAt?.toISOString() ?? null,
  };
}
