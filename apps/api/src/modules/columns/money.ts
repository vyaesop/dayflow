/**
 * Exact decimal money arithmetic for currency columns. Amounts travel and are
 * stored as canonical decimal strings (`"1234.50"`) and are summed as scaled
 * BigInts, never as floats, so a 500M budget adds up to the cent.
 */

/** Most fractional digits a currency amount may carry. */
export const MAX_DECIMALS = 6;
/** Most integer digits (keeps every amount exactly representable as a float8 for filtering). */
export const MAX_INTEGER_DIGITS = 15;
/** The shape of a stored amount — also used verbatim by the SQL filter path. */
export const STORED_AMOUNT = /^-?\d{1,15}(\.\d{1,6})?$/;
const INPUT_AMOUNT = /^([+-])?(\d+)(?:\.(\d+))?$/;

const SCALE = 10n ** BigInt(MAX_DECIMALS);

/** A parsed amount: integer units of 10^-6. */
export type Units = bigint;

/** Parses a canonical or user-entered decimal string to units, rounding half away from zero at 6 places; null when invalid. */
export function parseUnits(input: string): Units | null {
  const m = INPUT_AMOUNT.exec(input.trim());
  if (!m) return null;
  const [, sign, intPart, fracRaw = ''] = m;
  const frac = (fracRaw + '0'.repeat(MAX_DECIMALS + 1)).slice(0, MAX_DECIMALS + 1);
  let units = BigInt(intPart) * SCALE + BigInt(frac.slice(0, MAX_DECIMALS));
  if (Number(frac[MAX_DECIMALS]) >= 5) units += 1n;
  return sign === '-' ? -units : units;
}

/** Rounds units to `decimals` places, half away from zero. */
export function roundUnits(units: Units, decimals: number): Units {
  const step = 10n ** BigInt(MAX_DECIMALS - decimals);
  if (step === 1n) return units;
  const negative = units < 0n;
  const abs = negative ? -units : units;
  const rest = abs % step;
  let rounded = abs - rest;
  if (rest * 2n >= step) rounded += step;
  return negative ? -rounded : rounded;
}

/** Units as a decimal string with exactly `decimals` fractional digits (rounded half away from zero). */
export function formatUnits(units: Units, decimals: number): string {
  const rounded = roundUnits(units, decimals);
  const negative = rounded < 0n;
  const abs = negative ? -rounded : rounded;
  const intPart = (abs / SCALE).toString();
  const frac = (abs % SCALE).toString().padStart(MAX_DECIMALS, '0').slice(0, decimals);
  const text = decimals > 0 ? `${intPart}.${frac}` : intPart;
  return negative && rounded !== 0n ? `-${text}` : text;
}

/** Canonicalises an amount to `decimals` places; null when it is not a decimal number. */
export function canonicalAmount(input: string, decimals: number): string | null {
  const units = parseUnits(input);
  return units === null ? null : formatUnits(units, decimals);
}

/** The integer digit count of an amount (for the range check). */
export function integerDigits(amount: string): number {
  return amount.replace(/^-/, '').split('.')[0].replace(/^0+(?=\d)/, '').length;
}

/** Exact sum of decimal strings (invalid ones are skipped). */
export function sumAmounts(amounts: Iterable<string>): Units {
  let total = 0n;
  for (const a of amounts) {
    const u = parseUnits(a);
    if (u !== null) total += u;
  }
  return total;
}

/** A float for filters, sorting and formulas; null unless `amount` has the stored shape. */
export function amountNumber(amount: unknown): number | null {
  return typeof amount === 'string' && STORED_AMOUNT.test(amount) ? Number(amount) : null;
}

/**
 * Totals per currency — different currencies are never added together.
 * Returns `[currency, total, decimals]` in first-seen order, with the total
 * formatted to the most decimals any contributing amount used.
 */
export function totalsByCurrency(
  cells: Iterable<{ amount: string; currency: string; decimals?: number }>,
): Array<{ currency: string; total: string; count: number }> {
  const byCurrency = new Map<string, { units: Units; decimals: number; count: number }>();
  for (const cell of cells) {
    const units = parseUnits(cell.amount);
    if (units === null) continue;
    const decimals = cell.decimals ?? fractionDigits(cell.amount);
    const entry = byCurrency.get(cell.currency) ?? { units: 0n, decimals: 0, count: 0 };
    entry.units += units;
    entry.decimals = Math.max(entry.decimals, decimals);
    entry.count += 1;
    byCurrency.set(cell.currency, entry);
  }
  return [...byCurrency].map(([currency, e]) => ({ currency, total: formatUnits(e.units, e.decimals), count: e.count }));
}

/** Fractional digits written in a decimal string. */
export function fractionDigits(amount: string): number {
  const dot = amount.indexOf('.');
  return dot === -1 ? 0 : Math.min(MAX_DECIMALS, amount.length - dot - 1);
}
