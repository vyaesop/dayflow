import { Inject, Injectable } from '@nestjs/common';
import { and, asc, eq, gte, lte, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor, type Tx } from '../../db/db.module';
import { boards, domainEvents } from '../../db/schema';
import { runAsAccount } from '../../db/tenant-scope';
import { CommitScope } from './commit-scope';
import type { DomainEvent, DomainEventType, EventActor, EventInput } from './event-types';
import { EventStream } from './event-stream.service';
import { JobsService, rowsOf, type JobContext, type JobDefaults } from './jobs.service';

export type EventHandler<T extends DomainEventType> = (event: DomainEvent<T>, ctx: JobContext) => Promise<void>;

export interface SubscribeOptions<T extends DomainEventType> extends JobDefaults {
  /**
   * Cheap, synchronous pre-filter evaluated while the event is recorded;
   * returning false creates no job at all (e.g. only mentions, only one
   * column type). Must not do I/O.
   */
  when?: (event: DomainEvent<T>) => boolean;
}

interface Subscription {
  name: string;
  types: ReadonlySet<string> | '*';
  when?: (event: DomainEvent) => boolean;
}

/**
 * The event backbone: a transactional outbox plus a typed subscription API.
 *
 * Recording — inside the write's own transaction:
 *
 * ```ts
 * await this.events.transaction(async (tx) => {
 *   const [row] = await tx.update(items)…;
 *   await this.events.record(tx, auth, { type: 'item.updated', boardId, itemId, payload: {…} });
 * });
 * ```
 *
 * The event row, its per-board `seq` and one job per matching subscriber are
 * all written in that transaction, so they exist exactly when the change
 * does. Board-scoped events are then pushed to realtime subscribers (via
 * LISTEN/NOTIFY, or in-process after commit when LISTEN is unavailable).
 *
 * Subscribing — from a module's `onModuleInit`:
 *
 * ```ts
 * this.events.subscribe('automations.evaluate', ['cell.changed', 'item.created'], async (event, ctx) => {
 *   if (isEventOf(event, 'cell.changed')) { … event.payload.columnId … }
 * }, { maxAttempts: 8 });
 * ```
 *
 * Each subscriber gets its own job (queue `event:<name>`) per event, retried
 * with exponential backoff and dead-lettered independently of the others.
 * Delivery is at-least-once and unordered across events: handlers must be
 * idempotent (key side effects on `event.id`, which is stable across
 * retries) and must not assume they see `seq` N before N+1. Subscriptions
 * only see events recorded after they were registered.
 */
