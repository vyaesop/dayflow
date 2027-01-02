import { budgetRoleOf, currencyDecimals, moneyOf, type BudgetRole } from '../columns/types/currency';
import { formatUnits, parseUnits, type Units } from '../columns/money';

/** Totals of one currency: budget vs committed vs actual, and what is still available. */
export interface BudgetTotals {
  currency: string;
  budget: string;
  committed: string;
  actual: string;
  /** budget − committed − actual (negative = over budget). */
  available: string;
  /** Items with at least one amount in this currency. */
  itemCount: number;
}

export interface RollupColumn {
  id: string;
  title: string;
  type: string;
  settings: unknown;
}

export interface RollupItem {
  id: string;
  groupId: string;
  values: Record<string, unknown>;
}

interface Acc {
  budget: Units;
  committed: Units;
  actual: Units;
  decimals: number;
  items: Set<string>;
}

function finish(map: Map<string, Acc>): BudgetTotals[] {
  return [...map]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([currency, acc]) => ({
      currency,
      budget: formatUnits(acc.budget, acc.decimals),
      committed: formatUnits(acc.committed, acc.decimals),
      actual: formatUnits(acc.actual, acc.decimals),
      available: formatUnits(acc.budget - acc.committed - acc.actual, acc.decimals),
      itemCount: acc.items.size,
    }));
}

/**
 * Budget roll-up over the currency columns marked `budgetRole` — exact
 * decimal sums per currency (different currencies are never added), for the
 * board and per group. Pure; `BudgetService` loads the rows.
 */
export function budgetRollup(columns: RollupColumn[], items: RollupItem[], groups: Array<{ id: string; title: string; color?: string }>) {
  const roleColumns: Array<{ column: RollupColumn; role: BudgetRole; decimals: number }> = [];
  for (const column of columns) {
    const role = column.type === 'currency' ? budgetRoleOf(column.settings) : null;
    if (role) roleColumns.push({ column, role, decimals: currencyDecimals(column.settings) });
  }

  const board = new Map<string, Acc>();
  const byGroup = new Map<string, Map<string, Acc>>();
  const add = (map: Map<string, Acc>, currency: string, role: BudgetRole, units: Units, decimals: number, itemId: string) => {
    const acc = map.get(currency) ?? { budget: 0n, committed: 0n, actual: 0n, decimals: 0, items: new Set<string>() };
    acc[role] += units;
    acc.decimals = Math.max(acc.decimals, decimals);
    acc.items.add(itemId);
    map.set(currency, acc);
  };
  for (const item of items) {
    for (const { column, role, decimals } of roleColumns) {
      const money = moneyOf((item.values[column.id] ?? null) as Record<string, unknown> | null, column.settings);
      const units = money ? parseUnits(money.amount) : null;
      if (!money || units === null) continue;
      add(board, money.currency, role, units, decimals, item.id);
      const group = byGroup.get(item.groupId) ?? new Map<string, Acc>();
      add(group, money.currency, role, units, decimals, item.id);
      byGroup.set(item.groupId, group);
    }
  }
  return {
    columns: roleColumns.map(({ column, role }) => ({
      id: column.id,
      title: column.title,
      role,
      currency: ((column.settings ?? {}) as { currency?: string }).currency ?? null,
    })),
    totals: finish(board),
    groups: groups.map((g) => ({
      groupId: g.id,
      title: g.title,
      ...(g.color ? { color: g.color } : {}),
      totals: finish(byGroup.get(g.id) ?? new Map<string, Acc>()),
    })),
  };
}
