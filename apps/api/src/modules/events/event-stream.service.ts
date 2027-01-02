import { Inject, Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, asc, gte, inArray, isNotNull, sql } from 'drizzle-orm';
import { Client } from 'pg';
import type { Env } from '../../config/env';
import { Database, DRIZZLE, listenDatabaseUrl, type Executor } from '../../db/db.module';
import { domainEvents } from '../../db/schema';
import { withRlsBypass } from '../../db/tenant-scope';
import type { CommitBucket } from './commit-scope';
import type { DomainEvent } from './event-types';

/** A viewer arriving at or leaving a board, relayed between API instances. */
export interface PresenceSignal {
  kind: 'joined' | 'left';
  accountId: string;
  boardId: string;
  userId: string;
  /** The connection that caused it, so it can be left out of its own fan-out. */
  connectionId: string;
  fullName?: string;
  avatarUrl?: string | null;
}

/**
 * Someone's access may have shrunk: a session was revoked, a membership
 * deactivated/removed, or an account's IP allowlist changed. Realtime
 * connections matching every given field re-check themselves.
 */
export interface AccessSignal {
  accountId?: string;
  userId?: string;
  sessionId?: string;
}

type Mode = 'idle' | 'listen' | 'local';

const CHANNEL_EVENTS = 'dayflow_events';
const CHANNEL_JOBS = 'dayflow_jobs';
const CHANNEL_PRESENCE = 'dayflow_presence';
const CHANNEL_ACCESS = 'dayflow_access';
/** Without LISTEN the signal is emitted in-process; wait for the caller's transaction to commit first. */
const LOCAL_ACCESS_DELAY_MS = 250;
/** NOTIFY payloads are capped at 8000 bytes; stay well clear. */
const MAX_NOTIFY_BYTES = 7_000;

/**
 * Cross-instance signalling over Postgres LISTEN/NOTIFY.
 *
 * Write paths `pg_notify('dayflow_events', <id>)` inside their transaction —
 * NOTIFY is delivered only on COMMIT, so listeners never see rolled-back
 * changes — and every instance holding a LISTEN connection loads the event
 * rows by id (payloads carry ids only; the 8000-byte limit would not fit an
 * item payload). The same connection carries job wake-ups and presence.
 *
 * LISTEN needs a session-mode connection: `DIRECT_DATABASE_URL` when set,
 * otherwise the primary URL unless it is a Neon (pooled) endpoint. Without
 * one — or while it is reconnecting — events fan out in-process only (from
 * `EventsService.transaction()`'s after-commit hook), which is correct for a
 * single instance; a warning says so.
 */
@Injectable()
export class EventStream implements OnModuleDestroy {
  private readonly logger = new Logger(EventStream.name);
  private mode: Mode = 'idle';
  private client: Client | null = null;
  private starting: Promise<void> | null = null;
  private reconnectTimer: NodeJS.Timeout | null = null;
  private reconnectAttempt = 0;
  private disconnectedAt: Date | null = null;
  private stopped = false;

  private pendingIds = new Set<number>();
  private flushTimer: NodeJS.Timeout | null = null;

