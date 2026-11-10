/**
 * Runtime values of the formula language.
 *
 * Dates are "floating" wall-clock values: a calendar day (and optional time)
 * stored as milliseconds since the Unix epoch *as if it were UTC*. All date
 * arithmetic is therefore plain integer arithmetic on UTC fields, which is
 * what makes `DAYS()` across a daylight-saving change exactly 1 per day — a
 * date in a cell has no time zone, so there is nothing to shift.
 */

export type ErrorCode = '#DIV/0!' | '#VALUE!' | '#REF!' | '#NAME?' | '#NUM!' | '#N/A' | '#CYCLE!';

export interface FormulaError {
  kind: 'error';
  code: ErrorCode;
  message: string;
}

export interface FormulaDate {
  kind: 'date';
  /** Floating wall-clock time as UTC epoch milliseconds. */
  ms: number;
  /** False for a bare calendar day. */
  hasTime: boolean;
}

export type FormulaValue = number | string | boolean | null | FormulaDate | FormulaError;

export type StaticType = 'number' | 'text' | 'boolean' | 'date' | 'any';

export const DAY_MS = 86_400_000;
/** Longest text a formula may produce. */
export const MAX_TEXT = 10_000;

export function err(code: ErrorCode, message: string): FormulaError {
  return { kind: 'error', code, message };
}

export function isError(v: FormulaValue): v is FormulaError {
  return typeof v === 'object' && v !== null && v.kind === 'error';
}

export function isDate(v: FormulaValue): v is FormulaDate {
  return typeof v === 'object' && v !== null && v.kind === 'date';
}

export function isBlank(v: FormulaValue): boolean {
  return v === null || v === '';
}

export function makeDate(ms: number, hasTime = false): FormulaDate {
  return { kind: 'date', ms, hasTime };
}

/** Thrown inside the evaluator to unwind with an error value. */
export class FormulaAbort extends Error {
  constructor(readonly value: FormulaError) {
    super(value.message);
  }
}

export function abort(code: ErrorCode, message: string): never {
  throw new FormulaAbort(err(code, message));
}

// ---------------------------------------------------------------- dates

const ISO_DAY = /^(\d{4})-(\d{2})-(\d{2})$/;
const ISO_DATETIME = /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2}))?$/;

