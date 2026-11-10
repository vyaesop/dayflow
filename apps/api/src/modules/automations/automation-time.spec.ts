import { describe, expect, it } from 'vitest';
import {
  addDaysIso,
  dateArrivesAt,
  isValidTimeZone,
  localDateIn,
  nextRecurrence,
  weekdayOf,
  zonedTimeToUtc,
  zoneOffsetMs,
} from './automation-time';

const iso = (d: Date | null) => d?.toISOString() ?? null;

describe('zonedTimeToUtc', () => {
  it('converts plain wall-clock times', () => {
    expect(iso(zonedTimeToUtc('2026-01-15', '09:00', 'UTC'))).toBe('2026-01-15T09:00:00.000Z');
    expect(iso(zonedTimeToUtc('2026-01-15', '09:00', 'America/New_York'))).toBe('2026-01-15T14:00:00.000Z');
    expect(iso(zonedTimeToUtc('2026-07-15', '09:00', 'America/New_York'))).toBe('2026-07-15T13:00:00.000Z');
    expect(iso(zonedTimeToUtc('2026-07-15', '09:00', 'Asia/Kolkata'))).toBe('2026-07-15T03:30:00.000Z');
    expect(iso(zonedTimeToUtc('2026-01-01', '00:30', 'Pacific/Auckland'))).toBe('2025-12-31T11:30:00.000Z');
  });

  it('moves a time in the spring-forward gap forward by the gap', () => {
    // New York jumps 02:00 → 03:00 on 2026-03-08; 02:30 does not exist.
    expect(iso(zonedTimeToUtc('2026-03-08', '02:30', 'America/New_York'))).toBe('2026-03-08T07:30:00.000Z'); // 03:30 EDT
    // Times either side are unaffected.
    expect(iso(zonedTimeToUtc('2026-03-08', '01:59', 'America/New_York'))).toBe('2026-03-08T06:59:00.000Z');
    expect(iso(zonedTimeToUtc('2026-03-08', '03:00', 'America/New_York'))).toBe('2026-03-08T07:00:00.000Z');
    // Europe: Berlin jumps 02:00 → 03:00 on 2026-03-29.
    expect(iso(zonedTimeToUtc('2026-03-29', '02:15', 'Europe/Berlin'))).toBe('2026-03-29T01:15:00.000Z'); // 03:15 CEST
  });

  it('takes the first occurrence of an ambiguous fall-back time', () => {
    // New York repeats 01:00–02:00 on 2026-11-01.
    expect(iso(zonedTimeToUtc('2026-11-01', '01:30', 'America/New_York'))).toBe('2026-11-01T05:30:00.000Z'); // EDT
    expect(iso(zonedTimeToUtc('2026-11-01', '02:30', 'America/New_York'))).toBe('2026-11-01T07:30:00.000Z'); // EST
  });

  it('round-trips through the local calendar', () => {
    const at = zonedTimeToUtc('2026-10-25', '23:45', 'Europe/London');
    expect(localDateIn(at, 'Europe/London')).toBe('2026-10-25');
    expect(localDateIn(at, 'Asia/Tokyo')).toBe('2026-10-26');
  });
});

describe('zone helpers', () => {
  it('reports offsets and validates zones', () => {
    expect(zoneOffsetMs(new Date('2026-01-15T12:00:00Z'), 'America/New_York')).toBe(-5 * 3600_000);
    expect(zoneOffsetMs(new Date('2026-07-15T12:00:00Z'), 'America/New_York')).toBe(-4 * 3600_000);
    expect(isValidTimeZone('Europe/Paris')).toBe(true);
    expect(isValidTimeZone('Mars/Olympus')).toBe(false);
    expect(isValidTimeZone('')).toBe(false);
  });

  it('does calendar arithmetic across month and year ends', () => {
    expect(addDaysIso('2026-01-31', 1)).toBe('2026-02-01');
    expect(addDaysIso('2026-03-01', -1)).toBe('2026-02-28');
    expect(addDaysIso('2028-03-01', -1)).toBe('2028-02-29');
    expect(addDaysIso('2026-12-31', 1)).toBe('2027-01-01');
    expect(weekdayOf('2026-11-01')).toBe(0); // Sunday
  });
});

