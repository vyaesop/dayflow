import { describe, expect, it } from 'vitest';
import {
  afterFailure,
  backoffDelayMs,
  bearerToken,
  isContiguous,
  isOriginConnection,
  latestOccurrence,
  MAX_BACKOFF_MS,
  planLiveDelivery,
  planReplay,
  secretsMatch,
} from './queue-logic';

const noJitter = () => 0.5; // random() = 0.5 → jitter factor exactly 1

describe('backoffDelayMs', () => {
  it('doubles from the base delay on every attempt', () => {
    expect([1, 2, 3, 4, 5].map((n) => backoffDelayMs(n, 1_000, noJitter))).toEqual([1_000, 2_000, 4_000, 8_000, 16_000]);
  });

  it('caps at an hour, even for absurd attempt counts', () => {
    expect(backoffDelayMs(40, 5_000, noJitter)).toBe(MAX_BACKOFF_MS);
    expect(backoffDelayMs(1_000, 5_000, () => 0.999)).toBeLessThanOrEqual(MAX_BACKOFF_MS);
  });

  it('jitters within ±20%', () => {
    expect(backoffDelayMs(3, 1_000, () => 0)).toBe(3_200);
    expect(backoffDelayMs(3, 1_000, () => 1)).toBe(4_800);
  });

  it('never goes negative', () => {
    expect(backoffDelayMs(0, -5, noJitter)).toBe(0);
  });
});

describe('afterFailure', () => {
  it('retries until the attempt budget is spent, then dead-letters', () => {
    expect(afterFailure(1, 3)).toBe('retry');
    expect(afterFailure(2, 3)).toBe('retry');
    expect(afterFailure(3, 3)).toBe('dead');
    expect(afterFailure(4, 3)).toBe('dead'); // reclaimed after a crash past the budget
  });
});

describe('planLiveDelivery', () => {
  it('delivers the next seq and skips duplicates', () => {
    expect(planLiveDelivery(4, 5)).toEqual({ kind: 'deliver' });
    expect(planLiveDelivery(5, 5)).toEqual({ kind: 'skip' });
    expect(planLiveDelivery(5, 3)).toEqual({ kind: 'skip' });
  });

  it('asks for the missing range when seqs were skipped', () => {
    expect(planLiveDelivery(4, 8)).toEqual({ kind: 'gap', from: 5, to: 7 });
  });

  it('delivers anything to a connection without a baseline', () => {
    expect(planLiveDelivery(undefined, 42)).toEqual({ kind: 'deliver' });
  });
});

describe('planReplay', () => {
  it('replays the missed window', () => {
    expect(planReplay(10, 13, 500)).toEqual({ kind: 'replay', from: 11, to: 13 });
  });

  it('does nothing when the client is current', () => {
    expect(planReplay(13, 13, 500)).toEqual({ kind: 'none' });
  });

  it('asks for a resync when too far behind or ahead', () => {
    expect(planReplay(0, 501, 500)).toEqual({ kind: 'resync' });
    expect(planReplay(1, 501, 500)).toEqual({ kind: 'replay', from: 2, to: 501 });
    expect(planReplay(20, 13, 500)).toEqual({ kind: 'resync' });
    expect(planReplay(-1, 13, 500)).toEqual({ kind: 'resync' });
    expect(planReplay(1.5, 13, 500)).toEqual({ kind: 'resync' });
  });
});

describe('isContiguous', () => {
  it('accepts exactly from..to', () => {
    expect(isContiguous([3, 4, 5], 3, 5)).toBe(true);
  });

  it('rejects holes (purged history) and short reads', () => {
    expect(isContiguous([3, 5], 3, 5)).toBe(false);
    expect(isContiguous([3, 4], 3, 5)).toBe(false);
    expect(isContiguous([4, 5, 6], 3, 5)).toBe(false);
  });
});

describe('isOriginConnection', () => {
  const event = (originClientId: string | null) => ({ actorUserId: 'alice', originClientId });

  it('skips only the connection whose client id made the change', () => {
    expect(isOriginConnection({ userId: 'alice', clientId: 'tab-1' }, event('tab-1'))).toBe(true);
    expect(isOriginConnection({ userId: 'alice', clientId: 'tab-2' }, event('tab-1'))).toBe(false);
    expect(isOriginConnection({ userId: 'alice' }, event('tab-1'))).toBe(false);
    expect(isOriginConnection({ userId: 'bob', clientId: 'tab-9' }, event('tab-1'))).toBe(false);
  });

  it("falls back to the actor's unidentified connections for writes without a client id", () => {
    expect(isOriginConnection({ userId: 'alice' }, event(null))).toBe(true);
    expect(isOriginConnection({ userId: 'alice', clientId: 'tab-2' }, event(null))).toBe(false);
    expect(isOriginConnection({ userId: 'bob' }, event(null))).toBe(false);
    expect(isOriginConnection({ userId: 'alice' }, { actorUserId: null, originClientId: null })).toBe(false);
  });
});

describe('latestOccurrence', () => {
  it('picks today’s slot once it has passed, else yesterday’s', () => {
    expect(latestOccurrence({ dailyAtUtc: '04:10' }, new Date('2026-11-01T05:00:00Z')).toISOString()).toBe('2026-11-01T04:10:00.000Z');
    expect(latestOccurrence({ dailyAtUtc: '04:10' }, new Date('2026-11-01T04:10:00Z')).toISOString()).toBe('2026-11-01T04:10:00.000Z');
    expect(latestOccurrence({ dailyAtUtc: '04:10' }, new Date('2026-11-01T03:00:00Z')).toISOString()).toBe('2026-10-31T04:10:00.000Z');
  });

  it('floors to the interval for every-N schedules', () => {
    expect(latestOccurrence({ everyMs: 60_000 }, new Date('2026-11-01T05:00:42.500Z')).toISOString()).toBe('2026-11-01T05:00:00.000Z');
  });

  it('rejects malformed times', () => {
    expect(() => latestOccurrence({ dailyAtUtc: '4am' }, new Date())).toThrow();
    expect(() => latestOccurrence({ dailyAtUtc: '24:00' }, new Date())).toThrow();
  });
});

describe('secretsMatch / bearerToken', () => {
  it('compares secrets exactly, whatever their length', () => {
    expect(secretsMatch('s3cret-value-123456', 's3cret-value-123456')).toBe(true);
    expect(secretsMatch('s3cret-value-123456x', 's3cret-value-123456')).toBe(false);
    expect(secretsMatch('short', 's3cret-value-123456')).toBe(false);
    expect(secretsMatch(undefined, 's3cret-value-123456')).toBe(false);
    expect(secretsMatch('anything', undefined)).toBe(false);
  });

  it('extracts bearer tokens', () => {
    expect(bearerToken('Bearer abc')).toBe('abc');
    expect(bearerToken('Basic abc')).toBeUndefined();
    expect(bearerToken('Bearer ')).toBeUndefined();
    expect(bearerToken(undefined)).toBeUndefined();
  });
});
