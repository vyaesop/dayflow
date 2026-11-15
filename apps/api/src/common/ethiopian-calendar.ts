/**
 * Ethiopian (Ge'ez) calendar arithmetic. Pure and dependency free; the Dart
 * port in `apps/mobile/lib/core/ethiopian_calendar.dart` behaves identically
 * and both are checked against `packages/contracts/calendar/ethiopian-vectors.json`.
 *
 * Conventions (see docs/api/ethiopian-calendar.md):
 *  - Amete Mihret era. Meskerem 1, 1 EC = Julian Day Number 1724221.
 *  - 12 months of 30 days, then Pagume with 5 days, or 6 when the EC year is
 *    a leap year: `(year + 1) % 4 === 0` (2011, 2015, 2019 …).
 *  - Gregorian dates are proleptic Gregorian, handled as plain y/m/d (no time
 *    zones): storage stays Gregorian ISO `YYYY-MM-DD`; conversion happens only
 *    at display/input and in calendar-aware computations.
 *  - Ethiopian fiscal year (EFY): Hamle 1 – Sene 30. It is numbered by the EC
 *    year in which it ends, as the Ethiopian government does ("2017 EFY" =
 *    Hamle 1, 2016 EC – Sene 30, 2017 EC = 8 Jul 2024 – 7 Jul 2025). Quarters:
 *    Q1 Hamle–Meskerem (incl. Pagume), Q2 Tikimt–Tahsas, Q3 Tir–Megabit,
 *    Q4 Miyazia–Sene.
 *  - EC calendar quarters: Q1 Meskerem–Hidar, Q2 Tahsas–Yekatit,
 *    Q3 Megabit–Ginbot, Q4 Sene–Pagume.
 */

export interface GcDate {
  year: number;
  month: number; // 1–12
  day: number;
}

export interface EcDate {
  year: number;
  month: number; // 1–13 (13 = Pagume)
  day: number;
}

export type CalendarSystem = 'gregorian' | 'ethiopian';
export type WeekStart = 'monday' | 'sunday' | 'saturday';

export const EC_EPOCH_JDN = 1724221;

export const EC_MONTHS = [
  { translit: 'Meskerem', geez: 'መስከረም', english: 'September', short: 'Mes' },
  { translit: 'Tikimt', geez: 'ጥቅምት', english: 'October', short: 'Tik' },
  { translit: 'Hidar', geez: 'ኅዳር', english: 'November', short: 'Hid' },
  { translit: 'Tahsas', geez: 'ታኅሣሥ', english: 'December', short: 'Tah' },
  { translit: 'Tir', geez: 'ጥር', english: 'January', short: 'Tir' },
  { translit: 'Yekatit', geez: 'የካቲት', english: 'February', short: 'Yek' },
  { translit: 'Megabit', geez: 'መጋቢት', english: 'March', short: 'Meg' },
  { translit: 'Miyazia', geez: 'ሚያዝያ', english: 'April', short: 'Miy' },
  { translit: 'Ginbot', geez: 'ግንቦት', english: 'May', short: 'Gin' },
  { translit: 'Sene', geez: 'ሰኔ', english: 'June', short: 'Sen' },
  { translit: 'Hamle', geez: 'ሐምሌ', english: 'July', short: 'Ham' },
  { translit: 'Nehase', geez: 'ነሐሴ', english: 'August', short: 'Neh' },
  { translit: 'Pagume', geez: 'ጳጉሜን', english: 'Pagume', short: 'Pag' },
] as const;

/** Sunday-first, matching `Date.getUTCDay()`. */
export const EC_WEEKDAYS = [
  { translit: 'Ehud', geez: 'እሑድ', english: 'Sunday' },
  { translit: 'Segno', geez: 'ሰኞ', english: 'Monday' },
  { translit: 'Maksegno', geez: 'ማክሰኞ', english: 'Tuesday' },
  { translit: 'Rob', geez: 'ረቡዕ', english: 'Wednesday' },
  { translit: 'Hamus', geez: 'ሐሙስ', english: 'Thursday' },
  { translit: 'Arb', geez: 'ዓርብ', english: 'Friday' },
  { translit: 'Kidame', geez: 'ቅዳሜ', english: 'Saturday' },
] as const;

