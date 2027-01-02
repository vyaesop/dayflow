import { describe, expect, it } from 'vitest';
import { matchesFilters, type QueryColumn, type QueryItem } from '../boards/view-query';
import { AutomationConfigError, parseRuleInput, validateRuleConfig, type BoardShape } from './automation-config';
import { describeSchedule } from './automation-describe';
import { AutomationEngine } from './automation-engine.service';
import { nextRecurrence, type RecurrenceConfig } from './automation-time';
import { buildFromRecipe } from './recipes';

/**
 * Ethiopian-calendar automations: monthly/quarterly schedules that follow EC
 * months, EC quarters and EFY quarters, and conditions whose date presets
 * resolve with the organisation's calendar in the rule's time zone.
 *
 * Reference dates (packages/contracts/calendar/ethiopian-vectors.json):
 * Pagume 1–5, 2017 = 6–10 Sep 2025; Meskerem 1, 2018 = 11 Sep 2025;
 * Pagume 6, 2019 (leap) = 11 Sep 2027; EFY 2018 = 8 Jul 2025 – 7 Jul 2026
 * (Q1 ends 10 Oct 2025, Q3 ends 8 Apr 2026); Hamle 1, 2018 = 8 Jul 2026.
 */

const next = (config: Omit<RecurrenceConfig, 'time'> & { time?: string }, after: string, tz = 'UTC') =>
  nextRecurrence({ time: '09:00', ...config } as RecurrenceConfig, tz, new Date(after))?.toISOString() ?? null;

describe('Ethiopian monthly schedules', () => {
  it('runs on day 1 of every Ethiopian month, Pagume included', () => {
    const c = { frequency: 'monthly' as const, calendar: 'ethiopian' as const, dayOfMonth: 1 };
    expect(next(c, '2025-09-01T00:00:00Z')).toBe('2025-09-06T09:00:00.000Z'); // Pagume 1, 2017
    expect(next(c, '2025-09-06T09:00:00Z')).toBe('2025-09-11T09:00:00.000Z'); // Meskerem 1, 2018 (Enkutatash)
    expect(next(c, '2025-09-11T09:00:00Z')).toBe('2025-10-11T09:00:00.000Z'); // Tikimt 1
  });

  it('runs a day Pagume does not have on its last day', () => {
    const c = { frequency: 'monthly' as const, calendar: 'ethiopian' as const, dayOfMonth: 30 };
    expect(next(c, '2025-09-01T00:00:00Z')).toBe('2025-09-05T09:00:00.000Z'); // Nehase 30
    expect(next(c, '2025-09-05T09:00:00Z')).toBe('2025-09-10T09:00:00.000Z'); // Pagume 5 (5-day Pagume)
    expect(next(c, '2025-09-10T09:00:00Z')).toBe('2025-10-10T09:00:00.000Z'); // Meskerem 30, 2018
  });

  it('finds the last day of the month, including a leap-year Pagume 6', () => {
    const c = { frequency: 'monthly' as const, calendar: 'ethiopian' as const, lastDay: true };
    expect(next(c, '2025-09-06T00:00:00Z')).toBe('2025-09-10T09:00:00.000Z'); // Pagume 5, 2017
    expect(next(c, '2027-09-07T00:00:00Z')).toBe('2027-09-11T09:00:00.000Z'); // Pagume 6, 2019
  });

  it('uses the rule time zone for the local day', () => {
    // 09:00 in Addis Ababa (UTC+3) on Meskerem 1, 2018.
    expect(next({ frequency: 'monthly', calendar: 'ethiopian', dayOfMonth: 1 }, '2025-09-10T12:00:00Z', 'Africa/Addis_Ababa')).toBe(
      '2025-09-11T06:00:00.000Z',
    );
  });

  it('keeps Gregorian monthly schedules, now with a last-day option', () => {
    expect(next({ frequency: 'monthly', dayOfMonth: 31 }, '2026-02-01T00:00:00Z')).toBe('2026-02-28T09:00:00.000Z');
    expect(next({ frequency: 'monthly', lastDay: true }, '2028-02-01T00:00:00Z')).toBe('2028-02-29T09:00:00.000Z');
  });
});

