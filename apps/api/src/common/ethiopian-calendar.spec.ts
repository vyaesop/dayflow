import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  ecDaysInMonth,
  ecFromIso,
  ecMonthName,
  ecMonthRange,
  ecQuarterRange,
  ecToIso,
  ecYearRange,
  efyOfJdn,
  efyQuarterRange,
  efyQuarterRangeOf,
  efyRange,
  fiscalPeriodOf,
  formatEc,
  fromEthiopianTime,
  isEcLeapYear,
  isoToJdn,
  jdnToIso,
  toEthiopianTime,
  weekdayOfJdn,
  weekRange,
} from './ethiopian-calendar';

interface Vector {
  gc: string;
  ec: [number, number, number];
  weekday: number;
  ecLeap: boolean;
  daysInMonth: number;
  efy: number;
  efyQuarter: number;
}

const vectors: Vector[] = JSON.parse(
  readFileSync(join(__dirname, '../../../../packages/contracts/calendar/ethiopian-vectors.json'), 'utf8'),
).vectors;

const range = (r: { from: number; to: number }) => ({ from: jdnToIso(r.from), to: jdnToIso(r.to) });
const jdn = (iso: string) => isoToJdn(iso)!;

describe('ethiopian calendar — shared vectors', () => {
  it('has at least 200 vectors spanning 1900–2100', () => {
    expect(vectors.length).toBeGreaterThanOrEqual(200);
    expect(vectors[0].gc.startsWith('1900')).toBe(true);
    expect(vectors[vectors.length - 1].gc.startsWith('2100')).toBe(true);
  });

  it('converts every vector both ways with matching weekday, leap, month length and EFY', () => {
    for (const v of vectors) {
      const [year, month, day] = v.ec;
      expect(ecFromIso(v.gc), v.gc).toEqual({ year, month, day });
      expect(ecToIso({ year, month, day }), v.gc).toBe(v.gc);
      expect(weekdayOfJdn(jdn(v.gc)), v.gc).toBe(v.weekday);
      expect(isEcLeapYear(year), v.gc).toBe(v.ecLeap);
      expect(ecDaysInMonth(year, month), v.gc).toBe(v.daysInMonth);
      expect(efyOfJdn(jdn(v.gc)), v.gc).toBe(v.efy);
      expect(fiscalPeriodOf(v.gc, 'ethiopian').quarter, v.gc).toBe(v.efyQuarter);
    }
  });
});

describe('ethiopian calendar — reference dates', () => {
  it('knows Enkutatash shifts around Gregorian leap years', () => {
    expect(ecToIso({ year: 2017, month: 1, day: 1 })).toBe('2024-09-11');
    expect(ecToIso({ year: 2016, month: 1, day: 1 })).toBe('2023-09-12');
    expect(ecToIso({ year: 2015, month: 13, day: 6 })).toBe('2023-09-11');
    expect(ecFromIso('2024-09-22')).toEqual({ year: 2017, month: 1, day: 12 });
    expect(ecFromIso('2025-01-07')).toEqual({ year: 2017, month: 4, day: 29 });
  });

  it('formats month names in transliteration, Ge’ez and English', () => {
    expect(formatEc({ year: 2017, month: 1, day: 12 })).toBe('Meskerem 12, 2017');
    expect(formatEc({ year: 2017, month: 13, day: 5 }, 'geez')).toBe('ጳጉሜን 5, 2017');
    expect(ecMonthName(11, 'english')).toBe('July');
    expect(() => ecMonthName(14)).toThrow(RangeError);
  });
});

