/** Plan rules and price arithmetic, free of the database. */
export const FREE_LIMITS = { seats: 3, boards: 5 } as const;
export const TRIAL_DAYS = 14;
export const MAX_SEATS = 1000;

export type Interval = 'month' | 'year';

export interface Period {
  kind: string;
  seats: number | null;
  currentPeriodEnd: Date;
}

export interface Entitlements {
  plan: 'free' | 'pro';
  trial: boolean;
  /** Null = unlimited. */
  seats: number | null;
  boards: number | null;
}

export function entitlements(period: Period | null, now = new Date()): Entitlements {
  if (!period || period.currentPeriodEnd <= now) return { plan: 'free', trial: false, ...FREE_LIMITS };
  return { plan: 'pro', trial: period.kind === 'trial', seats: period.seats, boards: null };
}

/** A calendar month or year later, on the month's last day when the day does not exist. */
export function addInterval(from: Date, interval: Interval): Date {
  const to = new Date(from);
  const day = from.getUTCDate();
  to.setUTCDate(1);
  to.setUTCMonth(to.getUTCMonth() + (interval === 'year' ? 12 : 1));
  const last = new Date(Date.UTC(to.getUTCFullYear(), to.getUTCMonth() + 1, 0)).getUTCDate();
  to.setUTCDate(Math.min(day, last));
  return to;
}

/** Price of extra seats for what is left of the paid time, rounded up. */
export function proratedSeats(added: number, seatPrice: number, interval: Interval, periodEnd: Date, now = new Date()): number {
  const full = addInterval(now, interval).getTime() - now.getTime();
  const left = Math.max(0, periodEnd.getTime() - now.getTime());
  // After an early renewal more than one interval can be left, and is charged.
  return Math.ceil((added * seatPrice * left) / full);
}