const floorDiv = (a: number, b: number) => Math.floor(a / b);

// ------------------------------------------------------------ Gregorian ↔ JDN

/** Julian Day Number of a proleptic Gregorian date. */
export function gcToJdn({ year, month, day }: GcDate): number {
  const a = floorDiv(14 - month, 12);
  const y = year + 4800 - a;
  const m = month + 12 * a - 3;
  return day + floorDiv(153 * m + 2, 5) + 365 * y + floorDiv(y, 4) - floorDiv(y, 100) + floorDiv(y, 400) - 32045;
}

export function jdnToGc(jdn: number): GcDate {
  const a = jdn + 32044;
  const b = floorDiv(4 * a + 3, 146097);
  const c = a - floorDiv(146097 * b, 4);
  const d = floorDiv(4 * c + 3, 1461);
  const e = c - floorDiv(1461 * d, 4);
  const m = floorDiv(5 * e + 2, 153);
  return {
    day: e - floorDiv(153 * m + 2, 5) + 1,
    month: m + 3 - 12 * floorDiv(m, 10),
    year: 100 * b + d - 4800 + floorDiv(m, 10),
  };
}

// ------------------------------------------------------------- Ethiopian ↔ JDN

export function isEcLeapYear(year: number): boolean {
  return ((year + 1) % 4 + 4) % 4 === 0;
}

export function ecDaysInMonth(year: number, month: number): number {
  if (month < 13) return 30;
  return isEcLeapYear(year) ? 6 : 5;
}

export function ecDaysInYear(year: number): number {
  return isEcLeapYear(year) ? 366 : 365;
}

export function isValidEcDate({ year, month, day }: EcDate): boolean {
  return Number.isInteger(year) && Number.isInteger(month) && Number.isInteger(day) && month >= 1 && month <= 13 && day >= 1 && day <= ecDaysInMonth(year, month);
}

export function ecToJdn({ year, month, day }: EcDate): number {
  return EC_EPOCH_JDN + 365 * (year - 1) + floorDiv(year, 4) + 30 * (month - 1) + day - 1;
}

export function jdnToEc(jdn: number): EcDate {
  let year = floorDiv(4 * (jdn - EC_EPOCH_JDN) + 1463, 1461);
  while (ecToJdn({ year: year + 1, month: 1, day: 1 }) <= jdn) year++;
  while (ecToJdn({ year, month: 1, day: 1 }) > jdn) year--;
  const doy = jdn - ecToJdn({ year, month: 1, day: 1 });
  return { year, month: floorDiv(doy, 30) + 1, day: (doy % 30) + 1 };
}

export const gcToEc = (gc: GcDate): EcDate => jdnToEc(gcToJdn(gc));
export const ecToGc = (ec: EcDate): GcDate => jdnToGc(ecToJdn(ec));

// --------------------------------------------------------------- ISO helpers

const ISO = /^(-?\d{4,})-(\d{2})-(\d{2})/;

export function parseIso(iso: string): GcDate | null {
  const m = ISO.exec(iso);
  if (!m) return null;
  return { year: Number(m[1]), month: Number(m[2]), day: Number(m[3]) };
}

