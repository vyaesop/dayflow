import { Inject, Injectable, Logger } from '@nestjs/common';
import { and, eq, sql } from 'drizzle-orm';
import { hostname } from 'node:os';
import { randomBytes } from 'node:crypto';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { withRlsBypass } from '../../db/tenant-scope';
import { jobs } from '../../db/schema';
import { afterFailure, backoffDelayMs, latestOccurrence, type Recurrence } from './queue-logic';
import { CommitScope } from './commit-scope';

export interface JobContext {
  jobId: number;
  queue: string;
  /** 1-based attempt number of this run. */
  attempt: number;
  maxAttempts: number;
}

export type JobHandler<P = Record<string, unknown>> = (payload: P, ctx: JobContext) => Promise<void>;

export interface JobDefaults {
  /** Attempts before the job is dead-lettered (default 5). */
  maxAttempts?: number;
  /** Base of the exponential backoff in ms (default 5s → 5s, 10s, 20s, …, capped at 1h). */
  backoffMs?: number;
}

export interface EnqueueOptions extends JobDefaults {
  /** Earliest run time (default now). */
  runAt?: Date;
  /** Idempotency key: enqueueing the same key twice keeps the first job. */
  dedupeKey?: string;
}

export interface DrainResult {
  claimed: number;
  succeeded: number;
  retried: number;
  dead: number;
}

interface ClaimedJob {
  id: number;
  queue: string;
  payload: Record<string, unknown>;
  attempts: number;
  maxAttempts: number;
  backoffMs: number;
}

/** How long a claimed job stays locked before another worker may take it over. */
const LOCK_MS = 5 * 60 * 1000;

/**
 * The Postgres job queue: enqueue (inside the caller's transaction, so a job
 * exists only if the work that asked for it committed), handler registry,
 * claiming with `FOR UPDATE SKIP LOCKED`, retries with exponential backoff
 * and dead-lettering, plus idempotent recurring schedules.
 *
 * Delivery is at-least-once: a worker can crash after a handler's side effect
 * and before it marks the job done, and the job then runs again once its lock
 * expires. Handlers must therefore be idempotent — check-then-act on a
 * durable marker (see `notifications.email_sent_at`) or use natural keys.
 *
 * Who runs jobs: the in-process `JobWorker` loop on long-running hosts,
 * `npm run worker` as a dedicated process, and `/v1/internal/jobs/drain`
 * (Vercel Cron) on serverless. All three call `drain()`.
 */
