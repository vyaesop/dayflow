import {
  abort,
  checkNumber,
  checkText,
  DAY_MS,
  epochDay,
  formatDatePattern,
  formatNumber,
  type FormulaDate,
  type FormulaValue,
  isBlank,
  isDate,
  isError,
  isoWeek,
  makeDate,
  parseIsoDate,
  type StaticType,
  toBoolean,
  toDate,
  toNumber,
  toText,
  workdaysBetween,
} from './values';
import { type EcDate, efyOfEc, formatEc, gcToEc } from '../../../common/ethiopian-calendar';

/** What the evaluator hands a function besides its arguments. */
export interface CallContext {
  now: FormulaDate;
  today: FormulaDate;
}

export interface FunctionSpec {
  minArgs: number;
  maxArgs: number;
  /** Expected type per parameter; the last entry repeats for variadic functions. */
  params: StaticType[];
  /** Result type, or a function of the argument types. */
  returns: StaticType | ((args: StaticType[]) => StaticType);
  /** Lazy functions receive thunks and decide what to evaluate (IF, SWITCH). */
  lazy?: boolean;
  impl: (args: FormulaValue[], ctx: CallContext) => FormulaValue;
  lazyImpl?: (args: Array<() => FormulaValue>, ctx: CallContext) => FormulaValue;
}

const V = Infinity;

/** Rounds `x` to `digits` decimals with `mode`, avoiding binary-float drift (1.005 → 1.01). */
function roundTo(x: number, digits: number, mode: 'half' | 'up' | 'down'): number {
  const d = Math.trunc(digits);
  if (d > 15 || d < -15) abort('#NUM!', 'ROUND digits must be between -15 and 15');
  const factor = 10 ** d;
  // toPrecision(15) strips the representation error before deciding the rounding.
  const scaled = Number((Math.abs(x) * factor).toPrecision(15));
  const rounded = mode === 'half' ? Math.round(scaled) : mode === 'up' ? Math.ceil(scaled) : Math.floor(scaled);
  const result = (Math.sign(x) * rounded) / factor;
  return Object.is(result, -0) ? 0 : result;
}

/** Numbers among the arguments for SUM/AVERAGE/MIN/MAX: blanks and non-numeric text are skipped. */
function numericArgs(args: FormulaValue[]): number[] {
  const out: number[] = [];
  for (const a of args) {
    if (isError(a)) abort(a.code, a.message);
    if (a === null || a === '') continue;
    if (typeof a === 'string') {
      const n = Number(a);
      if (a.trim() !== '' && Number.isFinite(n)) out.push(n);
      continue;
    }
    if (isDate(a)) abort('#VALUE!', 'Dates cannot be summed; use MIN/MAX or DAYS');
    out.push(toNumber(a));
  }
  return out;
}

/** The Ethiopian date of a formula date's calendar day; null when blank. */
function ecOf(v: FormulaValue, what: string): EcDate | null {
  const date = toDate(v, what);
  if (!date) return null;
  const x = new Date(date.ms);
  return gcToEc({ year: x.getUTCFullYear(), month: x.getUTCMonth() + 1, day: x.getUTCDate() });
}

function datesOnly(args: FormulaValue[]): FormulaDate[] | null {
  const present = args.filter((a) => !isBlank(a));
  if (present.length === 0 || !present.every(isDate)) return null;
  return present as FormulaDate[];
}

function codePoints(s: string): string[] {
  return Array.from(s);
}

function nonNegativeInt(v: FormulaValue, fn: string, what: string): number {
  const n = Math.trunc(toNumber(v, `${fn} ${what}`));
  if (n < 0) abort('#VALUE!', `${fn} ${what} must not be negative`);
  return n;
}

