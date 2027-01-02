import { describe, expect, it } from 'vitest';
import { normalizeColumnSettings, normalizeColumnValue } from '../boards/column-values';
import { budgetRollup } from '../budget/budget-rollup';
import { columnTypes } from './registry';
import { canonicalAmount, formatUnits, parseUnits, sumAmounts, totalsByCurrency } from './money';

describe('decimal money arithmetic', () => {
  it('parses and rounds half away from zero', () => {
    expect(canonicalAmount('1250.5', 2)).toBe('1250.50');
    expect(canonicalAmount('0.005', 2)).toBe('0.01');
    expect(canonicalAmount('-0.005', 2)).toBe('-0.01');
    expect(canonicalAmount('2.675', 2)).toBe('2.68'); // a float would give 2.67
    expect(canonicalAmount('-0.004', 2)).toBe('0.00');
    expect(canonicalAmount('007.10', 0)).toBe('7');
    expect(canonicalAmount('+3', 3)).toBe('3.000');
    expect(canonicalAmount('1.0000005', 6)).toBe('1.000001');
    expect(canonicalAmount('1e3', 2)).toBeNull();
    expect(canonicalAmount('12,5', 2)).toBeNull();
    expect(canonicalAmount('', 2)).toBeNull();
  });

  it('sums exactly where floats drift', () => {
    const tenths = Array.from({ length: 10 }, () => '0.10');
    expect(formatUnits(sumAmounts(tenths), 2)).toBe('1.00');
    expect(0.1 * 3).not.toBe(0.3);
    expect(formatUnits(sumAmounts(['0.10', '0.20']), 2)).toBe('0.30');
    expect(formatUnits(sumAmounts(['500000000.00', '0.01', '-0.01', 'junk']), 2)).toBe('500000000.00');
    expect(formatUnits(sumAmounts(['999999999999999.99', '0.01']), 2)).toBe('1000000000000000.00');
    expect(parseUnits('1.5')).toBe(1_500_000n);
  });

  it('totals per currency, never mixing currencies', () => {
    expect(
      totalsByCurrency([
        { amount: '100.00', currency: 'ETB' },
        { amount: '5.5', currency: 'USD' },
        { amount: '0.25', currency: 'ETB' },
      ]),
    ).toEqual([
      { currency: 'ETB', total: '100.25', count: 2 },
      { currency: 'USD', total: '5.5', count: 1 },
    ]);
  });
});

describe('currency column type', () => {
  const settings = normalizeColumnSettings('currency', { currency: 'etb', decimals: 2, budgetRole: 'budget' });

  it('validates settings', () => {
    expect(settings).toMatchObject({ currency: 'ETB', decimals: 2, display: 'symbol', budgetRole: 'budget' });
    expect(() => normalizeColumnSettings('currency', { currency: 'XYZ1' })).toThrow(/ISO 4217/);
    expect(() => normalizeColumnSettings('currency', { decimals: 7 })).toThrow(/decimals/);
    expect(() => normalizeColumnSettings('currency', { budgetRole: 'forecast' })).toThrow(/budgetRole/);
  });

  it('stores an exact decimal string and its currency', () => {
    expect(normalizeColumnValue('currency', settings, { amount: '1250.5' })).toEqual({ amount: '1250.50', currency: 'ETB' });
    expect(normalizeColumnValue('currency', settings, { amount: 12.345, currency: 'usd' })).toEqual({ amount: '12.35', currency: 'USD' });
    expect(normalizeColumnValue('currency', settings, { amount: null })).toBeNull();
    expect(() => normalizeColumnValue('currency', settings, { amount: '1,250' })).toThrow(/decimal/);
    expect(() => normalizeColumnValue('currency', settings, { amount: 1e21 })).toThrow();
    expect(() => normalizeColumnValue('currency', settings, { amount: '1234567890123456' })).toThrow(/digits/);
    expect(() => normalizeColumnValue('currency', settings, { amount: '1', currency: 'ABC' })).toThrow(/ISO/);
    expect(() => normalizeColumnValue('currency', {}, { amount: '1' })).toThrow(/currency is required/);
    expect(() => normalizeColumnValue('currency', settings, { amount: '1', extra: 1 })).toThrow(/Unknown/);
  });

  it('filters, exports and feeds formulas as a number', () => {
    const def = columnTypes.get('currency');
    const cell = { amount: '1250.50', currency: 'ETB' };
    const column = { id: 'c', type: 'currency', title: 'Budget', settings, position: 0 };
    expect(def.filter!.kind(column)).toBe('number');
    expect(def.filter!.value(cell, { id: 'i', name: '', position: 0, values: {} }, column, 'number')).toBe(1250.5);
    expect(def.exportNumber!(cell)).toBe(1250.5);
    expect(def.exportFormat!(cell, column)).toBe('#,##0.00 "ETB"');
    expect(def.display(cell, column, { id: 'i', name: '', position: 0, values: {} }, { userId: null, now: new Date() })).toBe('1250.50');
    expect(def.formula!.type({})).toBe('number');
    expect(def.mirror!.number!(cell)).toBe(1250.5);
  });
});

describe('budget roll-up', () => {
  const col = (id: string, budgetRole: string | undefined, currency = 'ETB') => ({ id, title: id, type: 'currency', settings: { currency, decimals: 2, ...(budgetRole ? { budgetRole } : {}) } });

  it('sums budget, committed and actual per currency, per board and group', () => {
    const columns = [col('b', 'budget'), col('c', 'committed'), col('a', 'actual'), col('x', undefined)];
    const items = [
      { id: '1', groupId: 'g1', values: { b: { amount: '1000.00', currency: 'ETB' }, c: { amount: '250.10', currency: 'ETB' }, a: { amount: '100.05', currency: 'ETB' }, x: { amount: '9.00', currency: 'ETB' } } },
      { id: '2', groupId: 'g2', values: { b: { amount: '500.00', currency: 'USD' }, a: { amount: '600.00', currency: 'USD' } } },
      { id: '3', groupId: 'g1', values: { b: { amount: '0.10', currency: 'ETB' } } },
    ];
    const r = budgetRollup(columns, items, [
      { id: 'g1', title: 'Phase 1' },
      { id: 'g2', title: 'Phase 2' },
    ]);
    expect(r.columns.map((c) => c.role)).toEqual(['budget', 'committed', 'actual']);
    expect(r.totals).toEqual([
      { currency: 'ETB', budget: '1000.10', committed: '250.10', actual: '100.05', available: '649.95', itemCount: 2 },
      { currency: 'USD', budget: '500.00', committed: '0.00', actual: '600.00', available: '-100.00', itemCount: 1 },
    ]);
    expect(r.groups[1].totals).toEqual([{ currency: 'USD', budget: '500.00', committed: '0.00', actual: '600.00', available: '-100.00', itemCount: 1 }]);
  });
});