@Injectable()
export class JobsService {
  private readonly logger = new Logger(JobsService.name);
  private readonly handlers = new Map<string, { handler: JobHandler; defaults: Required<JobDefaults> }>();
  private readonly recurring: Array<{ queue: string; recurrence: Recurrence; lastSlot: number }> = [];
  readonly workerId = `${hostname()}:${process.pid}:${randomBytes(3).toString('hex')}`;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly scope: CommitScope,
  ) {}

  /** Registers the handler for `queue`. Call from `onModuleInit`. */
  register<P = Record<string, unknown>>(queue: string, handler: JobHandler<P>, defaults: JobDefaults = {}): void {
    if (this.handlers.has(queue)) throw new Error(`A handler for queue "${queue}" is already registered`);
    this.handlers.set(queue, {
      // Payloads are JSON written by enqueue(); the handler owns their shape.
      handler: handler as unknown as JobHandler,
      defaults: { maxAttempts: defaults.maxAttempts ?? 5, backoffMs: defaults.backoffMs ?? 5_000 },
    });
  }

  hasHandler(queue: string): boolean {
    return this.handlers.has(queue);
  }

  /**
   * Runs `queue` on a recurrence (e.g. `{ dailyAtUtc: '04:10' }`). Each
   * occurrence is enqueued once across all instances via its dedupe key, so
   * schedules work the same on a long-running host and on serverless.
   */
  schedule(queue: string, recurrence: Recurrence): void {
    latestOccurrence(recurrence, new Date()); // validate eagerly
    this.recurring.push({ queue, recurrence, lastSlot: 0 });
  }

  /** Enqueues one job on `exec` — pass the request's transaction to make it atomic with the change. */
  async enqueue(exec: Executor, queue: string, payload: Record<string, unknown> = {}, options: EnqueueOptions = {}): Promise<number | null> {
    const [id] = await this.enqueueMany(exec, [{ queue, payload, ...options }]);
    return id ?? null;
  }

  async enqueueMany(
    exec: Executor,
    rows: Array<{ queue: string; payload?: Record<string, unknown> } & EnqueueOptions>,
  ): Promise<number[]> {
    if (rows.length === 0) return [];
    const inserted = await exec
      .insert(jobs)
      .values(
        rows.map((row) => {
          const defaults = this.handlers.get(row.queue)?.defaults;
          return {
            queue: row.queue,
            payload: row.payload ?? {},
            runAt: row.runAt ?? new Date(),
            maxAttempts: row.maxAttempts ?? defaults?.maxAttempts ?? 5,
            backoffMs: row.backoffMs ?? defaults?.backoffMs ?? 5_000,
            dedupeKey: row.dedupeKey ?? null,
          };
        }),
      )
      .onConflictDoNothing()
      .returning({ id: jobs.id });
    if (inserted.length) {
      // NOTIFY is transactional: workers listening elsewhere wake on commit.
      await exec.execute(sql`select pg_notify('dayflow_jobs', '')`);
      this.scope.noteJobs();
    }
    return inserted.map((r) => r.id);
  }

  /** Enqueues the latest occurrence of every recurring schedule that is not queued yet. */
  async enqueueDueRecurring(now = new Date()): Promise<void> {
    for (const entry of this.recurring) {
      const slot = latestOccurrence(entry.recurrence, now).getTime();
      if (slot <= entry.lastSlot) continue;
      await this.enqueue(this.db, entry.queue, {}, { runAt: new Date(slot), dedupeKey: `${entry.queue}@${new Date(slot).toISOString()}` });
      entry.lastSlot = slot;
    }
  }

  /**
   * Claims and runs due jobs until none are left, `maxJobs` have been
   * claimed, or `deadline` passes. Safe to call concurrently from any number
   * of processes.
   */
  async drain(options: { maxJobs?: number; concurrency?: number; deadline?: number; workerId?: string } = {}): Promise<DrainResult> {
    // The queue spans every account. Event subscribers narrow back to the
    // event's account (EventsService.subscribe); other handlers run bypassed.
    return withRlsBypass('jobs.worker', () => this.drainBatches(options));
  }

  private async drainBatches(options: { maxJobs?: number; concurrency?: number; deadline?: number; workerId?: string }): Promise<DrainResult> {
    const result: DrainResult = { claimed: 0, succeeded: 0, retried: 0, dead: 0 };
    const maxJobs = options.maxJobs ?? 100;
    const concurrency = Math.max(1, options.concurrency ?? 5);
    const workerId = options.workerId ?? this.workerId;
    await this.enqueueDueRecurring().catch((err) => this.logger.warn(`Recurring schedule failed: ${errorMessage(err)}`));

    while (result.claimed < maxJobs && (!options.deadline || Date.now() < options.deadline)) {
      const batch = await this.claim(workerId, Math.min(concurrency, maxJobs - result.claimed));
      if (batch.length === 0) break;
      result.claimed += batch.length;
      const outcomes = await Promise.all(batch.map((job) => this.run(job, workerId)));
      for (const outcome of outcomes) result[outcome] += 1;
    }
    return result;
  }

  private async claim(workerId: string, limit: number): Promise<ClaimedJob[]> {
    // A `running` row whose lock expired belongs to a worker that died
    // mid-job; it is reclaimed like a due one (and the attempt counts).
    const res = await this.db.execute<Record<string, unknown>>(sql`
      with due as (
        select id from ${jobs}
        where (status = 'pending' and run_at <= now())
           or (status = 'running' and locked_until < now())
        order by run_at, id
        limit ${limit}
        for update skip locked
      )
      update ${jobs} j
      set status = 'running',
          locked_by = ${workerId},
          locked_until = now() + (${LOCK_MS} * interval '1 millisecond'),
          attempts = j.attempts + 1,
          updated_at = now()
      from due
      where j.id = due.id
      returning j.id, j.queue, j.payload, j.attempts, j.max_attempts, j.backoff_ms`);
    return rowsOf(res).map((r) => ({
      id: Number(r.id),
      queue: String(r.queue),
      payload: (r.payload ?? {}) as Record<string, unknown>,
      attempts: Number(r.attempts),
      maxAttempts: Number(r.max_attempts),
      backoffMs: Number(r.backoff_ms),
    }));
  }

  private async run(job: ClaimedJob, workerId: string): Promise<'succeeded' | 'retried' | 'dead'> {
    const entry = this.handlers.get(job.queue);
    try {
      if (!entry) throw new Error(`No handler registered for queue "${job.queue}"`);
      await entry.handler(job.payload, { jobId: job.id, queue: job.queue, attempt: job.attempts, maxAttempts: job.maxAttempts });
      await this.db
        .update(jobs)
        .set({ status: 'done', completedAt: new Date(), updatedAt: new Date(), lockedBy: null, lockedUntil: null, lastError: null })
        .where(and(eq(jobs.id, job.id), eq(jobs.lockedBy, workerId)));
      return 'succeeded';
    } catch (err) {
      const message = errorMessage(err).slice(0, 2_000);
      const verdict = afterFailure(job.attempts, job.maxAttempts);
      const runAt = new Date(Date.now() + backoffDelayMs(job.attempts, job.backoffMs));
      await this.db
        .update(jobs)
        .set({
          status: verdict === 'dead' ? 'dead' : 'pending',
          ...(verdict === 'retry' ? { runAt } : {}),
          lastError: message,
          lockedBy: null,
          lockedUntil: null,
          updatedAt: new Date(),
        })
        .where(and(eq(jobs.id, job.id), eq(jobs.lockedBy, workerId)));
      const line = `Job ${job.id} (${job.queue}) attempt ${job.attempts}/${job.maxAttempts} failed: ${message}`;
      if (verdict === 'dead') this.logger.error(`${line} — dead-lettered`);
      else this.logger.warn(line);
      return verdict === 'dead' ? 'dead' : 'retried';
    }
  }
}

export function rowsOf(result: unknown): Array<Record<string, unknown>> {
  if (Array.isArray(result)) return result as Array<Record<string, unknown>>;
  return ((result as { rows?: Array<Record<string, unknown>> })?.rows ?? []) as Array<Record<string, unknown>>;
}

function errorMessage(err: unknown): string {
  return err instanceof Error ? err.message : String(err);
}
