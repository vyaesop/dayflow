import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { HttpAdapterHost } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { randomUUID } from 'node:crypto';
import { IncomingMessage } from 'node:http';
import type { Server as HttpServer } from 'node:http';
import { WebSocket, WebSocketServer } from 'ws';
import { parseClientId, type AccessTokenPayload, type AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import { redactEventPayload } from '../access/column-permissions';
import { realtimeFrame, type DomainEvent } from '../events/event-types';
import { EventStream, type AccessSignal, type PresenceSignal } from '../events/event-stream.service';
import { EventsService } from '../events/events.service';
import { isContiguous, isOriginConnection, planLiveDelivery, planReplay } from '../events/queue-logic';
import { normalizeIp } from '../security/cidr';
import { SessionGate, type GateVerdict } from '../security/session-gate.service';
import { PresenceService } from './presence.service';
import { runAsAccount, runWithoutTenant } from '../../db/tenant-scope';

/** How long a connection's hidden-column set for a board is reused before it is recomputed. */
const HIDDEN_TTL_MS = 10_000;
/** Events after which every viewer's hidden-column set for the board is recomputed. */
const PERMISSION_EVENTS = new Set(['column.created', 'column.updated', 'column.deleted', 'board.updated']);
const NOTHING_HIDDEN: ReadonlySet<string> = new Set();

/** Resuming further back than this many events answers `resync` (refetch the board) instead. */
export const REPLAY_LIMIT = 500;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface Connection {
  /** Server-assigned; identifies the socket in presence rows and signals. */
  id: string;
  socket: WebSocket;
  auth: AuthContext;
  /** The app instance's `X-Client-Id`, when it sent one. */
  clientId?: string;
  /** Subscribed boards → last `seq` this connection has been brought up to. */
  boards: Map<string, number | undefined>;
  alive: boolean;
  /** Client address as the HTTP API would see it (honours TRUST_PROXY), for the IP allowlist. */
  ip: string | null;
}

/** WebSocket close codes for access lost mid-connection (the client goes back to login on 4401). */
const CLOSE_UNAUTHORIZED = 4401;
const CLOSE_FORBIDDEN = 4403;

/**
 * Board fan-out over a raw `ws` server mounted at `/v1/realtime`.
 *
 * Protocol (client → server):
 * - `{action:'auth', token, clientId?}` as the first frame (keeps the JWT out
 *   of URLs and logs); answered by `{type:'ready', connectionId}`. A
 *   `?token=` query parameter (plus optional `&clientId=`) is still honoured
 *   for older clients.
 * - `{action:'subscribe', boardId, sinceSeq?}` — start watching a board. With
 *   `sinceSeq`, events after it are replayed first (up to `REPLAY_LIMIT`;
 *   beyond that, or when history was purged, the server answers
 *   `{type:'resync', boardId, seq}` and the client should refetch the board).
 *   Then `{type:'subscribed', boardId, seq}` and `{type:'presence', boardId,
 *   viewers:[…]}` follow.
 * - `{action:'unsubscribe', boardId}`.
 *
 * Server → client: every board event as `{type, boardId, seq, …payload}`
 * (the original `item.created` / `cell.changed` / … shapes, plus `seq`), in
 * gapless `seq` order per board — if a connection would skip a seq, the
 * missing events are loaded from `domain_events` first. Presence arrives as
 * `presence.joined` / `presence.left`.
 *
 * The connection that made a change (matched by `X-Client-Id` on the HTTP
 * write and `clientId` here) does not get it back — its UI already applied
 * it optimistically — but the same user's other tabs and devices do.
 *
 * Access is re-checked like an HTTP request's (`SessionGate`: session not
 * revoked, membership active, IP allowlist) when the connection
 * authenticates, on every subscribe, every `REALTIME_RECHECK_MS`, and at once
 * when an access-change signal arrives (session revoked, member deactivated
 * or removed, allowlist changed — relayed between instances over
 * LISTEN/NOTIFY). A failing connection gets `{type:'error', code}` (code
 * `session_revoked` | `membership_inactive` | `ip_not_allowed`) and is closed
 * with 4401 (4403 for the allowlist).
 *
 * Events reach this gateway from the outbox: via LISTEN/NOTIFY from any
 * instance, or in-process after commit when LISTEN is unavailable (see
 * EventStream).
 */
@Injectable()
export class RealtimeGateway implements OnModuleDestroy {
  private readonly logger = new Logger(RealtimeGateway.name);
  private readonly connections = new Set<Connection>();
  private server: WebSocketServer | null = null;
  private heartbeat: NodeJS.Timeout | null = null;
  private recheckTimer: NodeJS.Timeout | null = null;
  private recheckRunning = false;
  private readonly unlisten: Array<() => void> = [];
  /** Per-board promise chain: fan-out, gap fills and replays for one board never interleave. */
  private readonly chains = new Map<string, Promise<void>>();
  /** `${accountId}:${userId}:${boardId}` → column ids hidden from that user (column view permissions). */
  private readonly hiddenCache = new Map<string, { at: number; hidden: Promise<ReadonlySet<string>> }>();

  constructor(
    private readonly jwt: JwtService,
    private readonly config: ConfigService<Env, true>,
    private readonly stream: EventStream,
    private readonly events: EventsService,
    private readonly presence: PresenceService,
    private readonly boards: BoardContextService,
    private readonly access: BoardAccessService,
    private readonly gate: SessionGate,
    private readonly adapterHost: HttpAdapterHost,
  ) {}

  /** Attaches the WebSocket server to the running HTTP server. */
  attach(httpServer: HttpServer): void {
    if (this.server) return;

    this.server = new WebSocketServer({ noServer: true });
    this.unlisten.push(
      this.stream.onEvents((events) => this.onEvents(events)),
      this.stream.onPresence((signal) => this.onPresence(signal)),
      this.stream.onAccessChange((signal) => this.onAccessChange(signal)),
    );
    void this.stream.start();

    httpServer.on('upgrade', (request, socket, head) => {
      const { pathname, searchParams } = new URL(request.url ?? '/', 'http://localhost');
      if (pathname !== '/v1/realtime') return; // let other upgrade handlers try

      const legacyToken = searchParams.get('token');
      if (!legacyToken) {
        // Preferred flow: upgrade first, authenticate via the first frame.
        this.server!.handleUpgrade(request, socket, head, (ws) => {
          this.awaitFirstFrameAuth(ws, request);
        });
        return;
      }

      void this.authenticate(legacyToken).then((auth) => {
        if (!auth) {
          socket.write('HTTP/1.1 401 Unauthorized\r\n\r\n');
          socket.destroy();
          return;
        }
        this.server!.handleUpgrade(request, socket, head, (ws) => {
          void this.admit(ws, auth, parseClientId(searchParams.get('clientId')), request);
        });
      });
    });

    // Drop connections that stop answering pings; keep presence rows fresh.
    this.heartbeat = setInterval(() => {
      for (const conn of this.connections) {
        if (!conn.alive) {
          conn.socket.terminate();
          void runAsAccount(conn.auth.accountId, () => this.drop(conn));
          continue;
        }
        conn.alive = false;
        conn.socket.ping();
      }
      runWithoutTenant('realtime.presence-heartbeat', () => this.presence.heartbeat()).catch((err) =>
        this.logger.warn(`Presence heartbeat failed: ${(err as Error).message}`),
      );
    }, 30_000);

    const recheckMs = this.config.get('REALTIME_RECHECK_MS', { infer: true }) ?? 60_000;
    this.recheckTimer = setInterval(() => void this.recheckAll(), recheckMs);
    this.recheckTimer.unref?.();

    this.logger.log('Realtime gateway listening on /v1/realtime');
  }

  async onModuleDestroy(): Promise<void> {
    if (this.heartbeat) clearInterval(this.heartbeat);
    if (this.recheckTimer) clearInterval(this.recheckTimer);
    for (const off of this.unlisten) off();
    for (const conn of this.connections) conn.socket.close();
    this.connections.clear();
    this.server?.close();
    await runWithoutTenant('realtime.shutdown', () => this.presence.clearInstance()).catch(() => undefined);
  }

  /** Connections currently subscribed to a board, for diagnostics. */
  subscriberCount(boardId: string): number {
    let n = 0;
    for (const conn of this.connections) {
      if (conn.boards.has(boardId)) n += 1;
    }
    return n;
  }

  // ------------------------------------------------------------------ fan-out

  private onEvents(events: DomainEvent[]): void {
    const ordered = events.filter((e) => e.boardId && e.seq !== null).sort((a, b) => a.seq! - b.seq!);
    for (const event of ordered) {
      // Fan-out reads (gap ranges, hidden columns) see only the event's account.
      this.onBoard(event.boardId!, () => runAsAccount(event.accountId, () => this.fanout(event)));
    }
  }

  private async fanout(event: DomainEvent): Promise<void> {
    const boardId = event.boardId!;
    const seq = event.seq!;
    if (PERMISSION_EVENTS.has(event.type)) this.forgetHidden(boardId);
    const gapCache = new Map<string, Promise<DomainEvent[]>>();
    for (const conn of this.connections) {
      if (conn.auth.accountId !== event.accountId || !conn.boards.has(boardId)) continue;
      const decision = planLiveDelivery(conn.boards.get(boardId), seq);
      if (decision.kind === 'skip') continue;
      if (decision.kind === 'gap') {
        const key = `${decision.from}-${decision.to}`;
        if (!gapCache.has(key)) gapCache.set(key, this.events.boardRange(boardId, decision.from, decision.to));
        for (const missed of await gapCache.get(key)!) this.deliver(conn, missed, await this.hiddenFor(conn, boardId));
      }
      this.deliver(conn, event, await this.hiddenFor(conn, boardId));
      if (conn.boards.has(boardId)) conn.boards.set(boardId, seq);
    }
  }

  /**
   * Sends one event unless this connection caused it, with the cells of
   * columns hidden from this user blanked (`redacted: true`) — never dropped,
   * so the board's seq stays gapless for the client.
   */
  private deliver(conn: Connection, event: DomainEvent, hidden: ReadonlySet<string>): void {
    if (isOriginConnection({ userId: conn.auth.userId, clientId: conn.clientId }, event)) return;
    const payload = redactEventPayload(event.type, event.payload, hidden) as DomainEvent['payload'];
    this.send(conn, realtimeFrame(payload === event.payload ? event : { ...event, payload }));
  }

  /** Column ids hidden from this connection's user on a board (cached briefly). */
  private hiddenFor(conn: Connection, boardId: string): Promise<ReadonlySet<string>> {
    if (conn.auth.role === 'admin') return Promise.resolve(NOTHING_HIDDEN);
    const key = `${conn.auth.accountId}:${conn.auth.userId}:${boardId}`;
    const cached = this.hiddenCache.get(key);
    if (cached && Date.now() - cached.at < HIDDEN_TTL_MS) return cached.hidden;
    const hidden = this.access.hiddenColumnIds(conn.auth, boardId);
    this.hiddenCache.set(key, { at: Date.now(), hidden });
    hidden.catch(() => this.hiddenCache.delete(key));
    return hidden;
  }

  private forgetHidden(boardId: string): void {
    for (const key of this.hiddenCache.keys()) if (key.endsWith(`:${boardId}`)) this.hiddenCache.delete(key);
  }

  private onBoard(boardId: string, work: () => Promise<void>): void {
    const previous = this.chains.get(boardId) ?? Promise.resolve();
    const next = previous
      .then(work)
      .catch((err) => this.logger.warn(`Realtime fan-out for board ${boardId} failed: ${(err as Error).message}`));
    this.chains.set(boardId, next);
    void next.then(() => {
      if (this.chains.get(boardId) === next) this.chains.delete(boardId);
    });
  }

  // ---------------------------------------------------------------- presence

  private onPresence(signal: PresenceSignal): void {
    for (const conn of this.connections) {
      if (conn.id === signal.connectionId) continue;
      if (conn.auth.accountId !== signal.accountId || !conn.boards.has(signal.boardId)) continue;
      if (signal.kind === 'joined') {
        this.send(conn, {
          type: 'presence.joined',
          boardId: signal.boardId,
          user: { userId: signal.userId, fullName: signal.fullName ?? '', avatarUrl: signal.avatarUrl ?? null },
        });
      } else {
        this.send(conn, { type: 'presence.left', boardId: signal.boardId, userId: signal.userId });
      }
    }
  }

  // ------------------------------------------------------------------ access

  /**
   * Runs the SessionGate checks for a connection. On failure the client is
   * told why and disconnected; on success its role is refreshed (a demoted
   * admin stops seeing hidden columns). Returns whether it may continue.
   */
  private async recheck(conn: Connection): Promise<boolean> {
    if (!this.connections.has(conn)) return false;
    let verdict: GateVerdict;
    try {
      verdict = await runAsAccount(conn.auth.accountId, () => this.gate.evaluate(conn.auth, conn.ip));
    } catch (err) {
      // A database hiccup should not disconnect everyone; the next check decides.
      this.logger.warn(`Realtime access check failed: ${(err as Error).message}`);
      return true;
    }
    if (verdict.ok) {
      if (verdict.role && verdict.role !== conn.auth.role) {
        conn.auth = { ...conn.auth, role: verdict.role };
        const prefix = `${conn.auth.accountId}:${conn.auth.userId}:`;
        for (const key of this.hiddenCache.keys()) if (key.startsWith(prefix)) this.hiddenCache.delete(key);
      }
      return true;
    }
    this.send(conn, { type: 'error', code: verdict.code });
    conn.socket.close(verdict.code === 'ip_not_allowed' ? CLOSE_FORBIDDEN : CLOSE_UNAUTHORIZED, verdict.code);
    await runAsAccount(conn.auth.accountId, () => this.drop(conn)).catch(() => undefined);
    return false;
  }

  private onAccessChange(signal: AccessSignal): void {
    for (const conn of this.connections) {
      if (signal.sessionId && conn.auth.sessionId !== signal.sessionId) continue;
      if (signal.userId && conn.auth.userId !== signal.userId) continue;
      if (signal.accountId && conn.auth.accountId !== signal.accountId) continue;
      void this.recheck(conn);
    }
  }

  /** Periodic sweep; one at a time, connections checked sequentially to keep the pool free. */
  private async recheckAll(): Promise<void> {
    if (this.recheckRunning) return;
    this.recheckRunning = true;
    try {
      for (const conn of [...this.connections]) await this.recheck(conn);
    } finally {
      this.recheckRunning = false;
    }
  }

  /** The client address exactly as Express computes `req.ip` (TRUST_PROXY applies). */
  private clientIp(request: IncomingMessage): string | null {
    const app = this.adapterHost?.httpAdapter?.getInstance?.() as { request?: object } | undefined;
    if (app?.request) {
      try {
        const req = Object.create(app.request, {
          headers: { value: request.headers },
          socket: { value: request.socket },
          connection: { value: request.socket },
        }) as { ip?: string };
        return normalizeIp(req.ip);
      } catch {
        // fall through to the socket address
      }
    }
    return normalizeIp(request.socket?.remoteAddress);
  }

  // ------------------------------------------------------------ subscriptions

  private async subscribe(conn: Connection, boardId: string, sinceSeq: number | undefined): Promise<void> {
    if (!UUID.test(boardId)) return;
    if (!(await this.recheck(conn))) return;
    try {
      // Same visibility rules as the HTTP API: private boards stay private.
      await this.boards.visibleBoard(conn.auth, boardId);
    } catch {
      this.send(conn, { type: 'subscribe.error', boardId, message: 'Board not found' });
      return;
    }
    if (!this.connections.has(conn)) return;

    await new Promise<void>((resolve) =>
      this.onBoard(boardId, async () => {
        try {
          await this.catchUp(conn, boardId, sinceSeq);
        } finally {
          resolve();
        }
      }),
    );
    if (!conn.boards.has(boardId)) return;

    const { firstForUser, viewers } = await this.presence.join(conn.id, boardId, conn.auth.userId);
    this.send(conn, { type: 'presence', boardId, viewers });
    if (firstForUser) {
      const me = viewers.find((v) => v.userId === conn.auth.userId) ?? (await this.presence.profile(conn.auth.userId));
      await this.stream.publishPresence({
        kind: 'joined',
        accountId: conn.auth.accountId,
        boardId,
        userId: conn.auth.userId,
        connectionId: conn.id,
        fullName: me.fullName,
        avatarUrl: me.avatarUrl,
      });
    }
  }

  /** Runs on the board's chain, so no live event can slip between the replay and the new baseline. */
  private async catchUp(conn: Connection, boardId: string, sinceSeq: number | undefined): Promise<void> {
    if (!this.connections.has(conn)) return;
    const current = (await this.events.currentSeq(boardId)) ?? 0;
    if (sinceSeq === undefined) {
      conn.boards.set(boardId, current);
      this.send(conn, { type: 'subscribed', boardId, seq: current });
      return;
    }
    const plan = planReplay(sinceSeq, current, REPLAY_LIMIT);
    if (plan.kind === 'replay') {
      const missed = await this.events.boardRange(boardId, plan.from, plan.to);
      if (isContiguous(missed.map((e) => e.seq!), plan.from, plan.to)) {
        const hidden = await this.hiddenFor(conn, boardId);
        for (const event of missed) this.deliver(conn, event, hidden);
        conn.boards.set(boardId, current);
        this.send(conn, { type: 'subscribed', boardId, seq: current, replayed: missed.length });
        return;
      }
    }
    conn.boards.set(boardId, current);
    if (plan.kind === 'none') {
      this.send(conn, { type: 'subscribed', boardId, seq: current, replayed: 0 });
    } else {
      // Too far behind, or history already purged: the client refetches.
      this.send(conn, { type: 'resync', boardId, seq: current });
    }
  }

  private async unsubscribe(conn: Connection, boardId: string): Promise<void> {
    if (!conn.boards.delete(boardId)) return;
    await this.leave(conn, boardId);
  }

  private async leave(conn: Connection, boardId: string): Promise<void> {
    const { lastForUser } = await this.presence.leave(conn.id, boardId, conn.auth.userId);
    if (lastForUser) {
      await this.stream.publishPresence({
        kind: 'left',
        accountId: conn.auth.accountId,
        boardId,
        userId: conn.auth.userId,
        connectionId: conn.id,
      });
    }
  }

  /** Forgets a closed connection and tells its boards it left. */
  private async drop(conn: Connection): Promise<void> {
    if (!this.connections.delete(conn)) return;
    const boards = [...conn.boards.keys()];
    conn.boards.clear();
    for (const boardId of boards) {
      await this.leave(conn, boardId).catch((err) => this.logger.warn(`Presence leave failed: ${(err as Error).message}`));
    }
  }

  // -------------------------------------------------------------- connection

  private async authenticate(token: string | null): Promise<AuthContext | null> {
    if (!token) return null;
    try {
      const payload = await this.jwt.verifyAsync<AccessTokenPayload>(token, {
        secret: this.config.get('JWT_SECRET', { infer: true }),
      });
      if (payload.typ !== 'access' || !payload.acc) return null;
      return { userId: payload.sub, accountId: payload.acc, role: payload.role, ...(payload.sid ? { sessionId: payload.sid } : {}) };
    } catch {
      return null;
    }
  }

  /** An un-credentialed connection gets one frame and five seconds to prove itself. */
  private awaitFirstFrameAuth(socket: WebSocket, request: IncomingMessage): void {
    const deadline = setTimeout(() => socket.close(4401, 'auth timeout'), 5_000);

    socket.once('message', (raw) => {
      clearTimeout(deadline);
      let message: { action?: string; token?: string; clientId?: unknown };
      try {
        message = JSON.parse(raw.toString()) as typeof message;
      } catch {
        socket.close(4401, 'unauthorized');
        return;
      }
      if (message.action !== 'auth' || !message.token) {
        socket.close(4401, 'unauthorized');
        return;
      }
      void this.authenticate(message.token).then((auth) => {
        if (!auth) {
          socket.close(4401, 'unauthorized');
          return;
        }
        if (socket.readyState !== WebSocket.OPEN) return;
        void this.admit(socket, auth, parseClientId(message.clientId), request);
      });
    });

    socket.once('close', () => clearTimeout(deadline));
  }

  /** Registers an authenticated socket once the session, membership and IP allowlist checks pass. */
  private async admit(socket: WebSocket, auth: AuthContext, clientId: string | undefined, request: IncomingMessage): Promise<void> {
    const conn: Connection = { id: randomUUID(), socket, auth, clientId, boards: new Map(), alive: true, ip: this.clientIp(request) };
    this.connections.add(conn);
    if (!(await this.recheck(conn))) return;
    if (socket.readyState !== WebSocket.OPEN) {
      await runAsAccount(conn.auth.accountId, () => this.drop(conn)).catch(() => undefined);
      return;
    }
    this.register(conn, request);
  }

  private register(conn: Connection, request: IncomingMessage): void {
    const socket = conn.socket;

    socket.on('pong', () => {
      conn.alive = true;
    });

    socket.on('message', (raw) => {
      let message: { action?: string; boardId?: unknown; sinceSeq?: unknown };
      try {
        message = JSON.parse(raw.toString()) as typeof message;
      } catch {
        return; // ignore malformed frames
      }
      if (typeof message.boardId !== 'string') return;
      const boardId = message.boardId;
      if (message.action === 'subscribe') {
        const sinceSeq = typeof message.sinceSeq === 'number' ? message.sinceSeq : undefined;
        void runAsAccount(conn.auth.accountId, () => this.subscribe(conn, boardId, sinceSeq)).catch((err) =>
          this.logger.warn(`Subscribe to ${boardId} failed: ${(err as Error).message}`),
        );
      }
      if (message.action === 'unsubscribe') {
        void runAsAccount(conn.auth.accountId, () => this.unsubscribe(conn, boardId)).catch(() => undefined);
      }
    });

    socket.on('close', () => void runAsAccount(conn.auth.accountId, () => this.drop(conn)));
    socket.on('error', () => {
      void runAsAccount(conn.auth.accountId, () => this.drop(conn));
      socket.terminate();
    });

    this.send(conn, { type: 'ready', connectionId: conn.id });

    // A board can be pre-selected on the handshake for a one-frame startup.
    const initial = new URL(request.url ?? '/', 'http://localhost').searchParams.get('boardId');
    if (initial) void runAsAccount(conn.auth.accountId, () => this.subscribe(conn, initial, undefined)).catch(() => undefined);
  }

  private send(conn: Connection, frame: Record<string, unknown>): void {
    if (conn.socket.readyState !== WebSocket.OPEN) return;
    conn.socket.send(JSON.stringify(frame));
  }
}
