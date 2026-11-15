import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { CellValue, ColumnSettings, ColumnTypeDefinition } from '../column-type';
import { asRecord, isEmpty, rec, str } from '../helpers';
import { amountNumber, canonicalAmount, integerDigits, MAX_DECIMALS, MAX_INTEGER_DIGITS } from '../money';
import { isValidCurrency } from '../../settings/settings.schema';

/** What a currency column means for budget reporting (`GET /boards/:id/budget-summary`). */
export const BUDGET_ROLES = ['budget', 'committed', 'actual'] as const;
export type BudgetRole = (typeof BUDGET_ROLES)[number];

export interface CurrencySettings extends ColumnSettings {
  /** ISO 4217 code; defaults to the organisation's currency when the column is created. */
  currency?: string;
  /** Fractional digits amounts are rounded to (0..6, default 2). */
  decimals?: number;
  /** Show the currency symbol (`Br 1,250.00`) or the code (`ETB 1,250.00`). */
  display?: 'symbol' | 'code';
  budgetRole?: BudgetRole;
}

export const DEFAULT_CURRENCY_DECIMALS = 2;

export function currencyDecimals(settings: unknown): number {
  const d = rec(settings)?.decimals;
  return typeof d === 'number' && Number.isInteger(d) && d >= 0 && d <= MAX_DECIMALS ? d : DEFAULT_CURRENCY_DECIMALS;
}

export function budgetRoleOf(settings: unknown): BudgetRole | null {
  const role = rec(settings)?.budgetRole;
  return BUDGET_ROLES.includes(role as BudgetRole) ? (role as BudgetRole) : null;
}

/** A stored cell's amount + currency, or null when malformed/empty. */
export function moneyOf(cell: CellValue | null, settings: unknown): { amount: string; currency: string } | null {
  const amount = str(cell?.amount);
  if (amount === null || amountNumber(amount) === null) return null;
  const currency = str(cell?.currency) ?? str(rec(settings)?.currency);
  return currency ? { amount, currency } : null;
}

function excelFormat(decimals: number, code: string): string {
  const digits = decimals > 0 ? `.${'0'.repeat(decimals)}` : '';
  return `#,##0${digits} "${code}"`;
}

/**
 * `{amount: "1250.00", currency: "ETB"}` — an exact decimal string (never a
 * float) rounded half away from zero to the column's decimals, plus its ISO
 * 4217 currency (the column's unless the cell names another). Filters and
 * sorts as a number; summaries never add different currencies.
 */
export const currencyType: ColumnTypeDefinition = {
  id: 'currency',
  storage: 'cell',
  capabilities: { editable: true, filterable: true, sortable: true, groupable: false, schedulable: false },

  defaultSettings: () => ({ decimals: DEFAULT_CURRENCY_DECIMALS, display: 'symbol' }),
  normalizeSettings(input) {
    const out: CurrencySettings = {};
    if (!isEmpty(input.currency)) {
      const code = typeof input.currency === 'string' ? input.currency.trim().toUpperCase() : input.currency;
      if (!isValidCurrency(code)) throw new BadRequestException('currency must be an ISO 4217 code such as ETB');
      out.currency = code;
    }
    if (isEmpty(input.decimals)) out.decimals = DEFAULT_CURRENCY_DECIMALS;
    else {
      const d = input.decimals;
      if (typeof d !== 'number' || !Number.isInteger(d) || d < 0 || d > MAX_DECIMALS) {
        throw new BadRequestException(`decimals must be a whole number between 0 and ${MAX_DECIMALS}`);
      }
      out.decimals = d;
    }
    if (isEmpty(input.display)) out.display = 'symbol';
    else if (input.display === 'symbol' || input.display === 'code') out.display = input.display;
    else throw new BadRequestException('display must be symbol or code');
    if (!isEmpty(input.budgetRole)) {
      if (!BUDGET_ROLES.includes(input.budgetRole as BudgetRole)) {
        throw new BadRequestException(`budgetRole must be one of ${BUDGET_ROLES.join(', ')}`);
      }
      out.budgetRole = input.budgetRole as BudgetRole;
    }
    return out;
  },
  async prepareSettings(settings, env) {
    return settings.currency ? settings : { ...settings, currency: await env.defaultCurrency() };
  },

  normalizeValue(raw, settings) {
    const value = asRecord(raw, 'currency');
    for (const key of Object.keys(value)) {
      if (key !== 'amount' && key !== 'currency') throw new BadRequestException(`Unknown currency field "${key}"`);
    }
    if (isEmpty(value.amount)) return null;
    let input: string;
    if (typeof value.amount === 'string') input = value.amount;
    else if (typeof value.amount === 'number' && Number.isFinite(value.amount) && !/e/i.test(String(value.amount))) {
      // Accepted for convenience; the shortest round-trip text of the number is what is parsed.
      input = String(value.amount);
    } else throw new BadRequestException('amount must be a decimal string such as "1250.50"');
    const decimals = currencyDecimals(settings);
    const amount = canonicalAmount(input, decimals);
    if (amount === null) throw new BadRequestException('amount must be a decimal number such as "1250.50"');
    if (integerDigits(amount) > MAX_INTEGER_DIGITS) {
      throw new BadRequestException(`amount may have at most ${MAX_INTEGER_DIGITS} digits before the decimal point`);
    }
    let currency = (settings as CurrencySettings).currency;
    if (!isEmpty(value.currency)) {
      const code = typeof value.currency === 'string' ? value.currency.trim().toUpperCase() : value.currency;
      if (!isValidCurrency(code)) throw new BadRequestException('currency must be an ISO 4217 code such as ETB');
      currency = code;
    }
    if (!currency) throw new BadRequestException('currency is required (the column has no default currency)');
    return { amount, currency };
  },

  filter: { kind: () => 'number', value: (cell) => amountNumber(cell?.amount) },
  sql: {
    // The same shape check as `amountNumber`, so SQL and memory agree on every cell.
    number: (r) =>
      sql`(case when jsonb_typeof(${r.cell()} -> 'amount') = 'string' and (${r.cell()} ->> 'amount') ~ '^-?[0-9]{1,15}([.][0-9]{1,6})?$' then (${r.cell()} ->> 'amount')::float8 end)`,
  },

  // CSV: the plain decimal amount (a native number in spreadsheets); the code is in the column settings.
  display: (cell) => (typeof cell?.amount === 'string' && amountNumber(cell.amount) !== null ? cell.amount : ''),
  exportNumber: (cell) => amountNumber(cell?.amount),
  exportFormat: (cell, column) => {
    const money = moneyOf(cell, column.settings);
    return money ? excelFormat(currencyDecimals(column.settings), money.currency) : null;
  },
  formula: { type: () => 'number', value: ({ cell }) => amountNumber(cell?.amount) },
  mirror: { kind: 'number', number: (cell) => amountNumber(cell?.amount) },
  transfer: {
    mapped: true,
    /** Amounts keep their currency; they are re-rounded to the target's decimals. */
    remapValue(value, _source, target) {
      const amount = typeof value.amount === 'string' ? canonicalAmount(value.amount, currencyDecimals(target)) : null;
      const currency = str(value.currency) ?? str(rec(target)?.currency);
      return amount && currency ? { amount, currency } : null;
    },
  },
};