  private readonly eventListeners = new Set<(events: DomainEvent[]) => void>();
  private readonly presenceListeners = new Set<(signal: PresenceSignal) => void>();
  private readonly jobListeners = new Set<() => void>();
  private readonly accessListeners = new Set<(signal: AccessSignal) => void>();

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly config: ConfigService<Env, true>,
  ) {}

  /** True while a LISTEN connection is up (cross-instance delivery active). */
  get listening(): boolean {
    return this.mode === 'listen';
  }

  /** Opens the LISTEN connection. Idempotent; called by the gateway and the worker. */
  start(): Promise<void> {
    this.stopped = false;
    this.starting ??= this.connect();
    return this.starting;
  }

  onEvents(listener: (events: DomainEvent[]) => void): () => void {
    this.eventListeners.add(listener);
    return () => this.eventListeners.delete(listener);
  }

  onPresence(listener: (signal: PresenceSignal) => void): () => void {
    this.presenceListeners.add(listener);
    return () => this.presenceListeners.delete(listener);
  }

  onAccessChange(listener: (signal: AccessSignal) => void): () => void {
    this.accessListeners.add(listener);
    return () => this.accessListeners.delete(listener);
  }

  /**
   * Announces an access change to every instance. Pass the transaction the
   * change is made in: NOTIFY is then delivered only on COMMIT. Never throws —
   * realtime connections re-check periodically anyway.
   */
  async publishAccessChange(signal: AccessSignal, exec: Executor = this.db): Promise<void> {
    if (this.mode !== 'listen') {
      setTimeout(() => this.emitAccess(signal), LOCAL_ACCESS_DELAY_MS).unref?.();
      return;
    }
    try {
      await exec.execute(sql`select pg_notify(${CHANNEL_ACCESS}, ${JSON.stringify(signal)})`);
    } catch (err) {
      this.logger.warn(`Access-change notify failed: ${(err as Error).message}`);
    }
  }

  onJobsAvailable(listener: () => void): () => void {
    this.jobListeners.add(listener);
    return () => this.jobListeners.delete(listener);
  }

  /** In-process announcement after COMMIT; skipped when LISTEN will deliver the same thing. */
  afterCommit(bucket: CommitBucket): void {
    if (this.mode === 'listen') return;
    if (bucket.events.length) this.emitEvents(bucket.events);
    if (bucket.jobs) this.emitJobs();
  }

  /** Relays presence to every instance (or just this one without LISTEN). */
  async publishPresence(signal: PresenceSignal): Promise<void> {
    if (this.mode !== 'listen') {
      this.emitPresence(signal);
      return;
    }
    let body = JSON.stringify(signal);
    if (Buffer.byteLength(body) > MAX_NOTIFY_BYTES) body = JSON.stringify({ ...signal, avatarUrl: null, fullName: '' });
    await this.db.execute(sql`select pg_notify(${CHANNEL_PRESENCE}, ${body})`);
  }

  async onModuleDestroy(): Promise<void> {
    this.stopped = true;
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    if (this.flushTimer) clearTimeout(this.flushTimer);
    const client = this.client;
    this.client = null;
    this.mode = 'idle';
    await client?.end().catch(() => undefined);
  }

  // ------------------------------------------------------------------ internals

  private async connect(): Promise<void> {
    const url = listenDatabaseUrl(this.config);
    if (!url) {
      this.mode = 'local';
      this.logger.warn(
        'No session-mode database URL for LISTEN/NOTIFY (pooled Neon URL and no DIRECT_DATABASE_URL): ' +
          'realtime events and job wake-ups stay in-process. Run a single instance or set DIRECT_DATABASE_URL.',
      );
      return;
    }

    const client = new Client({ connectionString: url });
    try {
      await client.connect();
      client.on('notification', (msg) => this.onNotification(msg.channel, msg.payload ?? ''));
      client.on('error', (err) => this.onConnectionLost(client, err));
      client.on('end', () => this.onConnectionLost(client, new Error('connection ended')));
      await client.query(`LISTEN ${CHANNEL_EVENTS}; LISTEN ${CHANNEL_JOBS}; LISTEN ${CHANNEL_PRESENCE}; LISTEN ${CHANNEL_ACCESS}`);
    } catch (err) {
      await client.end().catch(() => undefined);
      this.mode = 'local';
      this.logger.warn(`LISTEN connection failed (${(err as Error).message}); falling back to in-process fan-out`);
      this.scheduleReconnect();
      return;
    }

    this.client = client;
    this.mode = 'listen';
    this.reconnectAttempt = 0;
    if (this.disconnectedAt) {
      const since = this.disconnectedAt;
      this.disconnectedAt = null;
      void this.catchUp(since);
    }
    this.emitJobs();
  }

  private onConnectionLost(client: Client, err: Error): void {
    if (this.client !== client || this.stopped) return;
    this.client = null;
    this.mode = 'local';
    this.disconnectedAt ??= new Date();
    this.logger.warn(`LISTEN connection lost (${err.message}); in-process fan-out until it reconnects`);
    void client.end().catch(() => undefined);
    this.scheduleReconnect();
  }

  private scheduleReconnect(): void {
    if (this.stopped || this.reconnectTimer) return;
    this.reconnectAttempt = Math.min(this.reconnectAttempt + 1, 6);
    const delay = Math.min(30_000, 500 * 2 ** this.reconnectAttempt);
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = null;
      this.starting = this.connect();
    }, delay);
    this.reconnectTimer.unref?.();
  }

  /** Re-announces board events committed while the LISTEN connection was down. */
  private async catchUp(since: Date): Promise<void> {
    try {
      const rows = await withRlsBypass('realtime.catch-up', () =>
        this.db
          .select()
          .from(domainEvents)
          .where(and(gte(domainEvents.createdAt, new Date(since.getTime() - 5_000)), isNotNull(domainEvents.boardId)))
          .orderBy(asc(domainEvents.id))
          .limit(2_000),
      );
      if (rows.length) this.emitEvents(rows as DomainEvent[]);
    } catch (err) {
      this.logger.warn(`Realtime catch-up failed: ${(err as Error).message}`);
    }
  }

  private onNotification(channel: string, payload: string): void {
    if (channel === CHANNEL_JOBS) {
      this.emitJobs();
      return;
    }
    if (channel === CHANNEL_PRESENCE) {
      try {
        this.emitPresence(JSON.parse(payload) as PresenceSignal);
      } catch {
        // malformed — ignore
      }
      return;
    }
    if (channel === CHANNEL_ACCESS) {
      try {
        this.emitAccess(JSON.parse(payload) as AccessSignal);
      } catch {
        // malformed — ignore
      }
      return;
    }
    if (channel === CHANNEL_EVENTS) {
      const id = Number(payload);
      if (!Number.isFinite(id)) return;
      this.pendingIds.add(id);
      // Coalesce a burst (one transaction often records several events) into one read.
      this.flushTimer ??= setTimeout(() => void this.flush(), 5);
    }
  }

  private async flush(): Promise<void> {
    this.flushTimer = null;
    const ids = [...this.pendingIds];
    this.pendingIds = new Set();
    if (ids.length === 0 || this.eventListeners.size === 0) return;
    try {
      // Notified events of every account; the gateway fans out per account.
      const rows = await withRlsBypass('realtime.fan-out', () =>
        this.db.select().from(domainEvents).where(inArray(domainEvents.id, ids)).orderBy(asc(domainEvents.id)),
      );
      this.emitEvents(rows as DomainEvent[]);
    } catch (err) {
      this.logger.warn(`Could not load notified events: ${(err as Error).message}`);
    }
  }

  private emitEvents(events: DomainEvent[]): void {
    for (const listener of this.eventListeners) {
      try {
        listener(events);
      } catch (err) {
        this.logger.warn(`Event listener failed: ${(err as Error).message}`);
      }
    }
  }

  private emitPresence(signal: PresenceSignal): void {
    for (const listener of this.presenceListeners) listener(signal);
  }

  private emitAccess(signal: AccessSignal): void {
    for (const listener of this.accessListeners) {
      try {
        listener(signal);
      } catch (err) {
        this.logger.warn(`Access listener failed: ${(err as Error).message}`);
      }
    }
  }

  private emitJobs(): void {
    for (const listener of this.jobListeners) listener();
  }
}
