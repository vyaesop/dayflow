import { describe, expect, it } from 'vitest';
import { addInterval, entitlements, FREE_LIMITS, proratedSeats } from './plans';

const at = (s: string) => new Date(`${s}T10:00:00Z`);

describe('plans', () => {
  it('falls back to Free without a period or after it ends', () => {
    const free = { plan: 'free', trial: false, ...FREE_LIMITS };
    expect(entitlements(null)).toEqual(free);
    const period = { kind: 'paid', seats: 8, currentPeriodEnd: at('2026-05-01') };
    expect(entitlements(period, at('2026-05-01'))).toEqual(free);
    expect(entitlements(period, at('2026-04-30'))).toEqual({ plan: 'pro', trial: false, seats: 8, boards: null });
    expect(entitlements({ ...period, kind: 'trial', seats: null }, at('2026-04-30'))).toMatchObject({ trial: true, seats: null });
  });

  it('adds calendar months and years, clamped to the end of short months', () => {
    expect(addInterval(at('2026-01-31'), 'month')).toEqual(at('2026-02-28'));
    expect(addInterval(at('2026-12-15'), 'month')).toEqual(at('2027-01-15'));
    expect(addInterval(at('2028-02-29'), 'year')).toEqual(at('2029-02-28'));
  });

  it('charges added seats for the time that is left', () => {
    const now = at('2026-04-01');
    expect(proratedSeats(2, 900, 'month', at('2026-05-01'), now)).toBe(1800);
    expect(proratedSeats(2, 900, 'month', at('2026-04-16'), now)).toBe(900);
    expect(proratedSeats(1, 900, 'month', at('2026-04-02'), now)).toBe(30);
    expect(proratedSeats(1, 900, 'month', at('2026-05-31'), now)).toBe(1800);
  });
});