/** Equality/ordering shared by the comparison operators and SWITCH. */
export function compareValues(a: FormulaValue, b: FormulaValue): number {
  if (isError(a)) abort(a.code, a.message);
  if (isError(b)) abort(b.code, b.message);
  if (a === null && b === null) return 0;
  if (isDate(a) || isDate(b)) {
    if (a === null || a === '') return -1;
    if (b === null || b === '') return 1;
    const da = isDate(a) ? a : typeof a === 'string' ? parseIsoDate(a) : null;
    const db = isDate(b) ? b : typeof b === 'string' ? parseIsoDate(b) : null;
    if (da && db) return Math.sign(da.ms - db.ms);
    return textCompare(toText(a), toText(b));
  }
  const x = a === null ? blankLike(b) : a;
  const y = b === null ? blankLike(a) : b;
  if (typeof x === 'number' && typeof y === 'number') return Math.sign(x - y);
  if (typeof x === 'boolean' && typeof y === 'boolean') return Number(x) - Number(y);
  if (typeof x === 'number' && typeof y === 'string' && y.trim() !== '' && Number.isFinite(Number(y))) {
    return Math.sign(x - Number(y));
  }
  if (typeof y === 'number' && typeof x === 'string' && x.trim() !== '' && Number.isFinite(Number(x))) {
    return Math.sign(Number(x) - y);
  }
  return textCompare(toText(x), toText(y));
}

function blankLike(other: FormulaValue): FormulaValue {
  if (typeof other === 'number') return 0;
  if (typeof other === 'boolean') return false;
  return '';
}

/** Case-insensitive, locale-independent ordering. */
function textCompare(a: string, b: string): number {
  const x = a.toLowerCase();
  const y = b.toLowerCase();
  return x < y ? -1 : x > y ? 1 : 0;
}

/**
 * TEXT(number, pattern): `0`/`#` digit slots, `,` thousands separators, `.`
 * decimals, a trailing `%` scales by 100; anything else is literal text
 * around the number. Dates are formatted with FORMAT_DATE tokens.
 */