describe('quarterly schedules', () => {
  it('runs on the last day of every EFY quarter', () => {
    const c = { frequency: 'quarterly' as const, calendar: 'efy' as const, lastDay: true };
    expect(next(c, '2026-04-01T00:00:00Z')).toBe('2026-04-08T09:00:00.000Z'); // Megabit 30, 2018 (Q3)
    expect(next(c, '2026-04-08T09:00:00Z')).toBe('2026-07-07T09:00:00.000Z'); // Sene 30, 2018: EFY 2018 ends
    // EFY 2019 Q1 is Hamle–Meskerem with the 5-day Pagume in between.
    expect(next(c, '2026-07-07T09:00:00Z')).toBe('2026-10-10T09:00:00.000Z');
  });

  it('runs on the first day of every EFY quarter (Hamle 1 opens the fiscal year)', () => {
    expect(next({ frequency: 'quarterly', calendar: 'efy', dayOfQuarter: 1 }, '2026-07-01T00:00:00Z')).toBe('2026-07-08T09:00:00.000Z');
    expect(next({ frequency: 'quarterly', calendar: 'efy', dayOfQuarter: 1 }, '2025-07-08T09:00:00Z')).toBe('2025-10-11T09:00:00.000Z'); // Tikimt 1
  });

  it('follows EC calendar quarters (Q4 = Sene–Pagume) and Gregorian quarters', () => {
    expect(next({ frequency: 'quarterly', calendar: 'ethiopian', lastDay: true }, '2026-06-20T00:00:00Z')).toBe('2026-09-10T09:00:00.000Z');
    expect(next({ frequency: 'quarterly', lastDay: true }, '2026-01-01T00:00:00Z')).toBe('2026-03-31T09:00:00.000Z');
    expect(next({ frequency: 'quarterly', dayOfQuarter: 92 }, '2026-07-01T00:00:00Z')).toBe('2026-09-30T09:00:00.000Z');
  });
});

const shape: BoardShape = {
  boardId: 'b',
  columns: [{ id: 'due', type: 'date', title: 'Due', position: 1, scope: 'items', settings: {} }],
  groups: [{ id: 'g', title: 'To do' }],
  memberIds: new Set(),
  boards: new Map(),
};
const createItem = [{ type: 'create_item', groupId: 'g', name: 'Report' }];
const trigger = (config: Record<string, unknown>) => validateRuleConfig(parseRuleInput({ trigger: { type: 'recurring', config: { time: '09:00', ...config } }, actions: createItem }), shape).trigger;
const rejects = (config: Record<string, unknown>, message: RegExp) => {
  expect(() => trigger(config)).toThrow(AutomationConfigError);
  expect(() => trigger(config)).toThrow(message);
};

describe('schedule validation and wording', () => {
  it('stores canonical configs', () => {
    expect(trigger({ frequency: 'monthly', calendar: 'ethiopian', dayOfMonth: 1 })).toEqual({
      type: 'recurring',
      config: { frequency: 'monthly', time: '09:00', dayOfMonth: 1, calendar: 'ethiopian' },
    });
    expect(trigger({ frequency: 'quarterly', calendar: 'efy', lastDay: true, dayOfQuarter: 3 })).toEqual({
      type: 'recurring',
      config: { frequency: 'quarterly', time: '09:00', lastDay: true, calendar: 'efy' },
    });
    // Gregorian stays implicit: existing rules keep their shape.
    expect(trigger({ frequency: 'monthly', calendar: 'gregorian', dayOfMonth: 5 })).toEqual({ type: 'recurring', config: { frequency: 'monthly', time: '09:00', dayOfMonth: 5 } });
  });

  it('rejects impossible or meaningless schedules', () => {
    rejects({ frequency: 'monthly', calendar: 'ethiopian', dayOfMonth: 31 }, /Ethiopian months have 30 days/);
    rejects({ frequency: 'monthly', calendar: 'efy', dayOfMonth: 1 }, /calendar "ethiopian"/);
    rejects({ frequency: 'quarterly', calendar: 'efy' }, /dayOfQuarter/);
    rejects({ frequency: 'weekly', weekdays: [1], calendar: 'ethiopian' }, /monthly and quarterly/);
    rejects({ frequency: 'daily', lastDay: true }, /monthly and quarterly/);
    rejects({ frequency: 'quarterly', dayOfQuarter: 93 }, /dayOfQuarter/);
  });

  it('describes the schedule in the rule sentence and the recipes', () => {
    expect(describeSchedule({ frequency: 'monthly', time: '09:00', calendar: 'ethiopian', dayOfMonth: 1 })).toBe('On day 1 of every Ethiopian month at 09:00');
    expect(describeSchedule({ frequency: 'quarterly', time: '17:00', calendar: 'efy', lastDay: true })).toBe('On the last day of every EFY quarter at 17:00');
    expect(describeSchedule({ frequency: 'monthly', time: '08:00', dayOfMonth: 15 })).toBe('Every month on day 15 at 08:00');
    const recipe = buildFromRecipe('efy_quarter_end_notify', { time: '16:00', people: ['11111111-1111-4111-8111-111111111111'] });
    expect(recipe.name).toBe('On the last day of every EFY quarter at 09:00, notify someone');
    expect(recipe.trigger).toEqual({ type: 'recurring', config: { frequency: 'quarterly', calendar: 'efy', lastDay: true, time: '16:00' } });
    const monthly = buildFromRecipe('recurring_create_item', { frequency: 'monthly', calendar: 'ethiopian', lastDay: true, group: 'g', name: 'x' });
    expect(monthly.trigger).toEqual({ type: 'recurring', config: { frequency: 'monthly', time: '09:00', lastDay: true, calendar: 'ethiopian' } });
  });
});

