import { Inject, Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { and, eq, isNull, lt, sql } from 'drizzle-orm';
import { DRIZZLE, type Database } from '../../db/db.module';
import { idempotencyKeys } from '../../db/schema';
import { runAsAccount, withRlsBypass } from '../../db/tenant-scope';
import { JobsService } from '../events/jobs.service';
import { IDEMPOTENCY_MAX_RESPONSE_BYTES, IDEMPOTENCY_STALE_PENDING_MS, IDEMPOTENCY_TTL_MS } from './idempotency.logic';

export const IDEMPOTENCY_PURGE_QUEUE = 'idempotency.purge';

export type Reservation =
  /** First use (or an expired / abandoned key taken over): run the request, then complete(). */
  | { kind: 'proceed'; id: string }
  /** Finished before: answer with the stored response. */
  | { kind: 'replay'; statusCode: number; body: unknown }
  /** Same key, different request. */
  | { kind: 'mismatch' }
  /** The first request with this key is still running. */
  | { kind: 'in_progress' };

/**
 * Storage for `Idempotency-Key`s: one row per (account, user, key) holding
 * the request fingerprint and, once finished, the response. Every query runs
 * under the request's tenant scope (row-level security), and filters on the
 * account and user as well, so keys never collide across users or tenants.
 */
@Injectable()
export class IdempotencyService implements OnModuleInit {
  private readonly logger = new Logger('Idempotency');

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly jobs: JobsService,
  ) {}

  onModuleInit(): void {
    this.jobs.register(IDEMPOTENCY_PURGE_QUEUE, async () => void (await this.purgeExpired()), { maxAttempts: 3, backoffMs: 60_000 });
    this.jobs.schedule(IDEMPOTENCY_PURGE_QUEUE, { everyMs: 60 * 60 * 1000 });
  }

  async reserve(input: { accountId: string; userId: string; key: string; route: string; requestHash: string }): Promise<Reservation> {
    const expiresAt = new Date(Date.now() + IDEMPOTENCY_TTL_MS);
    const [inserted] = await this.db
      .insert(idempotencyKeys)
      .values({ ...input, expiresAt })
      .onConflictDoNothing()
      .returning({ id: idempotencyKeys.id });
    if (inserted) return { kind: 'proceed', id: inserted.id };

    const [row] = await this.db
      .select()
      .from(idempotencyKeys)
      .where(and(eq(idempotencyKeys.accountId, input.accountId), eq(idempotencyKeys.userId, input.userId), eq(idempotencyKeys.key, input.key)))
      .limit(1);
    // Deleted in between (released after a failure, or purged): start over once.
    if (!row) return this.retryInsert(input, expiresAt);

    const now = Date.now();
    if (row.expiresAt.getTime() <= now) {
      // An expired key is a new key.
      return (await this.takeOver(row.id, input, expiresAt, sql`${idempotencyKeys.expiresAt} <= now()`)) ?? { kind: 'in_progress' };
    }
    if (row.requestHash !== input.requestHash) return { kind: 'mismatch' };
    if (row.statusCode !== null) return { kind: 'replay', statusCode: row.statusCode, body: row.responseBody };
    if (now - row.createdAt.getTime() > IDEMPOTENCY_STALE_PENDING_MS) {
      // Its request died without finishing (crash, timeout): nothing was stored, run it again.
      return (
        (await this.takeOver(
          row.id,
          input,
          expiresAt,
          and(
            isNull(idempotencyKeys.statusCode),
            sql`${idempotencyKeys.createdAt} < now() - make_interval(secs => ${IDEMPOTENCY_STALE_PENDING_MS / 1000})`,
          ),
        )) ?? {
          kind: 'in_progress',
        }
      );
    }
    return { kind: 'in_progress' };
  }

  /** Stores the response to replay. */
  async complete(id: string, statusCode: number, body: unknown): Promise<void> {
    const json = body === undefined ? null : body;
    let size = 0;
    try {
      size = Buffer.byteLength(JSON.stringify(json) ?? 'null');
    } catch {
      size = Number.POSITIVE_INFINITY; // not serialisable (a stream): cannot be replayed
    }
    if (size > IDEMPOTENCY_MAX_RESPONSE_BYTES) {
      this.logger.warn(`Response of ${size} bytes is too large to store; releasing idempotency key ${id}`);
      await this.release(id);
      return;
    }
    await this.db.update(idempotencyKeys).set({ statusCode, responseBody: json }).where(eq(idempotencyKeys.id, id));
  }

  /** Forgets a reservation whose request failed, so the same key can be retried. */
  async release(id: string): Promise<void> {
    await this.db.delete(idempotencyKeys).where(and(eq(idempotencyKeys.id, id), isNull(idempotencyKeys.statusCode)));
  }

  /**
   * Deletes expired keys, account by account under that account's own tenant
   * scope. Only the scan for accounts that have expired keys crosses tenants.
   */
  async purgeExpired(): Promise<number> {
    const accounts = await withRlsBypass('idempotency.purge-scan', () =>
      this.db
        .selectDistinct({ accountId: idempotencyKeys.accountId })
        .from(idempotencyKeys)
        .where(lt(idempotencyKeys.expiresAt, sql`now()`))
        .limit(10_000),
    );
    let deleted = 0;
    for (const { accountId } of accounts) {
      const rows = await runAsAccount(accountId, () =>
        this.db
          .delete(idempotencyKeys)
          .where(and(eq(idempotencyKeys.accountId, accountId), lt(idempotencyKeys.expiresAt, sql`now()`)))
          .returning({ id: idempotencyKeys.id }),
      );
      deleted += rows.length;
    }
    if (deleted) this.logger.log(`Purged ${deleted} expired idempotency keys in ${accounts.length} accounts`);
    return deleted;
  }

  private async retryInsert(
    input: { accountId: string; userId: string; key: string; route: string; requestHash: string },
    expiresAt: Date,
  ): Promise<Reservation> {
    const [inserted] = await this.db
      .insert(idempotencyKeys)
      .values({ ...input, expiresAt })
      .onConflictDoNothing()
      .returning({ id: idempotencyKeys.id });
    return inserted ? { kind: 'proceed', id: inserted.id } : { kind: 'in_progress' };
  }

  private async takeOver(
    id: string,
    input: { route: string; requestHash: string },
    expiresAt: Date,
    condition: ReturnType<typeof and> | ReturnType<typeof sql>,
  ): Promise<Reservation | null> {
    const [row] = await this.db
      .update(idempotencyKeys)
      .set({ route: input.route, requestHash: input.requestHash, statusCode: null, responseBody: null, createdAt: new Date(), expiresAt })
      .where(and(eq(idempotencyKeys.id, id), condition))
      .returning({ id: idempotencyKeys.id });
    return row ? { kind: 'proceed', id: row.id } : null;
  }
}