export function formatNumberPattern(n: number, pattern: string): string {
  const m = /^([^0#.,%]*)([0#,]*)(?:\.([0#]*))?(%?)(.*)$/s.exec(pattern);
  if (!m || (!m[2] && m[3] === undefined)) return `${pattern}${formatNumber(n)}`;
  const [, prefix, intPart, fracPart = '', percent, suffix] = m;
  const value = percent ? n * 100 : n;
  const maxDecimals = fracPart.length;
  const minDecimals = fracPart.replace(/#+$/, '').length;
  const minInt = (intPart.replace(/,/g, '').match(/0/g) ?? []).length;
  const grouping = intPart.includes(',');

  const fixed = roundTo(Math.abs(value), maxDecimals, 'half').toFixed(maxDecimals);
  let [whole, frac = ''] = fixed.split('.');
  while (frac.length > minDecimals && frac.endsWith('0')) frac = frac.slice(0, -1);
  if (whole === '0' && minInt === 0 && (frac.length > 0 || maxDecimals > 0)) whole = '';
  whole = whole.padStart(minInt, '0');
  if (grouping) whole = whole.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  const body = frac.length ? `${whole}.${frac}` : whole || '0';
  const sign = value < 0 && Number(fixed) !== 0 ? '-' : '';
  return `${sign}${prefix}${body}${percent}${suffix}`;
}

const DEFAULT_DATE_FORMAT = 'MMM D, YYYY';

function addDays(d: FormulaDate, days: number): FormulaDate {
  const whole = d.hasTime ? days : Math.trunc(days);
  return makeDate(d.ms + whole * DAY_MS, d.hasTime);
}

function dayDiff(end: FormulaDate, start: FormulaDate): number {
  if (!end.hasTime && !start.hasTime) return epochDay(end) - epochDay(start);
  return Number(((end.ms - start.ms) / DAY_MS).toPrecision(12));
}

export const FUNCTIONS: Record<string, FunctionSpec> = {
  // ------------------------------------------------------------ logic
  IF: {
    minArgs: 2,
    maxArgs: 3,
    params: ['boolean', 'any', 'any'],
    returns: (t) => (t.length < 3 ? t[1] : t[1] === t[2] ? t[1] : 'any'),
    lazy: true,
    impl: () => null,
    lazyImpl: ([cond, then, otherwise]) => (toBoolean(cond()) ? then() : otherwise ? otherwise() : null),
  },
  AND: {
    minArgs: 1,
    maxArgs: V,
    params: ['boolean'],
    returns: 'boolean',
    impl: (args) => args.map(toBoolean).every(Boolean),
  },
  OR: {
    minArgs: 1,
    maxArgs: V,
    params: ['boolean'],
    returns: 'boolean',
    impl: (args) => args.map(toBoolean).some(Boolean),
  },
  NOT: { minArgs: 1, maxArgs: 1, params: ['boolean'], returns: 'boolean', impl: ([a]) => !toBoolean(a) },
  SWITCH: {
    minArgs: 3,
    maxArgs: V,
    params: ['any'],
    returns: (t) => {
      const rest = t.slice(1);
      const results = rest.filter((_, i) => i % 2 === 1);
      if (rest.length % 2 === 1) results.push(rest[rest.length - 1]);
      return results.length > 0 && results.every((r) => r === results[0]) ? results[0] : 'any';
    },
    lazy: true,
    impl: () => null,
    lazyImpl: (args) => {
      const subject = args[0]();
      if (isError(subject)) return subject;
      const rest = args.slice(1);
      const pairs = Math.floor(rest.length / 2);
      for (let i = 0; i < pairs; i++) {
        if (compareValues(subject, rest[i * 2]()) === 0) return rest[i * 2 + 1]();
      }
      if (rest.length % 2 === 1) return rest[rest.length - 1]();
      abort('#N/A', 'SWITCH found no matching case and has no default');
    },
  },
  ISBLANK: { minArgs: 1, maxArgs: 1, params: ['any'], returns: 'boolean', impl: ([a]) => isBlank(a) },

  // ------------------------------------------------------------ math
  SUM: {
    minArgs: 1,
    maxArgs: V,
    params: ['number'],
    returns: 'number',
    impl: (args) => checkNumber(numericArgs(args).reduce((s, n) => s + n, 0)),
  },
  AVERAGE: {
    minArgs: 1,
    maxArgs: V,
    params: ['number'],
    returns: 'number',
    impl: (args) => {
      const nums = numericArgs(args);
      if (nums.length === 0) abort('#DIV/0!', 'AVERAGE of no numbers');
      return checkNumber(nums.reduce((s, n) => s + n, 0) / nums.length);
    },
  },
  MIN: {
    minArgs: 1,
    maxArgs: V,
    params: ['any'],
    returns: (t) => (t.length > 0 && t.every((x) => x === 'date') ? 'date' : 'number'),
    impl: (args) => {
      const dates = datesOnly(args);
      if (dates) return dates.reduce((m, d) => (d.ms < m.ms ? d : m));
      const nums = numericArgs(args);
      return nums.length ? Math.min(...nums) : 0;
    },
  },
  MAX: {
    minArgs: 1,
    maxArgs: V,
    params: ['any'],
    returns: (t) => (t.length > 0 && t.every((x) => x === 'date') ? 'date' : 'number'),
    impl: (args) => {
      const dates = datesOnly(args);
      if (dates) return dates.reduce((m, d) => (d.ms > m.ms ? d : m));
      const nums = numericArgs(args);
      return nums.length ? Math.max(...nums) : 0;
    },
  },
  ROUND: {
    minArgs: 1,
    maxArgs: 2,
    params: ['number', 'number'],
    returns: 'number',
    impl: ([x, d]) => roundTo(toNumber(x), d === undefined ? 0 : toNumber(d), 'half'),
  },
  ROUNDUP: {
    minArgs: 1,
    maxArgs: 2,
    params: ['number', 'number'],
    returns: 'number',
    impl: ([x, d]) => roundTo(toNumber(x), d === undefined ? 0 : toNumber(d), 'up'),
  },
  ROUNDDOWN: {
    minArgs: 1,
    maxArgs: 2,
    params: ['number', 'number'],
    returns: 'number',
    impl: ([x, d]) => roundTo(toNumber(x), d === undefined ? 0 : toNumber(d), 'down'),
  },
  ABS: { minArgs: 1, maxArgs: 1, params: ['number'], returns: 'number', impl: ([x]) => Math.abs(toNumber(x)) },
  MOD: {
    minArgs: 2,
    maxArgs: 2,
    params: ['number', 'number'],
    returns: 'number',
    impl: ([a, b]) => {
      const n = toNumber(a);
      const d = toNumber(b);
      if (d === 0) abort('#DIV/0!', 'MOD by zero');
      // The result takes the divisor's sign, as in spreadsheets.
      return Number((n - d * Math.floor(n / d)).toPrecision(15));
    },
  },
  POWER: {
    minArgs: 2,
    maxArgs: 2,
    params: ['number', 'number'],
    returns: 'number',
    impl: ([a, b]) => power(toNumber(a), toNumber(b)),
  },
  SQRT: {
    minArgs: 1,
    maxArgs: 1,
    params: ['number'],
    returns: 'number',
    impl: ([x]) => {
      const n = toNumber(x);
      if (n < 0) abort('#NUM!', 'SQRT of a negative number');
      return Math.sqrt(n);
    },
  },

  // ------------------------------------------------------------ text
  CONCATENATE: {
    minArgs: 1,
    maxArgs: V,
    params: ['text'],
    returns: 'text',
    impl: (args) => checkText(args.map(toText).join('')),
  },
  LEFT: {
    minArgs: 1,
    maxArgs: 2,
    params: ['text', 'number'],
    returns: 'text',
    impl: ([s, n]) => codePoints(toText(s)).slice(0, n === undefined ? 1 : nonNegativeInt(n, 'LEFT', 'length')).join(''),
  },
  RIGHT: {
    minArgs: 1,
    maxArgs: 2,
    params: ['text', 'number'],
    returns: 'text',
    impl: ([s, n]) => {
      const chars = codePoints(toText(s));
      const count = n === undefined ? 1 : nonNegativeInt(n, 'RIGHT', 'length');
      return count === 0 ? '' : chars.slice(-count).join('');
    },
  },
  LEN: { minArgs: 1, maxArgs: 1, params: ['text'], returns: 'number', impl: ([s]) => codePoints(toText(s)).length },
  UPPER: { minArgs: 1, maxArgs: 1, params: ['text'], returns: 'text', impl: ([s]) => toText(s).toUpperCase() },
  LOWER: { minArgs: 1, maxArgs: 1, params: ['text'], returns: 'text', impl: ([s]) => toText(s).toLowerCase() },
  TRIM: {
    minArgs: 1,
    maxArgs: 1,
    params: ['text'],
    returns: 'text',
    impl: ([s]) => toText(s).trim().replace(/\s+/g, ' '),
  },
  REPLACE: {
    minArgs: 4,
    maxArgs: 4,
    params: ['text', 'number', 'number', 'text'],
    returns: 'text',
    impl: ([s, start, count, replacement]) => {
      const chars = codePoints(toText(s));
      const from = Math.trunc(toNumber(start, 'REPLACE start'));
      if (from < 1) abort('#VALUE!', 'REPLACE start must be 1 or more');
      const n = nonNegativeInt(count, 'REPLACE', 'length');
      return checkText([...chars.slice(0, from - 1), toText(replacement), ...chars.slice(from - 1 + n)].join(''));
    },
  },
  SUBSTITUTE: {
    minArgs: 3,
    maxArgs: 4,
    params: ['text', 'text', 'text', 'number'],
    returns: 'text',
    impl: ([s, search, replacement, instance]) => {
      const text = toText(s);
      const find = toText(search);
      const repl = toText(replacement);
      if (find === '') return text;
      if (instance === undefined) return checkText(text.split(find).join(repl));
      const nth = Math.trunc(toNumber(instance, 'SUBSTITUTE instance'));
      if (nth < 1) abort('#VALUE!', 'SUBSTITUTE instance must be 1 or more');
      let index = -1;
      for (let i = 0; i < nth; i++) {
        index = text.indexOf(find, index + 1);
        if (index === -1) return text;
      }
      return checkText(text.slice(0, index) + repl + text.slice(index + find.length));
    },
  },
  TEXT: {
    minArgs: 1,
    maxArgs: 2,
    params: ['any', 'text'],
    returns: 'text',
    impl: ([value, pattern]) => {
      if (isError(value)) abort(value.code, value.message);
      if (pattern === undefined || isBlank(pattern)) return toText(value);
      const fmt = toText(pattern);
      if (isDate(value)) return formatDatePattern(value, fmt);
      if (value === null) return '';
      if (typeof value === 'string' && (value.trim() === '' || !Number.isFinite(Number(value)))) return value;
      return checkText(formatNumberPattern(toNumber(value), fmt));
    },
  },

  // ------------------------------------------------------------ dates
  FORMAT_DATE: {
    minArgs: 1,
    maxArgs: 2,
    params: ['date', 'text'],
    returns: 'text',
    impl: ([d, pattern]) => {
      const date = toDate(d, 'FORMAT_DATE');
      if (!date) return '';
      return formatDatePattern(date, pattern === undefined || isBlank(pattern) ? DEFAULT_DATE_FORMAT : toText(pattern));
    },
  },
  TODAY: { minArgs: 0, maxArgs: 0, params: [], returns: 'date', impl: (_args, ctx) => ctx.today },
  NOW: { minArgs: 0, maxArgs: 0, params: [], returns: 'date', impl: (_args, ctx) => ctx.now },
  DAYS: {
    minArgs: 2,
    maxArgs: 2,
    params: ['date', 'date'],
    returns: 'number',
    impl: ([end, start]) => {
      const e = toDate(end, 'DAYS end');
      const s = toDate(start, 'DAYS start');
      return e && s ? dayDiff(e, s) : null;
    },
  },
  WORKDAYS: {
    minArgs: 2,
    maxArgs: 2,
    params: ['date', 'date'],
    returns: 'number',
    impl: ([end, start]) => {
      const e = toDate(end, 'WORKDAYS end');
      const s = toDate(start, 'WORKDAYS start');
      return e && s ? workdaysBetween(s, e) : null;
    },
  },
  ADD_DAYS: {
    minArgs: 2,
    maxArgs: 2,
    params: ['date', 'number'],
    returns: 'date',
    impl: ([d, n]) => {
      const date = toDate(d, 'ADD_DAYS');
      return date ? addDays(date, toNumber(n, 'ADD_DAYS days')) : null;
    },
  },
  YEAR: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => {
      const date = toDate(d, 'YEAR');
      return date ? new Date(date.ms).getUTCFullYear() : null;
    },
  },
  MONTH: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => {
      const date = toDate(d, 'MONTH');
      return date ? new Date(date.ms).getUTCMonth() + 1 : null;
    },
  },
  DAY: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => {
      const date = toDate(d, 'DAY');
      return date ? new Date(date.ms).getUTCDate() : null;
    },
  },
  WEEKNUM: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => {
      const date = toDate(d, 'WEEKNUM');
      return date ? isoWeek(date) : null;
    },
  },
  // Ethiopian calendar (docs/api/ethiopian-calendar.md). Dates stay Gregorian; these read them in EC.
  ETDATE: {
    minArgs: 1,
    maxArgs: 2,
    params: ['date', 'text'],
    returns: 'text',
    impl: ([d, style]) => {
      const ec = ecOf(d, 'ETDATE');
      if (!ec) return null;
      const s = style === undefined || isBlank(style) ? 'translit' : toText(style).toLowerCase();
      if (s !== 'translit' && s !== 'geez' && s !== 'english') abort('#VALUE!', 'ETDATE style must be "translit", "geez" or "english"');
      return formatEc(ec, s);
    },
  },
  ETYEAR: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => ecOf(d, 'ETYEAR')?.year ?? null,
  },
  ETMONTH: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => ecOf(d, 'ETMONTH')?.month ?? null,
  },
  ETDAY: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => ecOf(d, 'ETDAY')?.day ?? null,
  },
  EFY: {
    minArgs: 1,
    maxArgs: 1,
    params: ['date'],
    returns: 'number',
    impl: ([d]) => {
      const ec = ecOf(d, 'EFY');
      return ec ? efyOfEc(ec) : null;
    },
  },
  DATEVALUE: {
    minArgs: 1,
    maxArgs: 1,
    params: ['text'],
    returns: 'date',
    impl: ([s]) => {
      if (isDate(s)) return s;
      if (isBlank(s)) return null;
      const parsed = parseIsoDate(toText(s));
      if (!parsed) abort('#VALUE!', `DATEVALUE cannot read "${toText(s)}" — use YYYY-MM-DD`);
      return parsed;
    },
  },
};

export function power(base: number, exponent: number): number {
  if (base === 0 && exponent < 0) abort('#DIV/0!', 'Zero raised to a negative power');
  const result = base ** exponent;
  if (Number.isNaN(result)) abort('#NUM!', 'POWER has no real result');
  return checkNumber(result);
}
