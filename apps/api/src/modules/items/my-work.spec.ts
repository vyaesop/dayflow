import { describe, expect, it } from 'vitest';
import { myWorkBucket, myWorkRange } from './items.service';

/** My Work buckets follow the requester's time zone, week start and calendar. */
describe('My Work buckets', () => {
  // Friday 4 Dec 2026, 22:30 UTC — already Saturday 5 Dec in Addis Ababa (UTC+3).
  const now = new Date('2026-12-04T22:30:00Z');

  it("uses the requester's day in their time zone", () => {
    const utc = myWorkRange(now, { calendar: 'gregorian', weekStart: 'monday', timeZone: 'UTC' });
    const addis = myWorkRange(now, { calendar: 'ethiopian', weekStart: 'monday', timeZone: 'Africa/Addis_Ababa' });
    expect(utc.today).toBe('2026-12-04');
    expect(addis.today).toBe('2026-12-05');
    expect(myWorkBucket('2026-12-04', utc)).toBe('today');
    expect(myWorkBucket('2026-12-04', addis)).toBe('overdue');
    expect(myWorkBucket('2026-12-05', addis)).toBe('today');
  });

  it('ends "this week" at the org week end, not seven days out', () => {
    const monday = myWorkRange(now, { weekStart: 'monday', timeZone: 'UTC' });
    expect(monday).toMatchObject({ weekStart: '2026-11-30', weekEnd: '2026-12-06' });
    expect(myWorkBucket('2026-12-06', monday)).toBe('thisWeek'); // Sunday
    expect(myWorkBucket('2026-12-07', monday)).toBe('later'); // next Monday
    // Saturday- and Sunday-start weeks.
    const saturday = myWorkRange(now, { weekStart: 'saturday', timeZone: 'UTC' });
    expect(saturday).toMatchObject({ weekStart: '2026-11-28', weekEnd: '2026-12-04' });
    expect(myWorkBucket('2026-12-05', saturday)).toBe('later');
    const sunday = myWorkRange(now, { weekStart: 'sunday', timeZone: 'Africa/Addis_Ababa' });
    expect(sunday).toMatchObject({ today: '2026-12-05', weekStart: '2026-11-29', weekEnd: '2026-12-05' });
    expect(myWorkBucket('2026-12-06', sunday)).toBe('later');
  });

  it('gives Ethiopian-calendar users the same weeks (Pagume week across the EC new year)', () => {
    // Tuesday 9 Sep 2025 = Pagume 4, 2017; Enkutatash (Meskerem 1, 2018) is Thursday 11 Sep.
    const at = new Date('2025-09-09T08:00:00Z');
    const ec = myWorkRange(at, { calendar: 'ethiopian', weekStart: 'monday', timeZone: 'Africa/Addis_Ababa' });
    const gc = myWorkRange(at, { calendar: 'gregorian', weekStart: 'monday', timeZone: 'Africa/Addis_Ababa' });
    expect(ec).toMatchObject({ today: '2025-09-09', weekStart: '2025-09-08', weekEnd: '2025-09-14', calendar: 'ethiopian' });
    expect({ ...ec, calendar: 'gregorian' }).toEqual(gc);
    expect(myWorkBucket('2025-09-11', ec)).toBe('thisWeek'); // across the EC year boundary
    expect(myWorkBucket('2025-09-15', ec)).toBe('later');
  });

  it('accepts date-time values', () => {
    const r = myWorkRange(now, { timeZone: 'UTC' });
    expect(myWorkBucket('2026-12-04T15:00:00Z', r)).toBe('today');
  });
});