describe('dateArrivesAt', () => {
  it('fires on the date at the configured time in the rule zone', () => {
    expect(iso(dateArrivesAt({ date: '2026-05-10' }, { offsetDays: 0, time: '09:00' }, 'Europe/Paris'))).toBe('2026-05-10T07:00:00.000Z');
  });

  it('applies a relative offset — "1 day before due date at 09:00"', () => {
    expect(iso(dateArrivesAt({ date: '2026-05-10' }, { offsetDays: -1, time: '09:00' }, 'America/Los_Angeles'))).toBe('2026-05-09T16:00:00.000Z');
    expect(iso(dateArrivesAt({ date: '2026-02-28' }, { offsetDays: 2, time: '18:30' }, 'UTC'))).toBe('2026-03-02T18:30:00.000Z');
  });

  it("uses the cell's own time, else 09:00, when the rule has none", () => {
    expect(iso(dateArrivesAt({ date: '2026-05-10', time: '14:15' }, { offsetDays: 0 }, 'UTC'))).toBe('2026-05-10T14:15:00.000Z');
    expect(iso(dateArrivesAt({ date: '2026-05-10' }, { offsetDays: 0 }, 'UTC'))).toBe('2026-05-10T09:00:00.000Z');
  });

  it('keeps the wall-clock time across a DST change between the date and the offset', () => {
    // Due Monday 2026-03-09 (EDT); "1 day before" is Sunday 03-08, the transition day.
    expect(iso(dateArrivesAt({ date: '2026-03-09' }, { offsetDays: -1, time: '09:00' }, 'America/New_York'))).toBe('2026-03-08T13:00:00.000Z');
    // And the day before the transition is still EST.
    expect(iso(dateArrivesAt({ date: '2026-03-08' }, { offsetDays: -1, time: '09:00' }, 'America/New_York'))).toBe('2026-03-07T14:00:00.000Z');
  });
});

describe('nextRecurrence', () => {
  it('daily: later today, else tomorrow', () => {
    const tz = 'UTC';
    expect(iso(nextRecurrence({ frequency: 'daily', time: '09:00' }, tz, new Date('2026-06-01T08:00:00Z')))).toBe('2026-06-01T09:00:00.000Z');
    expect(iso(nextRecurrence({ frequency: 'daily', time: '09:00' }, tz, new Date('2026-06-01T09:00:00Z')))).toBe('2026-06-02T09:00:00.000Z');
  });

  it('daily at a local time keeps the wall clock across DST', () => {
    const tz = 'America/New_York';
    const before = nextRecurrence({ frequency: 'daily', time: '09:00' }, tz, new Date('2026-03-07T15:00:00Z'));
    expect(iso(before)).toBe('2026-03-08T13:00:00.000Z'); // 09:00 EDT on the transition day
    const fallBack = nextRecurrence({ frequency: 'daily', time: '09:00' }, tz, new Date('2026-10-31T14:00:00Z'));
    expect(iso(fallBack)).toBe('2026-11-01T14:00:00.000Z'); // 09:00 EST
  });

  it('daily inside the spring-forward gap runs after the jump that day', () => {
    expect(iso(nextRecurrence({ frequency: 'daily', time: '02:30' }, 'America/New_York', new Date('2026-03-08T00:00:00Z')))).toBe(
      '2026-03-08T07:30:00.000Z',
    );
  });

  it('weekly on chosen weekdays', () => {
    // 2026-06-03 is a Wednesday.
    const next = nextRecurrence({ frequency: 'weekly', time: '10:00', weekdays: [1, 5] }, 'UTC', new Date('2026-06-03T12:00:00Z'));
    expect(iso(next)).toBe('2026-06-05T10:00:00.000Z'); // Friday
    expect(nextRecurrence({ frequency: 'weekly', time: '10:00', weekdays: [] }, 'UTC', new Date())).toBeNull();
  });

  it('weekly uses the local weekday, not the UTC one', () => {
    // Monday 08:00 in Tokyo is Sunday 23:00 UTC.
    const next = nextRecurrence({ frequency: 'weekly', time: '08:00', weekdays: [1] }, 'Asia/Tokyo', new Date('2026-06-06T00:00:00Z'));
    expect(iso(next)).toBe('2026-06-07T23:00:00.000Z');
  });

  it('monthly clamps to the last day of short months', () => {
    const tz = 'UTC';
    expect(iso(nextRecurrence({ frequency: 'monthly', time: '09:00', dayOfMonth: 31 }, tz, new Date('2026-02-01T00:00:00Z')))).toBe(
      '2026-02-28T09:00:00.000Z',
    );
    expect(iso(nextRecurrence({ frequency: 'monthly', time: '09:00', dayOfMonth: 15 }, tz, new Date('2026-06-15T10:00:00Z')))).toBe(
      '2026-07-15T09:00:00.000Z',
    );
  });
});