describe('date presets in conditions', () => {
  const engine = (org: Record<string, unknown>) => {
    const e = Object.create(AutomationEngine.prototype) as AutomationEngine;
    Object.assign(e, { settings: { presetOptionsFor: async () => org } });
    return e;
  };
  const columns: QueryColumn[] = [{ id: 'due', type: 'date', title: 'Due', position: 1, settings: {} }];
  const item = (date: string): QueryItem => ({ id: 'i', name: 'x', groupId: 'g', position: 1, values: { due: { date } } }) as unknown as QueryItem;
  const dueIs = (value: string) => ({ conjunction: 'and' as const, rules: [{ id: 'r', field: 'due', operator: 'is', value }] });

  it("uses the org's calendar and week start with the rule's own time zone", async () => {
    const opts = await engine({ calendar: 'ethiopian', weekStart: 'sunday', timeZone: 'UTC' }).presetOptionsFor({ accountId: 'a', timezone: 'Africa/Addis_Ababa' });
    expect(opts).toEqual({ calendar: 'ethiopian', weekStart: 'sunday', timeZone: 'Africa/Addis_Ababa' });
  });

  it('"this month" is Pagume for an Ethiopian organisation', async () => {
    const opts = await engine({ calendar: 'ethiopian', weekStart: 'monday' }).presetOptionsFor({ accountId: 'a', timezone: 'Africa/Addis_Ababa' });
    // 22:30 UTC on 7 Sep 2025 is already 8 Sep (Pagume 3) in Addis Ababa.
    const ctx = { userId: null, now: new Date('2025-09-07T22:30:00Z'), ...opts };
    expect(matchesFilters(item('2025-09-10'), dueIs('this_month'), columns, ctx)).toBe(true); // Pagume 5
    expect(matchesFilters(item('2025-09-11'), dueIs('this_month'), columns, ctx)).toBe(false); // Meskerem 1: next EC month
    expect(matchesFilters(item('2025-09-11'), dueIs('next_month'), columns, ctx)).toBe(true);
    expect(matchesFilters(item('2025-09-08'), dueIs('today'), columns, ctx)).toBe(true);
    // A Gregorian organisation sees September.
    const gc = { ...ctx, ...(await engine({ calendar: 'gregorian', weekStart: 'monday' }).presetOptionsFor({ accountId: 'a', timezone: 'UTC' })) };
    expect(matchesFilters(item('2025-09-11'), dueIs('this_month'), columns, gc)).toBe(true);
  });

  it('EFY presets switch at Hamle 1', async () => {
    const opts = await engine({ calendar: 'ethiopian', weekStart: 'monday' }).presetOptionsFor({ accountId: 'a', timezone: 'Africa/Addis_Ababa' });
    const ctx = { userId: null, now: new Date('2026-07-07T21:30:00Z'), ...opts }; // 8 Jul 2026 00:30 in Addis: Hamle 1, 2018 → EFY 2019
    expect(matchesFilters(item('2026-07-07'), dueIs('this_efy'), columns, ctx)).toBe(false);
    expect(matchesFilters(item('2026-07-07'), dueIs('last_efy'), columns, ctx)).toBe(true);
    expect(matchesFilters(item('2027-07-07'), dueIs('this_efy'), columns, ctx)).toBe(true);
  });
});
