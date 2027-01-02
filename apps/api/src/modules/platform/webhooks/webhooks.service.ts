import {
  BadRequestException,
  ForbiddenException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from '@nestjs/common';
import { and, desc, eq, isNull, lt, or, sql } from 'drizzle-orm';
import { randomBytes, randomUUID } from 'node:crypto';
import { Database, DRIZZLE } from '../../../db/db.module';
import { boards, webhookDeliveries, webhooks } from '../../../db/schema';
import type { AuthContext } from '../../../common/auth-context';
import { BoardAccessService } from '../../access/board-access.service';
import { redactEventPayload } from '../../access/column-permissions';
import { EventsService } from '../../events/events.service';
import type { DomainEvent } from '../../events/event-types';
import { JobsService, type JobContext } from '../../events/jobs.service';
import { NotifierService } from '../../notifications/notifier.service';
import { memberAuth } from '../member-auth';
import { platformConfig } from '../platform-config';
import { generateWebhookSecret, SecretBox, signatureHeader, SIGNATURE_HEADER } from './signature';
import { assertHostAllowed, guardedPost, validateTargetUrl, WebhookTargetError, type TargetPolicy } from './ssrf';
import {
  ACCOUNT_EVENT_TYPES,
  isWebhookEventType,
  mapDomainEvent,
  wantsEvent,
  webhookBody,
  WEBHOOK_EVENT_TYPES,
  type MappedEvent,
} from './webhook-events';

export const WEBHOOK_DELIVER_QUEUE = 'webhooks.deliver';
const FANOUT_SUBSCRIBER = 'webhooks.fanout';
const ATTEMPT_LOG_LIMIT = 10;
const MAX_WEBHOOKS_PER_ACCOUNT = 100;

type WebhookRow = typeof webhooks.$inferSelect;
type DeliveryRow = typeof webhookDeliveries.$inferSelect;
type CreatorView = 'inactive' | 'hidden' | { hidden: ReadonlySet<string> };

export interface WebhookInput {
  url: string;
  events: string[];
  boardId?: string | null;
  description?: string | null;
}

export interface WebhookPayload {
  id: string;
  url: string;
  description: string | null;
  boardId: string | null;
  scope: 'account' | 'board';
  events: string[];
  enabled: boolean;
  disabledReason: string | null;
  disabledAt: string | null;
  consecutiveFailures: number;
  lastSuccessAt: string | null;
  lastFailureAt: string | null;
  createdByUserId: string;
  createdAt: string;
}

export interface DeliveryPayload {
  id: string;
  webhookId: string;
  eventId: number | null;
  eventType: string;
  status: string;
  attempts: number;
  lastStatusCode: number | null;
  lastLatencyMs: number | null;
  lastResponse: string | null;
  lastError: string | null;
  attemptLog: unknown;
  isTest: boolean;
  redeliveryOf: string | null;
  createdAt: string;
  completedAt: string | null;
  body?: unknown;
}

/**
 * Webhooks: endpoint management (with monday-style URL challenge on
 * creation), fan-out of domain events into per-webhook deliveries, signed
 * delivery through the job queue with exponential backoff, a delivery log,
 * redelivery, test events, and auto-disable after repeated failures.
 *
 * Visibility: a delivery is only created when the webhook's creator — with
 * their role *now* — can see the event's board. A creator who leaves the
 * account takes their webhooks down with them (disabled as
 * `creator_inactive`).
 */
@Injectable()
export class WebhooksService implements OnModuleInit {
  private readonly logger = new Logger('Webhooks');
  private readonly box: SecretBox;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly jobs: JobsService,
    private readonly notifier: NotifierService,
    private readonly boardAccess: BoardAccessService,
  ) {
    const cfg = platformConfig();
    this.box = new SecretBox(cfg.WEBHOOK_SECRET_KEY || cfg.JWT_SECRET || 'dayflow-dev-webhook-key');
  }

  private get policy(): TargetPolicy {
    const cfg = platformConfig();
    return { httpsOnly: cfg.production, allowPrivate: cfg.allowPrivateTargets };
  }

  onModuleInit(): void {
    const cfg = platformConfig();
    this.events.subscribe(FANOUT_SUBSCRIBER, '*', (event) => this.fanOut(event), {
      when: (event) => mapDomainEvent(event).length > 0,
      maxAttempts: 6,
    });
    this.jobs.register<{ deliveryId: string }>(WEBHOOK_DELIVER_QUEUE, (payload, ctx) => this.deliver(payload.deliveryId, ctx), {
      maxAttempts: cfg.WEBHOOK_MAX_ATTEMPTS,
      backoffMs: cfg.WEBHOOK_RETRY_BASE_MS,
    });
  }

  // ------------------------------------------------------------------ manage

  async create(auth: AuthContext, input: WebhookInput): Promise<WebhookPayload & { secret: string }> {
    const events = this.validateEvents(input.events);
    await this.assertScopeAllowed(auth, input.boardId ?? null);
    if (input.boardId && events.some((e) => ACCOUNT_EVENT_TYPES.has(e as never))) {
      throw new BadRequestException('member.* events are only available on account-scoped webhooks');
    }
    const url = await this.validateUrl(input.url);

    const [{ n }] = await this.db
      .select({ n: sql<number>`count(*)` })
      .from(webhooks)
      .where(eq(webhooks.accountId, auth.accountId));
    if (Number(n) >= MAX_WEBHOOKS_PER_ACCOUNT) throw new BadRequestException(`At most ${MAX_WEBHOOKS_PER_ACCOUNT} webhooks per account`);

    const secret = generateWebhookSecret();
    await this.challenge(url, secret);

    const row = await this.events.transaction(async (tx) => {
      const [created] = await tx
        .insert(webhooks)
        .values({
          accountId: auth.accountId,
          boardId: input.boardId ?? null,
          createdByUserId: auth.userId,
          url,
          description: input.description?.trim() || null,
          events,
          secretCiphertext: this.box.seal(secret),
        })
        .returning();
      await this.events.record(tx, auth, {
        type: 'account.webhook_created',
        payload: { webhookId: created.id, boardId: created.boardId, url, events },
      });
      return created;
    });
    return { ...present(row), secret };
  }

  async list(auth: AuthContext, filter: { boardId?: string }): Promise<WebhookPayload[]> {
    const rows = await this.db
      .select()
      .from(webhooks)
      .where(
        and(
          eq(webhooks.accountId, auth.accountId),
          filter.boardId ? eq(webhooks.boardId, filter.boardId) : undefined,
          auth.role === 'admin' ? undefined : eq(webhooks.createdByUserId, auth.userId),
        ),
      )
      .orderBy(desc(webhooks.createdAt));
    return rows.map(present);
  }

  async get(auth: AuthContext, id: string): Promise<WebhookPayload> {
    return present(await this.owned(auth, id));
  }

  async update(
    auth: AuthContext,
    id: string,
    input: { url?: string; events?: string[]; description?: string | null; enabled?: boolean },
  ): Promise<WebhookPayload> {
    const hook = await this.owned(auth, id);
    const patch: Partial<typeof webhooks.$inferInsert> = { updatedAt: new Date() };
    const changes: string[] = [];
    if (input.events !== undefined) {
      patch.events = this.validateEvents(input.events);
      if (hook.boardId && patch.events.some((e) => ACCOUNT_EVENT_TYPES.has(e as never))) {
        throw new BadRequestException('member.* events are only available on account-scoped webhooks');
      }
      changes.push('events');
    }
    if (input.description !== undefined) {
      patch.description = input.description?.trim() || null;
      changes.push('description');
    }
    if (input.url !== undefined && input.url !== hook.url) {
      patch.url = await this.validateUrl(input.url);
      await this.challenge(patch.url, this.box.open(hook.secretCiphertext));
      changes.push('url');
    }
    if (input.enabled !== undefined && input.enabled !== hook.enabled) {
      if (input.enabled) {
        // The creator must still be able to own it.
        const creator = await memberAuth(this.db, hook.accountId, hook.createdByUserId);
        if (!creator) throw new BadRequestException('The webhook’s creator is no longer an active member; create a new webhook');
        Object.assign(patch, { enabled: true, disabledReason: null, disabledAt: null, consecutiveFailures: 0 });
      } else {
        Object.assign(patch, { enabled: false, disabledReason: 'manual', disabledAt: new Date() });
      }
      changes.push(input.enabled ? 'enabled' : 'disabled');
    }
    const row = await this.events.transaction(async (tx) => {
      const [updated] = await tx.update(webhooks).set(patch).where(eq(webhooks.id, id)).returning();
      if (changes.length) {
        await this.events.record(tx, auth, { type: 'account.webhook_updated', payload: { webhookId: id, changes } });
      }
      return updated;
    });
    return present(row);
  }

  async remove(auth: AuthContext, id: string): Promise<{ ok: true }> {
    const hook = await this.owned(auth, id);
    await this.events.transaction(async (tx) => {
      await tx.delete(webhooks).where(eq(webhooks.id, id));
      await this.events.record(tx, auth, { type: 'account.webhook_deleted', payload: { webhookId: id, url: hook.url } });
    });
    return { ok: true };
  }

  async rotateSecret(auth: AuthContext, id: string): Promise<{ secret: string }> {
    await this.owned(auth, id);
    const secret = generateWebhookSecret();
    await this.events.transaction(async (tx) => {
      await tx.update(webhooks).set({ secretCiphertext: this.box.seal(secret), updatedAt: new Date() }).where(eq(webhooks.id, id));
      await this.events.record(tx, auth, { type: 'account.webhook_updated', payload: { webhookId: id, changes: ['secret'] } });
    });
    return { secret };
  }

  async deliveries(
    auth: AuthContext,
    id: string,
    options: { limit?: number; before?: string; status?: string },
  ): Promise<DeliveryPayload[]> {
    await this.owned(auth, id);
    const limit = Math.min(Math.max(options.limit ?? 50, 1), 200);
    let beforeDate: Date | undefined;
    if (options.before) {
      const [anchor] = await this.db
        .select({ createdAt: webhookDeliveries.createdAt })
        .from(webhookDeliveries)
        .where(and(eq(webhookDeliveries.id, options.before), eq(webhookDeliveries.webhookId, id)))
        .limit(1);
      beforeDate = anchor?.createdAt;
    }
    const rows = await this.db
      .select()
      .from(webhookDeliveries)
      .where(
        and(
          eq(webhookDeliveries.webhookId, id),
          beforeDate ? lt(webhookDeliveries.createdAt, beforeDate) : undefined,
          options.status ? eq(webhookDeliveries.status, options.status) : undefined,
        ),
      )
      .orderBy(desc(webhookDeliveries.createdAt))
      .limit(limit);
    return rows.map((r) => presentDelivery(r));
  }

  async delivery(auth: AuthContext, id: string, deliveryId: string): Promise<DeliveryPayload> {
    await this.owned(auth, id);
    const [row] = await this.db
      .select()
      .from(webhookDeliveries)
      .where(and(eq(webhookDeliveries.id, deliveryId), eq(webhookDeliveries.webhookId, id)))
      .limit(1);
    if (!row) throw new NotFoundException('Delivery not found');
    return presentDelivery(row, true);
  }

  /** Re-sends a past delivery's exact body (freshly signed) as a new delivery. */
  async redeliver(auth: AuthContext, id: string, deliveryId: string): Promise<DeliveryPayload> {
    const hook = await this.owned(auth, id);
    if (!hook.enabled) throw new BadRequestException('Re-enable the webhook before redelivering');
    const [source] = await this.db
      .select()
      .from(webhookDeliveries)
      .where(and(eq(webhookDeliveries.id, deliveryId), eq(webhookDeliveries.webhookId, id)))
      .limit(1);
    if (!source) throw new NotFoundException('Delivery not found');
    const row = await this.db.transaction(async (tx) => {
      const [created] = await tx
        .insert(webhookDeliveries)
        .values({
          webhookId: id,
          eventId: source.eventId,
          eventType: source.eventType,
          body: source.body,
          redeliveryOf: source.id,
          isTest: source.isTest,
        })
        .returning();
      await this.jobs.enqueue(tx, WEBHOOK_DELIVER_QUEUE, { deliveryId: created.id }, { dedupeKey: `webhook:${created.id}` });
      return created;
    });
    return presentDelivery(row);
  }

  /** Sends a `webhook.test` event right away and returns the logged delivery. */
  async sendTest(auth: AuthContext, id: string): Promise<DeliveryPayload> {
    const hook = await this.owned(auth, id);
    const deliveryId = randomUUID();
    const body = webhookBody({
      id: `evt_test_${randomBytes(8).toString('hex')}`,
      type: 'webhook.test',
      webhookId: hook.id,
      accountId: hook.accountId,
      boardId: hook.boardId,
      itemId: null,
      actorUserId: auth.userId,
      occurredAt: new Date(),
      data: { message: 'This is a test event from Dayflow.' },
    });
    await this.db.insert(webhookDeliveries).values({ id: deliveryId, webhookId: hook.id, eventType: 'webhook.test', body, isTest: true });
    await this.attempt(deliveryId, { final: true, countFailures: false });
    const [row] = await this.db.select().from(webhookDeliveries).where(eq(webhookDeliveries.id, deliveryId)).limit(1);
    return presentDelivery(row);
  }

  // ----------------------------------------------------------------- fan-out

  /** Subscriber: turns one domain event into deliveries for every matching, permitted webhook. */
  async fanOut(event: DomainEvent): Promise<void> {
    if (mapDomainEvent(event).length === 0) return;
    const hooks = await this.db
      .select()
      .from(webhooks)
      .where(
        and(
          eq(webhooks.accountId, event.accountId),
          eq(webhooks.enabled, true),
          event.boardId ? or(isNull(webhooks.boardId), eq(webhooks.boardId, event.boardId)) : isNull(webhooks.boardId),
        ),
      );
    if (hooks.length === 0) return;

    const views = new Map<string, CreatorView>();
    for (const hook of hooks) {
      let view = views.get(hook.createdByUserId);
      if (!view) {
        view = await this.creatorView(event, hook.createdByUserId);
        views.set(hook.createdByUserId, view);
      }
      if (view === 'inactive') {
        await this.disable(hook, 'creator_inactive', false);
        continue;
      }
      if (view === 'hidden') continue;
      // Column permissions: the creator only ever receives what they could read.
      const mapped = mapDomainEvent({ ...event, payload: redactEventPayload(event.type, event.payload, view.hidden) as never });
      const wanted = mapped.filter((m) => wantsEvent(hook.events, m.type) && (!ACCOUNT_EVENT_TYPES.has(m.type) || !hook.boardId));
      if (wanted.length) await this.enqueueDeliveries(hook, event, wanted);
    }
  }

  private async creatorView(event: DomainEvent, userId: string): Promise<CreatorView> {
    const auth = await memberAuth(this.db, event.accountId, userId);
    if (!auth) return 'inactive';
    if (!event.boardId) return { hidden: new Set() };
    const [board] = await this.db
      .select({ id: boards.id })
      .from(boards)
      .where(and(eq(boards.id, event.boardId), eq(boards.accountId, event.accountId), this.boardAccess.visibleTo(auth)))
      .limit(1);
    if (board) return { hidden: await this.boardAccess.hiddenColumnIds(auth, event.boardId) };
    // A permanently deleted board can no longer be checked; only admins (who see every board) hear about it.
    const [exists] = await this.db.select({ id: boards.id }).from(boards).where(eq(boards.id, event.boardId)).limit(1);
    return !exists && auth.role === 'admin' ? { hidden: new Set() } : 'hidden';
  }

  private async enqueueDeliveries(hook: WebhookRow, event: DomainEvent, wanted: MappedEvent[]): Promise<void> {
    const cfg = platformConfig();
    await this.db.transaction(async (tx) => {
      for (const m of wanted) {
        const body = webhookBody({
          id: `evt_${event.id}_${m.type.replace('.', '_')}`,
          type: m.type,
          webhookId: hook.id,
          accountId: event.accountId,
          boardId: event.boardId,
          itemId: event.itemId,
          actorUserId: event.actorUserId,
          occurredAt: event.createdAt instanceof Date ? event.createdAt : new Date(event.createdAt),
          data: m.data,
        });
        const [created] = await tx
          .insert(webhookDeliveries)
          .values({ webhookId: hook.id, eventId: event.id, eventType: m.type, body })
          .onConflictDoNothing()
          .returning({ id: webhookDeliveries.id });
        if (!created) continue; // already fanned out (the subscriber job ran twice)
        await this.jobs.enqueue(
          tx,
          WEBHOOK_DELIVER_QUEUE,
          { deliveryId: created.id },
          { dedupeKey: `webhook:${created.id}`, maxAttempts: cfg.WEBHOOK_MAX_ATTEMPTS, backoffMs: cfg.WEBHOOK_RETRY_BASE_MS },
        );
      }
    });
  }

  // ---------------------------------------------------------------- delivery

  /** Job handler: one attempt; throws to let the queue retry with backoff. */
  async deliver(deliveryId: string, ctx: JobContext): Promise<void> {
    const outcome = await this.attempt(deliveryId, { final: ctx.attempt >= ctx.maxAttempts, countFailures: true });
    if (outcome === 'retry') throw new Error(`Webhook delivery ${deliveryId} failed; will retry`);
  }

  private async attempt(
    deliveryId: string,
    options: { final: boolean; countFailures: boolean },
  ): Promise<'done' | 'retry'> {
    const [row] = await this.db
      .select({ delivery: webhookDeliveries, hook: webhooks })
      .from(webhookDeliveries)
      .innerJoin(webhooks, eq(webhooks.id, webhookDeliveries.webhookId))
      .where(eq(webhookDeliveries.id, deliveryId))
      .limit(1);
    if (!row) return 'done'; // webhook deleted
    const { delivery, hook } = row;
    if (delivery.status === 'succeeded' || delivery.status === 'skipped') return 'done';
    if (!hook.enabled && !delivery.isTest) {
      await this.db
        .update(webhookDeliveries)
        .set({ status: 'skipped', lastError: `Webhook disabled (${hook.disabledReason ?? 'manual'})`, completedAt: new Date() })
        .where(eq(webhookDeliveries.id, deliveryId));
      return 'done';
    }

    const started = Date.now();
    let statusCode: number | null = null;
    let response: string | null = null;
    let error: string | null = null;
    let latencyMs = 0;
    try {
      const timestamp = Math.floor(Date.now() / 1000);
      const result = await guardedPost(
        hook.url,
        delivery.body,
        {
          'user-agent': 'Dayflow-Webhooks/1.0',
          'dayflow-event': delivery.eventType,
          'dayflow-delivery': delivery.id,
          'dayflow-webhook-id': hook.id,
          [SIGNATURE_HEADER.toLowerCase()]: signatureHeader(this.box.open(hook.secretCiphertext), delivery.body, timestamp),
        },
        { policy: this.policy, timeoutMs: platformConfig().WEBHOOK_TIMEOUT_MS },
      );
      statusCode = result.statusCode;
      response = result.body;
      latencyMs = result.latencyMs;
    } catch (err) {
      latencyMs = Date.now() - started;
      error = err instanceof WebhookTargetError ? `Blocked: ${err.message}` : err instanceof Error ? err.message : String(err);
    }

    const ok = statusCode !== null && statusCode >= 200 && statusCode < 300;
    const entry = { at: new Date().toISOString(), statusCode, latencyMs, error };
    const log = [...((delivery.attemptLog as unknown[]) ?? []), entry].slice(-ATTEMPT_LOG_LIMIT);
    const finalStatus = ok ? 'succeeded' : options.final ? 'failed' : 'pending';
    await this.db
      .update(webhookDeliveries)
      .set({
        status: finalStatus,
        attempts: sql`${webhookDeliveries.attempts} + 1`,
        lastStatusCode: statusCode,
        lastLatencyMs: latencyMs,
        lastResponse: response,
        lastError: ok ? null : (error ?? `HTTP ${statusCode}`),
        attemptLog: log,
        completedAt: finalStatus === 'pending' ? null : new Date(),
      })
      .where(eq(webhookDeliveries.id, deliveryId));

    if (!options.countFailures) return 'done';
    if (ok) {
      await this.db
        .update(webhooks)
        .set({ consecutiveFailures: 0, lastSuccessAt: new Date() })
        .where(eq(webhooks.id, hook.id));
      return 'done';
    }
    const [counted] = await this.db
      .update(webhooks)
      .set({ consecutiveFailures: sql`${webhooks.consecutiveFailures} + 1`, lastFailureAt: new Date() })
      .where(eq(webhooks.id, hook.id))
      .returning();
    if (counted && counted.enabled && counted.consecutiveFailures >= platformConfig().WEBHOOK_MAX_CONSECUTIVE_FAILURES) {
      await this.disable(counted, 'failures', true);
      await this.db
        .update(webhookDeliveries)
        .set({ status: 'failed', completedAt: new Date() })
        .where(and(eq(webhookDeliveries.id, deliveryId), eq(webhookDeliveries.status, 'pending')));
      return 'done';
    }
    return options.final ? 'done' : 'retry';
  }

  /** Disables once (guarded on `enabled`), records the event and tells the creator. */
  private async disable(hook: WebhookRow, reason: 'failures' | 'creator_inactive', notify: boolean): Promise<void> {
    await this.events.transaction(async (tx) => {
      const [changed] = await tx
        .update(webhooks)
        .set({ enabled: false, disabledReason: reason, disabledAt: new Date(), updatedAt: new Date() })
        .where(and(eq(webhooks.id, hook.id), eq(webhooks.enabled, true)))
        .returning();
      if (!changed) return;
      await this.events.record(
        tx,
        { accountId: hook.accountId, userId: null },
        {
          type: 'account.webhook_disabled',
          payload: { webhookId: hook.id, url: hook.url, reason, consecutiveFailures: changed.consecutiveFailures },
        },
      );
      if (notify) {
        await this.notifier.dispatch(
          [
            {
              accountId: hook.accountId,
              userId: hook.createdByUserId,
              type: 'webhook_disabled',
              actorUserId: null,
              payload: { webhookId: hook.id, url: hook.url, boardId: hook.boardId, failures: changed.consecutiveFailures },
            },
          ],
          { tx },
        );
      }
    });
    this.logger.warn(`Webhook ${hook.id} disabled (${reason})`);
  }

  // ----------------------------------------------------------------- helpers

  private validateEvents(events: string[]): string[] {
    const unique = [...new Set(events)];
    if (unique.length === 0) throw new BadRequestException('Subscribe to at least one event (or "*")');
    for (const e of unique) {
      if (!isWebhookEventType(e)) throw new BadRequestException(`Unknown event "${e}". Known: ${WEBHOOK_EVENT_TYPES.join(', ')}`);
    }
    return unique.includes('*') ? ['*'] : unique;
  }

  private async validateUrl(raw: string): Promise<string> {
    try {
      const url = validateTargetUrl(raw.trim(), this.policy);
      await assertHostAllowed(url.hostname.replace(/^\[|\]$/g, ''), this.policy);
      return url.toString();
    } catch (err) {
      throw new BadRequestException({
        statusCode: 400,
        message: `Webhook URL rejected: ${err instanceof Error ? err.message : String(err)}`,
        code: 'invalid_url',
      });
    }
  }

  private async assertScopeAllowed(auth: AuthContext, boardId: string | null): Promise<void> {
    if (auth.role === 'viewer' || auth.role === 'guest') throw new ForbiddenException('Your role cannot manage webhooks');
    if (!boardId) {
      if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can create account-wide webhooks; pass a boardId');
      return;
    }
    await this.boardAccess.assertVisible(auth, boardId);
  }

  /**
   * monday-style URL verification: POST `{"challenge": "<random>"}` and
   * require the endpoint to echo it back as JSON within the timeout. Proves
   * the receiver exists and opted in before any data is sent to it.
   */
  private async challenge(url: string, secret: string): Promise<void> {
    const challenge = randomBytes(24).toString('base64url');
    const body = JSON.stringify({ challenge, type: 'webhook.challenge' });
    let result: { statusCode: number; body: string };
    try {
      result = await guardedPost(
        url,
        body,
        {
          'user-agent': 'Dayflow-Webhooks/1.0',
          'dayflow-event': 'webhook.challenge',
          [SIGNATURE_HEADER.toLowerCase()]: signatureHeader(secret, body),
        },
        { policy: this.policy, timeoutMs: platformConfig().WEBHOOK_TIMEOUT_MS },
      );
    } catch (err) {
      throw new BadRequestException({
        statusCode: 400,
        message: `URL challenge failed: ${err instanceof Error ? err.message : String(err)}`,
        code: 'challenge_failed',
      });
    }
    let echoed: unknown;
    try {
      echoed = (JSON.parse(result.body) as { challenge?: unknown }).challenge;
    } catch {
      echoed = undefined;
    }
    if (result.statusCode < 200 || result.statusCode >= 300 || echoed !== challenge) {
      throw new BadRequestException({
        statusCode: 400,
        message: `URL challenge failed: the endpoint must answer 2xx with {"challenge": "<the value we sent>"} (got HTTP ${result.statusCode})`,
        code: 'challenge_failed',
      });
    }
  }

  /** A webhook the caller may manage: its creator, or any account admin. */
  private async owned(auth: AuthContext, id: string): Promise<WebhookRow> {
    const [row] = await this.db
      .select()
      .from(webhooks)
      .where(and(eq(webhooks.id, id), eq(webhooks.accountId, auth.accountId)))
      .limit(1);
    if (!row || (row.createdByUserId !== auth.userId && auth.role !== 'admin')) throw new NotFoundException('Webhook not found');
    return row;
  }
}