describe('ethiopian calendar — periods', () => {
  it('treats Pagume as its own month and rolls over the year', () => {
    expect(range(ecMonthRange(jdn('2023-09-08')))).toEqual({ from: '2023-09-06', to: '2023-09-11' }); // Pagume 2015 (6 days)
    expect(range(ecMonthRange(jdn('2024-09-08')))).toEqual({ from: '2024-09-06', to: '2024-09-10' }); // Pagume 2016 (5 days)
    expect(range(ecMonthRange(jdn('2024-09-08'), 1))).toEqual({ from: '2024-09-11', to: '2024-10-10' });
    expect(range(ecMonthRange(jdn('2024-09-11'), -1))).toEqual({ from: '2024-09-06', to: '2024-09-10' });
    expect(range(ecMonthRange(jdn('2024-09-05'), 1))).toEqual({ from: '2024-09-06', to: '2024-09-10' });
  });

  it('computes EC quarters and years', () => {
    expect(range(ecQuarterRange(jdn('2024-09-08')))).toEqual({ from: '2024-06-08', to: '2024-09-10' }); // Sene–Pagume 2016
    expect(range(ecQuarterRange(jdn('2024-09-08'), 1))).toEqual({ from: '2024-09-11', to: '2024-12-09' });
    expect(range(ecYearRange(jdn('2024-01-01')))).toEqual({ from: '2023-09-12', to: '2024-09-10' });
    expect(range(ecYearRange(jdn('2024-01-01'), 1))).toEqual({ from: '2024-09-11', to: '2025-09-10' });
  });

  it('computes Ethiopian fiscal years and quarters', () => {
    expect(range(efyRange(2017))).toEqual({ from: '2024-07-08', to: '2025-07-07' });
    expect(efyOfJdn(jdn('2024-07-07'))).toBe(2016);
    expect(efyOfJdn(jdn('2024-07-08'))).toBe(2017);
    expect(range(efyQuarterRange(2017, 1))).toEqual({ from: '2024-07-08', to: '2024-10-10' });
    expect(range(efyQuarterRange(2017, 4))).toEqual({ from: '2025-04-09', to: '2025-07-07' });
    expect(range(efyQuarterRangeOf(jdn('2024-07-07'), 1))).toEqual({ from: '2024-07-08', to: '2024-10-10' });
    // Leap Pagume (2015 EC) lies inside Q1 of 2016 EFY.
    expect(range(efyQuarterRange(2016, 1))).toEqual({ from: '2023-07-08', to: '2023-10-11' });
  });

  it('honours the week start', () => {
    // 2024-09-11 is a Wednesday.
    expect(range(weekRange(jdn('2024-09-11'), 'monday'))).toEqual({ from: '2024-09-09', to: '2024-09-15' });
    expect(range(weekRange(jdn('2024-09-11'), 'sunday'))).toEqual({ from: '2024-09-08', to: '2024-09-14' });
    expect(range(weekRange(jdn('2024-09-11'), 'saturday'))).toEqual({ from: '2024-09-07', to: '2024-09-13' });
  });

  it('fiscalPeriodOf groups by EFY quarter or Gregorian quarter', () => {
    expect(fiscalPeriodOf('2024-09-08', 'ethiopian')).toMatchObject({ year: 2017, quarter: 1, month: 13, key: 'EFY2017-Q1', monthKey: 'EC2016-13', monthLabel: 'Pagume 2016' });
    expect(fiscalPeriodOf('2024-09-08', 'gregorian')).toMatchObject({ year: 2024, quarter: 3, key: '2024-Q3', monthKey: '2024-09' });
  });
});

describe('ethiopian clock', () => {
  it('shifts six hours and splits day/night', () => {
    expect(toEthiopianTime(6, 0)).toEqual({ hour: 12, minute: 0, period: 'day' });
    expect(toEthiopianTime(7, 30)).toEqual({ hour: 1, minute: 30, period: 'day' });
    expect(toEthiopianTime(17, 59)).toEqual({ hour: 11, minute: 59, period: 'day' });
    expect(toEthiopianTime(18, 0)).toEqual({ hour: 12, minute: 0, period: 'night' });
    expect(toEthiopianTime(0, 0)).toEqual({ hour: 6, minute: 0, period: 'night' });
    for (let h = 0; h < 24; h++) expect(fromEthiopianTime(toEthiopianTime(h, 5))).toEqual({ hour: h, minute: 5 });
  });
});