export function formatIso({ year, month, day }: GcDate): string {
  return `${String(year).padStart(4, '0')}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

export const isoToJdn = (iso: string): number | null => {
  const gc = parseIso(iso);
  return gc ? gcToJdn(gc) : null;
};
export const jdnToIso = (jdn: number): string => formatIso(jdnToGc(jdn));

export function ecFromIso(iso: string): EcDate | null {
  const gc = parseIso(iso);
  return gc ? gcToEc(gc) : null;
}

export const ecToIso = (ec: EcDate): string => formatIso(ecToGc(ec));

/** 0 = Sunday … 6 = Saturday (the weekday is the same in both calendars). */
export function weekdayOfJdn(jdn: number): number {
  return (((jdn + 1) % 7) + 7) % 7;
}

// ----------------------------------------------------------------- formatting

export type MonthNameStyle = 'translit' | 'geez' | 'english' | 'short';

export function ecMonthName(month: number, style: MonthNameStyle = 'translit'): string {
  const m = EC_MONTHS[month - 1];
  if (!m) throw new RangeError(`Ethiopian month ${month} is out of range`);
  return m[style];
}

/** "Meskerem 12, 2017" (or "መስከረም 12, 2017" with `geez`). */
export function formatEc(ec: EcDate, style: MonthNameStyle = 'translit'): string {
  return `${ecMonthName(ec.month, style)} ${ec.day}, ${ec.year}`;
}

// ------------------------------------------------------------------- periods

export interface JdnRange {
  from: number;
  to: number; // inclusive
}

const WEEK_START_DAY: Record<WeekStart, number> = { sunday: 0, monday: 1, saturday: 6 };

/** The 7-day week containing `jdn` (weeks are the same in both calendars). */
export function weekRange(jdn: number, weekStart: WeekStart = 'monday'): JdnRange {
  const offset = (weekdayOfJdn(jdn) - WEEK_START_DAY[weekStart] + 7) % 7;
  return { from: jdn - offset, to: jdn - offset + 6 };
}

/** The EC month containing `jdn`, shifted by `delta` months (Pagume counts as a month). */
export function ecMonthRange(jdn: number, delta = 0): JdnRange {
  const ec = jdnToEc(jdn);
  const index = ec.year * 13 + (ec.month - 1) + delta;
  const year = floorDiv(index, 13);
  const month = index - year * 13 + 1;
  const from = ecToJdn({ year, month, day: 1 });
  return { from, to: from + ecDaysInMonth(year, month) - 1 };
}

/** EC calendar quarter (1–4) of a month: Q4 holds Sene, Hamle, Nehase and Pagume. */
export function ecQuarterOfMonth(month: number): number {
  return month >= 10 ? 4 : Math.ceil(month / 3);
}

const EC_QUARTER_MONTHS: Record<number, [number, number]> = { 1: [1, 3], 2: [4, 6], 3: [7, 9], 4: [10, 13] };

export function ecQuarterRange(jdn: number, delta = 0): JdnRange {
  const ec = jdnToEc(jdn);
  const index = ec.year * 4 + ecQuarterOfMonth(ec.month) - 1 + delta;
  const year = floorDiv(index, 4);
  const q = index - year * 4 + 1;
  const [first, last] = EC_QUARTER_MONTHS[q];
  return { from: ecToJdn({ year, month: first, day: 1 }), to: ecToJdn({ year, month: last, day: ecDaysInMonth(year, last) }) };
}

export function ecYearRange(jdn: number, delta = 0): JdnRange {
  const year = jdnToEc(jdn).year + delta;
  return { from: ecToJdn({ year, month: 1, day: 1 }), to: ecToJdn({ year: year + 1, month: 1, day: 1 }) - 1 };
}

// ------------------------------------------------------------ fiscal year

/** EFY number of an EC date: Hamle (11), Nehase (12) and Pagume (13) belong to the next EFY. */
export function efyOfEc(ec: EcDate): number {
  return ec.month >= 11 ? ec.year + 1 : ec.year;
}

export const efyOfJdn = (jdn: number): number => efyOfEc(jdnToEc(jdn));

/** EFY quarter 1–4: Q1 Hamle–Meskerem, Q2 Tikimt–Tahsas, Q3 Tir–Megabit, Q4 Miyazia–Sene. */
export function efyQuarterOfMonth(month: number): number {
  if (month >= 11 || month === 1) return 1;
  if (month <= 4) return 2;
  if (month <= 7) return 3;
  return 4;
}

/** Hamle 1 of EFY − 1 … Sene 30 of EFY. */
export function efyRange(efy: number): JdnRange {
  return { from: ecToJdn({ year: efy - 1, month: 11, day: 1 }), to: ecToJdn({ year: efy, month: 10, day: 30 }) };
}

const EFY_QUARTER_SPAN: Record<number, [number, number, number, number]> = {
  // [yearOffset, firstMonth, yearOffsetEnd, lastMonth] relative to the EFY number
  1: [-1, 11, 0, 1],
  2: [0, 2, 0, 4],
  3: [0, 5, 0, 7],
  4: [0, 8, 0, 10],
};

export function efyQuarterRange(efy: number, quarter: number): JdnRange {
  const [yo, first, yo2, last] = EFY_QUARTER_SPAN[quarter];
  return { from: ecToJdn({ year: efy + yo, month: first, day: 1 }), to: ecToJdn({ year: efy + yo2, month: last, day: 30 }) };
}

/** The EFY quarter containing `jdn`, shifted by `delta` quarters. */
export function efyQuarterRangeOf(jdn: number, delta = 0): JdnRange {
  const ec = jdnToEc(jdn);
  const index = efyOfEc(ec) * 4 + efyQuarterOfMonth(ec.month) - 1 + delta;
  const efy = floorDiv(index, 4);
  return efyQuarterRange(efy, index - efy * 4 + 1);
}

export interface FiscalPeriod {
  calendar: CalendarSystem;
  /** Fiscal year number: EFY for `ethiopian`, the Gregorian year for `gregorian`. */
  year: number;
  quarter: number;
  /** Calendar month in that system (1–13 for EC). */
  month: number;
  /** Stable sort/group key, e.g. `EFY2017-Q1`, `2024-Q3`. */
  key: string;
  /** Display label, e.g. `2017 EFY Q1`, `Q3 2024`. */
  label: string;
  /** `YYYY-MM` style month key: `EC2017-13` or `2024-09`. */
  monthKey: string;
  monthLabel: string;
}

/**
 * The fiscal period of a Gregorian ISO date. `ethiopian` → EFY and its
 * quarter (plus the EC month); `gregorian` → the Gregorian calendar year and
 * quarter. Used by agile reports and budget roll-ups.
 */
export function fiscalPeriodOf(date: string | GcDate, calendar: CalendarSystem): FiscalPeriod {
  const gc = typeof date === 'string' ? parseIso(date) : date;
  if (!gc) throw new RangeError(`Not an ISO date: ${String(date)}`);
  if (calendar === 'ethiopian') {
    const ec = gcToEc(gc);
    const year = efyOfEc(ec);
    const quarter = efyQuarterOfMonth(ec.month);
    return {
      calendar,
      year,
      quarter,
      month: ec.month,
      key: `EFY${year}-Q${quarter}`,
      label: `${year} EFY Q${quarter}`,
      monthKey: `EC${ec.year}-${String(ec.month).padStart(2, '0')}`,
      monthLabel: `${ecMonthName(ec.month)} ${ec.year}`,
    };
  }
  const quarter = Math.ceil(gc.month / 3);
  const monthKey = `${String(gc.year).padStart(4, '0')}-${String(gc.month).padStart(2, '0')}`;
  return {
    calendar,
    year: gc.year,
    quarter,
    month: gc.month,
    key: `${gc.year}-Q${quarter}`,
    label: `Q${quarter} ${gc.year}`,
    monthKey,
    monthLabel: monthKey,
  };
}

// ------------------------------------------------------------ Ethiopian clock

export interface EthiopianTime {
  /** 1–12; the Ethiopian day starts at 12 o'clock = 06:00. */
  hour: number;
  minute: number;
  /** `day` 06:00–17:59, `night` 18:00–05:59. */
  period: 'day' | 'night';
}

export function toEthiopianTime(hour24: number, minute = 0): EthiopianTime {
  const h = ((hour24 % 24) + 24) % 24;
  const shifted = (h + 18) % 12; // 06→0, 07→1 … 05→11
  return { hour: shifted === 0 ? 12 : shifted, minute, period: h >= 6 && h < 18 ? 'day' : 'night' };
}

export function fromEthiopianTime({ hour, minute, period }: EthiopianTime): { hour: number; minute: number } {
  const base = (hour % 12) + 6; // 12→6, 1→7 … 11→17
  return { hour: period === 'day' ? base : (base + 12) % 24, minute };
}
