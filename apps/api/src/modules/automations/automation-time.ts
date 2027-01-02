/**
 * Wall-clock scheduling math for date-arrives and recurring automations.
 *
 * Everything is computed in the rule's IANA time zone with `Intl` (no
 * dependency), and is pure so it can be tested across DST transitions:
 *
 * - A local time that does not exist (the spring-forward gap, e.g. 02:30 in
 *   New York on the second Sunday of March) runs at the same distance past
 *   the gap's start — 02:30 becomes 03:30 — like cron and most calendars.
 * - A local time that happens twice (the fall-back hour) runs at its first
 *   occurrence.
 */

import { ecMonthRange, ecQuarterRange, efyQuarterRangeOf, gcToJdn, isoToJdn, jdnToGc, type JdnRange } from '../../common/ethiopian-calendar';

const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})$/;
const HH_MM = /^([01]\d|2[0-3]):([0-5]\d)$/;
const DAY_MS = 24 * 60 * 60 * 1000;

export type Frequency = 'daily' | 'weekly' | 'monthly' | 'quarterly';

/**
 * Which months/quarters a monthly or quarterly schedule follows:
 * - `gregorian` (default): Gregorian months; quarters Jan/Apr/Jul/Oct.
 * - `ethiopian`: Ethiopian months (Pagume, the 5/6-day 13th month, is a
 *   month of its own); EC calendar quarters (Q4 = Sene–Pagume).
 * - `efy` (quarterly only): Ethiopian fiscal-year quarters (Q1 =
 *   Hamle–Meskerem incl. Pagume … Q4 = Miyazia–Sene).
 */
export type ScheduleCalendar = 'gregorian' | 'ethiopian' | 'efy';

export interface RecurrenceConfig {
  frequency: Frequency;
  /** Local `HH:MM`. */
  time: string;
  /** Weekly: days to run on, 0 = Sunday … 6 = Saturday. */
  weekdays?: number[];
  /** Monthly: day of month 1..31 (EC: 1..30); months without that day (Pagume, short GC months) run on their last day. */
  dayOfMonth?: number;
  /** Quarterly: day of the quarter 1..92; a shorter quarter runs on its last day. */
  dayOfQuarter?: number;
  /** Monthly/quarterly: the last day of each month/quarter (instead of a day number). */
  lastDay?: boolean;
  /** Monthly/quarterly: whose months/quarters; default `gregorian`. */
  calendar?: ScheduleCalendar;
}

export interface DateArrivesConfig {
  /** Days relative to the cell's date: -1 = the day before, 2 = two days after. */
  offsetDays: number;
  /** Local `HH:MM`; defaults to the cell's own time, else 09:00. */
  time?: string;
}

export const DEFAULT_DATE_TIME = '09:00';

const formatters = new Map<string, Intl.DateTimeFormat>();

function formatterFor(timeZone: string): Intl.DateTimeFormat {
  let f = formatters.get(timeZone);
  if (!f) {
    f = new Intl.DateTimeFormat('en-US', {
      timeZone,
      hourCycle: 'h23',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
    });
    formatters.set(timeZone, f);
  }
  return f;
}

export function isValidTimeZone(timeZone: unknown): timeZone is string {
  if (typeof timeZone !== 'string' || !timeZone || timeZone.length > 64) return false;
  try {
    formatterFor(timeZone);
    return true;
  } catch {
    return false;
  }
}

export function isIsoDate(value: unknown): value is string {
  if (typeof value !== 'string') return false;
  const m = ISO_DATE.exec(value);
  if (!m) return false;
  const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const date = new Date(Date.UTC(y, mo - 1, d));
  return date.getUTCFullYear() === y && date.getUTCMonth() === mo - 1 && date.getUTCDate() === d;
}

export function isHhMm(value: unknown): value is string {
  return typeof value === 'string' && HH_MM.test(value);
}

interface LocalParts {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
}

function localParts(instant: Date, timeZone: string): LocalParts {
  const parts: Record<string, number> = {};
  for (const p of formatterFor(timeZone).formatToParts(instant)) {
    if (p.type !== 'literal') parts[p.type] = Number(p.value);
  }
  return { year: parts.year, month: parts.month, day: parts.day, hour: parts.hour, minute: parts.minute, second: parts.second };
}

/** The zone's offset from UTC at `instant`, in ms (local − UTC; New York in winter = −5h). */
export function zoneOffsetMs(instant: Date, timeZone: string): number {
  const p = localParts(instant, timeZone);
  const asUtc = Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second);
  const floored = Math.floor(instant.getTime() / 1000) * 1000;
  return asUtc - floored;
}

/** The local calendar day of `instant` in `timeZone`, as `YYYY-MM-DD`. */
export function localDateIn(instant: Date, timeZone: string): string {
  const p = localParts(instant, timeZone);
  return `${p.year}-${pad(p.month)}-${pad(p.day)}`;
}