@Injectable()
export class EventsService {
  private readonly subscriptions: Subscription[] = [];

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly jobs: JobsService,
    private readonly stream: EventStream,
    private readonly scope: CommitScope,
  ) {}

  /**
   * `db.transaction()` that also announces the events and jobs it recorded
   * in-process right after COMMIT. Use it for every write that records
   * events; a plain transaction still works (LISTEN or the next poll picks
   * the rows up) but loses the fast path on single-instance hosts.
   */
  async transaction<T>(fn: (tx: Tx) => Promise<T>): Promise<T> {
    const { result, bucket } = await this.scope.run(() => this.db.transaction(fn));
    if (bucket.events.length || bucket.jobs) this.stream.afterCommit(bucket);
    return result;
  }

  /**
   * Appends one event to the outbox on `tx`. For board-scoped events the
   * board's `event_seq` is incremented in the same statement, which holds the
   * board row lock until commit — that is what makes the per-board sequence
   * gapless and commit-ordered.
   */
  async record<T extends DomainEventType>(tx: Executor, actor: EventActor, input: EventInput<T>): Promise<DomainEvent<T>> {
    const boardId = input.boardId ?? null;
    const via = !actor.via
      ? undefined
      : 'formId' in actor.via
        ? { formId: actor.via.formId }
        : { automationId: actor.via.automationId, depth: actor.via.depth };
    const payload = via ? { ...(input.payload as object), via } : (input.payload ?? {});
    if (via && boardId) {
      // Activity rows written earlier in this transaction get the same
      // attribution (`created_at` defaults to now(), the transaction start).
      await tx.execute(sql`
        update activity_log set payload = payload || jsonb_build_object('via', ${JSON.stringify(via)}::jsonb)
        where board_id = ${boardId} and created_at = now()
          and actor_user_id is not distinct from ${actor.userId} and not (payload ? 'via')`);
    }
    const res = await tx.execute(sql`
      with b as (
        update ${boards} set event_seq = event_seq + 1 where id = ${boardId} returning event_seq
      ), e as (
        insert into ${domainEvents} (account_id, board_id, item_id, seq, type, payload, actor_user_id, origin_client_id)
        values (
          ${actor.accountId}, ${boardId}, ${input.itemId ?? null}, (select event_seq from b), ${input.type},
          ${JSON.stringify(payload)}::jsonb, ${actor.userId}, ${actor.clientId ?? null}
        )
        returning *
      )
      select e.*, pg_notify('dayflow_events', e.id::text) from e`);
    const event = toDomainEvent<T>(rowsOf(res)[0]);
    this.scope.noteEvent(event);

    const matching = this.subscriptions.filter(
      (s) => (s.types === '*' || s.types.has(event.type)) && (!s.when || s.when(event)),
    );
    if (matching.length) {
      await this.jobs.enqueueMany(
        tx,
        matching.map((s) => ({ queue: `event:${s.name}`, payload: { eventId: event.id }, dedupeKey: `event:${s.name}:${event.id}` })),
      );
    }
    return event;
  }

  /** Records several events in order on the same transaction. */
  async recordAll(tx: Executor, actor: EventActor, inputs: EventInput[]): Promise<DomainEvent[]> {
    const out: DomainEvent[] = [];
    for (const input of inputs) out.push(await this.record(tx, actor, input));
    return out;
  }

  /**
   * Registers a durable handler for event types. `name` is the stable
   * subscriber id (it names the job queue, so renaming it orphans queued
   * jobs). Call during module init, before the app serves requests.
   */
  subscribe<T extends DomainEventType>(
    name: string,
    types: readonly T[] | '*',
    handler: EventHandler<T>,
    options: SubscribeOptions<T> = {},
  ): void {
    if (this.subscriptions.some((s) => s.name === name)) throw new Error(`Event subscriber "${name}" already exists`);
    this.subscriptions.push({
      name,
      types: types === '*' ? '*' : new Set<string>(types),
      when: options.when as ((event: DomainEvent) => boolean) | undefined,
    });
    this.jobs.register<{ eventId: number }>(
      `event:${name}`,
      async ({ eventId }, ctx) => {
        const [row] = await this.db.select().from(domainEvents).where(eq(domainEvents.id, Number(eventId))).limit(1);
        if (!row) return; // purged by retention — nothing left to deliver
        // The handler sees only the event's account (row-level security).
        await runAsAccount(row.accountId, () => handler(row as DomainEvent<T>, ctx));
      },
      { maxAttempts: options.maxAttempts, backoffMs: options.backoffMs },
    );
  }

  /** The board's latest assigned sequence number (0 for a board with no events yet). */
  async currentSeq(boardId: string): Promise<number | null> {
    const [row] = await this.db.select({ seq: boards.eventSeq }).from(boards).where(eq(boards.id, boardId)).limit(1);
    return row ? Number(row.seq) : null;
  }

  /** Board events with `from <= seq <= to`, in order. */
  async boardRange(boardId: string, from: number, to: number): Promise<DomainEvent[]> {
    const rows = await this.db
      .select()
      .from(domainEvents)
      .where(and(eq(domainEvents.boardId, boardId), gte(domainEvents.seq, from), lte(domainEvents.seq, to)))
      .orderBy(asc(domainEvents.seq));
    return rows as DomainEvent[];
  }
}

function toDomainEvent<T extends DomainEventType>(row: Record<string, unknown> | undefined): DomainEvent<T> {
  if (!row) throw new Error('domain event insert returned no row');
  return {
    id: Number(row.id),
    accountId: String(row.account_id),
    boardId: (row.board_id as string | null) ?? null,
    itemId: (row.item_id as string | null) ?? null,
    seq: row.seq === null || row.seq === undefined ? null : Number(row.seq),
    type: row.type as T,
    payload: row.payload as DomainEvent<T>['payload'],
    actorUserId: (row.actor_user_id as string | null) ?? null,
    originClientId: (row.origin_client_id as string | null) ?? null,
    createdAt: row.created_at instanceof Date ? row.created_at : new Date(String(row.created_at)),
  };
}