/** Parses `YYYY-MM-DD` or `YYYY-MM-DD[T ]HH:mm[:ss]`; null when not a real date. */
export function parseIsoDate(text: string): FormulaDate | null {
  const s = text.trim();
  let m = ISO_DAY.exec(s);
  if (m) {
    const [y, mo, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
    const ms = Date.UTC(y, mo - 1, d);
    const back = new Date(ms);
    if (back.getUTCFullYear() !== y || back.getUTCMonth() !== mo - 1 || back.getUTCDate() !== d) return null;
    return makeDate(ms, false);
  }
  m = ISO_DATETIME.exec(s);
  if (m) {
    const [y, mo, d, h, mi, se] = [m[1], m[2], m[3], m[4], m[5], m[6] ?? '0'].map(Number);
    if (h > 23 || mi > 59 || se > 59) return null;
    const ms = Date.UTC(y, mo - 1, d, h, mi, se);
    const back = new Date(ms);
    if (back.getUTCFullYear() !== y || back.getUTCMonth() !== mo - 1 || back.getUTCDate() !== d) return null;
    return makeDate(ms, true);
  }
  return null;
}

/** A cell date `{date, time?}` as a floating date. */
export function dateFromParts(date: string, time?: string | null): FormulaDate | null {
  return parseIsoDate(time ? `${date}T${time}` : date);
}

/** The floating equivalent of an instant, read in the server's local calendar. */
export function floatingFromInstant(instant: Date): FormulaDate {
  return makeDate(
    Date.UTC(
      instant.getFullYear(),
      instant.getMonth(),
      instant.getDate(),
      instant.getHours(),
      instant.getMinutes(),
      instant.getSeconds(),
    ),
    true,
  );
}

function pad(n: number, width = 2): string {
  return String(n).padStart(width, '0');
}

/** `YYYY-MM-DD` (plus ` HH:mm` when the value carries a time). */
export function formatIsoDate(d: FormulaDate): string {
  const x = new Date(d.ms);
  const day = `${pad(x.getUTCFullYear(), 4)}-${pad(x.getUTCMonth() + 1)}-${pad(x.getUTCDate())}`;
  return d.hasTime ? `${day} ${pad(x.getUTCHours())}:${pad(x.getUTCMinutes())}` : day;
}

/** Whole days since the epoch for the calendar day of `d`. */
export function epochDay(d: FormulaDate): number {
  return Math.floor(d.ms / DAY_MS);
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/**
 * Formats a date with tokens: YYYY YY MMMM MMM MM M DD D dddd ddd HH H hh h
 * mm ss A a. Text in square brackets is literal.
 */
export function formatDatePattern(d: FormulaDate, pattern: string): string {
  const x = new Date(d.ms);
  const Y = x.getUTCFullYear();
  const M = x.getUTCMonth();
  const D = x.getUTCDate();
  const wd = x.getUTCDay();
  const h = x.getUTCHours();
  const mi = x.getUTCMinutes();
  const s = x.getUTCSeconds();
  const h12 = h % 12 === 0 ? 12 : h % 12;
  const tokens: Record<string, string> = {
    YYYY: pad(Y, 4),
    YY: pad(Y % 100),
    MMMM: MONTHS[M],
    MMM: MONTHS[M].slice(0, 3),
    MM: pad(M + 1),
    M: String(M + 1),
    DD: pad(D),
    D: String(D),
    dddd: WEEKDAYS[wd],
    ddd: WEEKDAYS[wd].slice(0, 3),
    HH: pad(h),
    H: String(h),
    hh: pad(h12),
    h: String(h12),
    mm: pad(mi),
    ss: pad(s),
    A: h < 12 ? 'AM' : 'PM',
    a: h < 12 ? 'am' : 'pm',
  };
  return pattern.replace(/\[([^\]]*)\]|YYYY|YY|MMMM|MMM|MM|M|DD|D|dddd|ddd|HH|H|hh|h|mm|ss|A|a/g, (match, literal) =>
    literal !== undefined ? literal : tokens[match],
  );
}

/** ISO-8601 week number (weeks start Monday; week 1 holds the first Thursday). */
export function isoWeek(d: FormulaDate): number {
  const x = new Date(epochDay(d) * DAY_MS);
  const dayNum = (x.getUTCDay() + 6) % 7; // Monday = 0
  x.setUTCDate(x.getUTCDate() - dayNum + 3); // Thursday of this week
  const firstThursday = new Date(Date.UTC(x.getUTCFullYear(), 0, 4));
  const firstDayNum = (firstThursday.getUTCDay() + 6) % 7;
  firstThursday.setUTCDate(firstThursday.getUTCDate() - firstDayNum + 3);
  return 1 + Math.round((x.getTime() - firstThursday.getTime()) / (7 * DAY_MS));
}

/** Working days (Mon–Fri) between two days, both inclusive; negative when `end` is before `start`. */
export function workdaysBetween(start: FormulaDate, end: FormulaDate): number {
  let a = epochDay(start);
  let b = epochDay(end);
  const sign = b < a ? -1 : 1;
  if (b < a) [a, b] = [b, a];
  const total = b - a + 1;
  const weeks = Math.floor(total / 7);
  let count = weeks * 5;
  // Epoch day 0 (1970-01-01) was a Thursday: weekday = (day + 4) % 7, Sunday = 0.
  for (let day = a + weeks * 7; day <= b; day++) {
    const wd = (((day + 4) % 7) + 7) % 7;
    if (wd !== 0 && wd !== 6) count++;
  }
  return count === 0 ? 0 : sign * count;
}

// ---------------------------------------------------------------- numbers & text

/** Numbers print with at most 12 significant digits so 0.1 + 0.2 shows as 0.3. */
export function formatNumber(n: number): string {
  if (Number.isInteger(n)) return String(n);
  return String(Number(n.toPrecision(12)));
}

export function toText(v: FormulaValue): string {
  if (v === null) return '';
  if (typeof v === 'string') return v;
  if (typeof v === 'number') return formatNumber(v);
  if (typeof v === 'boolean') return v ? 'TRUE' : 'FALSE';
  if (isDate(v)) return formatIsoDate(v);
  abort(v.code, v.message);
}

const NUMERIC = /^\s*[+-]?(\d+(\.\d*)?|\.\d+)([eE][+-]?\d+)?\s*$/;

/** Coerces to a number: blank → 0, booleans → 1/0, numeric text → its number; anything else aborts with #VALUE!. */
export function toNumber(v: FormulaValue, what = 'value'): number {
  if (v === null) return 0;
  if (typeof v === 'number') return v;
  if (typeof v === 'boolean') return v ? 1 : 0;
  if (typeof v === 'string') {
    if (v.trim() === '') return 0;
    if (NUMERIC.test(v)) return Number(v);
    abort('#VALUE!', `Expected a number for ${what}, got text "${truncate(v)}"`);
  }
  if (isDate(v)) abort('#VALUE!', `Expected a number for ${what}, got a date`);
  abort(v.code, v.message);
}

/** Coerces to a date: dates pass, ISO text is parsed; blank stays null. */
export function toDate(v: FormulaValue, what = 'value'): FormulaDate | null {
  if (v === null || v === '') return null;
  if (isDate(v)) return v;
  if (typeof v === 'string') {
    const parsed = parseIsoDate(v);
    if (parsed) return parsed;
    abort('#VALUE!', `Expected a date for ${what}, got "${truncate(v)}"`);
  }
  if (isError(v)) abort(v.code, v.message);
  abort('#VALUE!', `Expected a date for ${what}`);
}

/** Truthiness for IF/AND/OR/NOT: blank and 0 and "" and "false" are false. */
export function toBoolean(v: FormulaValue): boolean {
  if (v === null) return false;
  if (typeof v === 'boolean') return v;
  if (typeof v === 'number') return v !== 0;
  if (typeof v === 'string') return v !== '' && v.toLowerCase() !== 'false';
  if (isDate(v)) return true;
  abort(v.code, v.message);
}

export function truncate(s: string, n = 40): string {
  return s.length > n ? `${s.slice(0, n)}…` : s;
}

export function checkText(s: string): string {
  if (s.length > MAX_TEXT) abort('#VALUE!', `Text result is longer than ${MAX_TEXT} characters`);
  return s;
}

export function checkNumber(n: number): number {
  if (!Number.isFinite(n)) abort('#NUM!', 'The result is not a finite number');
  return n;
}

/** The static type of a runtime value (used by tests and IF/SWITCH inference). */
export function typeOf(v: FormulaValue): StaticType {
  if (v === null) return 'any';
  if (typeof v === 'number') return 'number';
  if (typeof v === 'string') return 'text';
  if (typeof v === 'boolean') return 'boolean';
  if (isDate(v)) return 'date';
  return 'any';
}