function present(row: WebhookRow): WebhookPayload {
  return {
    id: row.id,
    url: row.url,
    description: row.description,
    boardId: row.boardId,
    scope: row.boardId ? 'board' : 'account',
    events: row.events,
    enabled: row.enabled,
    disabledReason: row.disabledReason,
    disabledAt: row.disabledAt?.toISOString() ?? null,
    consecutiveFailures: row.consecutiveFailures,
    lastSuccessAt: row.lastSuccessAt?.toISOString() ?? null,
    lastFailureAt: row.lastFailureAt?.toISOString() ?? null,
    createdByUserId: row.createdByUserId,
    createdAt: row.createdAt.toISOString(),
  };
}

function presentDelivery(row: DeliveryRow, withBody = false): DeliveryPayload {
  const out: DeliveryPayload = {
    id: row.id,
    webhookId: row.webhookId,
    eventId: row.eventId,
    eventType: row.eventType,
    status: row.status,
    attempts: row.attempts,
    lastStatusCode: row.lastStatusCode,
    lastLatencyMs: row.lastLatencyMs,
    lastResponse: row.lastResponse,
    lastError: row.lastError,
    attemptLog: row.attemptLog,
    isTest: row.isTest,
    redeliveryOf: row.redeliveryOf,
    createdAt: row.createdAt.toISOString(),
    completedAt: row.completedAt?.toISOString() ?? null,
  };
  if (withBody) {
    try {
      out.body = JSON.parse(row.body);
    } catch {
      out.body = row.body;
    }
  }
  return out;
}
