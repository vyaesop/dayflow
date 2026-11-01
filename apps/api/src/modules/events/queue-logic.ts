import { createHash, timingSafeEqual } from 'node:crypto';

/**
 * Pure decision logic behind the job queue and realtime resume, kept free of
 * I/O so it can be unit tested exhaustively.
 */

/** Longest wait between two attempts of one job. */
export const MAX_BACKOFF_MS = 60 * 60 * 1000;

/**
 * Delay before retrying after the `attempt`-th failure (1-based):
 * `base · 2^(attempt-1)`, capped at an hour, with up to ±20% jitter so a
 * burst of jobs that failed together (a mail provider outage) does not retry
 * in lockstep. `random` is injectable for deterministic tests.
 */
export function backoffDelayMs(attempt: number, baseMs: number, random: () => number = Math.random): number {
  const exponent = Math.max(0, Math.min(attempt - 1, 30));
  const raw = Math.min(MAX_BACKOFF_MS, Math.max(0, baseMs) * 2 ** exponent);
  const jitter = 1 + (random() * 0.4 - 0.2);
  return Math.max(0, Math.round(Math.min(MAX_BACKOFF_MS, raw * jitter)));
}

/** What to do with a job whose handler just threw. */
export function afterFailure(attempts: number, maxAttempts: number): 'retry' | 'dead' {
  return attempts >= maxAttempts ? 'dead' : 'retry';
}

// ------------------------------------------------------------------ realtime

/**
 * How a connection that has seen up to `lastSeq` on a board should treat a
 * live event with `seq`:
 * - `skip`    — already delivered (duplicate NOTIFY, replay overlap)
 * - `deliver` — the next one in order (or the connection has no baseline)
 * - `gap`     — earlier events were missed; fetch `from..to` first
 */
export type LiveDecision = { kind: 'skip' } | { kind: 'deliver' } | { kind: 'gap'; from: number; to: number };

export function planLiveDelivery(lastSeq: number | undefined, seq: number): LiveDecision {
  if (lastSeq === undefined) return { kind: 'deliver' };
  if (seq <= lastSeq) return { kind: 'skip' };
  if (seq === lastSeq + 1) return { kind: 'deliver' };
  return { kind: 'gap', from: lastSeq + 1, to: seq - 1 };
}

/**
 * Resume after a reconnect: replay `sinceSeq+1 .. currentSeq` when the gap is
 * small enough, otherwise tell the client to refetch the board (`resync`).
 * A `sinceSeq` ahead of the board (database restored, client confused) also
 * forces a resync.
 */
export type ReplayDecision = { kind: 'none' } | { kind: 'replay'; from: number; to: number } | { kind: 'resync' };

export function planReplay(sinceSeq: number, currentSeq: number, limit: number): ReplayDecision {
  if (!Number.isInteger(sinceSeq) || sinceSeq < 0 || sinceSeq > currentSeq) return { kind: 'resync' };
  if (sinceSeq === currentSeq) return { kind: 'none' };
  if (currentSeq - sinceSeq > limit) return { kind: 'resync' };
  return { kind: 'replay', from: sinceSeq + 1, to: currentSeq };
}

/** True when `rows` hold every seq in `from..to` (purged history means a resync instead). */
export function isContiguous(seqs: number[], from: number, to: number): boolean {
  if (seqs.length !== to - from + 1) return false;
  return seqs.every((seq, index) => seq === from + index);
}

/**
 * Whether a connection should be skipped for an event because it caused it.
 * Modern clients send `X-Client-Id` on writes and the same id when they
 * connect, so only that one connection is skipped and the user's other
 * tabs/devices still receive the change. Writes without a client id (older
 * clients) fall back to the previous rule: skip the actor's connections that
 * did not identify themselves either.
 */
export function isOriginConnection(
  connection: { userId: string; clientId?: string },
  event: { actorUserId: string | null; originClientId: string | null },
): boolean {
  if (event.originClientId) return connection.clientId === event.originClientId;
  return !connection.clientId && !!event.actorUserId && connection.userId === event.actorUserId;
}

// --------------------------------------------------------------- recurring

/** When a recurring job runs: once a day at a UTC wall-clock time, or every N ms. */
export type Recurrence = { dailyAtUtc: string } | { everyMs: number };

/**
 * The most recent occurrence at or before `now`. Enqueueing with that
 * timestamp as the dedupe key makes scheduling idempotent across instances
 * and restarts, and a host that was down at the slot still runs the job once
 * when it comes back.
 */
export function latestOccurrence(recurrence: Recurrence, now: Date): Date {
  if ('everyMs' in recurrence) {
    const every = Math.max(1_000, recurrence.everyMs);
    return new Date(Math.floor(now.getTime() / every) * every);
  }
  const match = /^(\d{1,2}):(\d{2})$/.exec(recurrence.dailyAtUtc);
  if (!match) throw new Error(`Invalid dailyAtUtc "${recurrence.dailyAtUtc}" (want HH:MM)`);
  const [hours, minutes] = [Number(match[1]), Number(match[2])];
  if (hours > 23 || minutes > 59) throw new Error(`Invalid dailyAtUtc "${recurrence.dailyAtUtc}"`);
  const today = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), hours, minutes);
  return new Date(today <= now.getTime() ? today : today - 24 * 60 * 60 * 1000);
}

// ------------------------------------------------------------------ secrets

/**
 * Constant-time comparison of a presented secret with the configured one.
 * Both sides are hashed first so the comparison runs over equal-length
 * buffers and leaks neither content nor length through timing.
 */
export function secretsMatch(presented: string | undefined, expected: string | undefined): boolean {
  if (!presented || !expected) return false;
  const a = createHash('sha256').update(presented).digest();
  const b = createHash('sha256').update(expected).digest();
  return timingSafeEqual(a, b);
}

/** Extracts the token from `Authorization: Bearer <token>`. */
export function bearerToken(header: string | string[] | undefined): string | undefined {
  const value = Array.isArray(header) ? header[0] : header;
  if (!value?.startsWith('Bearer ')) return undefined;
  return value.slice(7).trim() || undefined;
}