/** `YYYY-MM-DD` plus `days` (calendar arithmetic, no time zone involved). */
export function addDaysIso(date: string, days: number): string {
  const m = ISO_DATE.exec(date);
  if (!m) throw new Error(`Invalid date "${date}"`);
  const d = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]) + days));
  return `${d.getUTCFullYear()}-${pad(d.getUTCMonth() + 1)}-${pad(d.getUTCDate())}`;
}

/** Day of week of a calendar date, 0 = Sunday. */
export function weekdayOf(date: string): number {
  const m = ISO_DATE.exec(date)!;
  return new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]))).getUTCDay();
}

function daysInMonth(year: number, month: number): number {
  return new Date(Date.UTC(year, month, 0)).getUTCDate();
}

/**
 * The instant at which the wall clock in `timeZone` reads `date time`.
 * Gap times move forward by the gap; ambiguous times take the first occurrence.
 */
export function zonedTimeToUtc(date: string, time: string, timeZone: string): Date {
  const dm = ISO_DATE.exec(date);
  const tm = HH_MM.exec(time);
  if (!dm || !tm) throw new Error(`Invalid local time "${date} ${time}"`);
  const local = Date.UTC(Number(dm[1]), Number(dm[2]) - 1, Number(dm[3]), Number(tm[1]), Number(tm[2]));
  // Offsets in force half a day either side cover any single transition.
  const before = zoneOffsetMs(new Date(local - DAY_MS / 2), timeZone);
  const after = zoneOffsetMs(new Date(local + DAY_MS / 2), timeZone);
  const valid = [...new Set([before, after])]
    .map((offset) => local - offset)
    .filter((utc) => local - zoneOffsetMs(new Date(utc), timeZone) === utc)
    .sort((a, b) => a - b);
  if (valid.length) return new Date(valid[0]);
  // In the gap: read the local time with the pre-transition offset, which
  // lands the same distance past the jump.
  return new Date(local - before);
}

/**
 * When a date-arrives rule fires for a cell `{date, time?}`: the cell's date
 * shifted by `offsetDays`, at the configured time (or the cell's time, or
 * 09:00), in the rule's zone.
 */
export function dateArrivesAt(cell: { date: string; time?: string | null }, config: DateArrivesConfig, timeZone: string): Date {
  const day = addDaysIso(cell.date, config.offsetDays);
  const time = config.time ?? (isHhMm(cell.time) ? cell.time : DEFAULT_DATE_TIME);
  return zonedTimeToUtc(day, time, timeZone);
}

/** The Gregorian quarter containing `jdn`. */
function gcQuarterRange(jdn: number): JdnRange {
  const gc = jdnToGc(jdn);
  const first = Math.floor((gc.month - 1) / 3) * 3 + 1;
  const from = gcToJdn({ year: gc.year, month: first, day: 1 });
  const next = first + 3 > 12 ? { year: gc.year + 1, month: 1, day: 1 } : { year: gc.year, month: first + 3, day: 1 };
  return { from, to: gcToJdn(next) - 1 };
}

/** Whether `jdn` is the wanted day (`n`th, or the last) of `range`; days past the end mean the last day. */
function isNthDay(jdn: number, range: JdnRange, n: number | undefined, lastDay: boolean | undefined): boolean {
  const length = range.to - range.from + 1;
  const want = lastDay ? length : Math.min(n ?? 1, length);
  return jdn - range.from + 1 === want;
}

function occursOn(date: string, config: RecurrenceConfig): boolean {
  switch (config.frequency) {
    case 'daily':
      return true;
    case 'weekly':
      return (config.weekdays ?? []).includes(weekdayOf(date));
    case 'monthly': {
      const jdn = isoToJdn(date)!;
      if (config.calendar === 'ethiopian') return isNthDay(jdn, ecMonthRange(jdn), config.dayOfMonth, config.lastDay);
      const [y, m, d] = date.split('-').map(Number);
      const want = config.lastDay ? daysInMonth(y, m) : Math.min(config.dayOfMonth ?? 1, daysInMonth(y, m));
      return d === want;
    }
    case 'quarterly': {
      const jdn = isoToJdn(date)!;
      const range = config.calendar === 'efy' ? efyQuarterRangeOf(jdn) : config.calendar === 'ethiopian' ? ecQuarterRange(jdn) : gcQuarterRange(jdn);
      return isNthDay(jdn, range, config.dayOfQuarter, config.lastDay);
    }
  }
}

/** The first occurrence strictly after `after`, or null when the config can never fire. */
export function nextRecurrence(config: RecurrenceConfig, timeZone: string, after: Date): Date | null {
  if (config.frequency === 'weekly' && !(config.weekdays ?? []).length) return null;
  // Start a day early: `after` may be late evening in UTC but earlier locally.
  let day = addDaysIso(localDateIn(after, timeZone), -1);
  for (let i = 0; i < 400; i++, day = addDaysIso(day, 1)) {
    if (!occursOn(day, config)) continue;
    const at = zonedTimeToUtc(day, config.time, timeZone);
    if (at.getTime() > after.getTime()) return at;
  }
  return null;
}

function pad(n: number): string {
  return n < 10 ? `0${n}` : String(n);
}
