import { integer, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { accounts } from './accounts';
import { users } from './auth';

/**
 * An account's Pro period. No row, or a `current_period_end` in the past,
 * means the Free plan. Periods are prepaid: nothing renews by itself.
 */
export const accountBilling = pgTable('account_billing', {
  accountId: uuid('account_id')
    .primaryKey()
    .references(() => accounts.id, { onDelete: 'cascade' }),
  /** `trial` or `paid`: what the current (or last) period is. */
  kind: text('kind').notNull(),
  /** Paid seats; null = unlimited (trial). */
  seats: integer('seats'),
  /** `month` or `year`; null during a trial. */
  interval: text('interval'),
  currentPeriodEnd: timestamp('current_period_end', { withTimezone: true }).notNull(),
  /** A trial can be used once per account. */
  trialStartedAt: timestamp('trial_started_at', { withTimezone: true }),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

export const billingInvoices = pgTable(
  'billing_invoices',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    /** Counts up per account: shown as INV-0001. */
    number: integer('number').notNull(),
    /** `period` buys time; `seats` adds seats to the running period. */
    kind: text('kind').notNull(),
    /** `pending`, `paid` or `void`. */
    status: text('status').notNull().default('pending'),
    /** Seats the account has once this is paid. */
    seats: integer('seats').notNull(),
    interval: text('interval').notNull(),
    /** In the currency's minor unit (cents, santim). */
    amountMinor: integer('amount_minor').notNull(),
    currency: text('currency').notNull(),
    /** Payment provider that settled it (`demo` takes no money). */
    provider: text('provider').notNull(),
    periodStart: timestamp('period_start', { withTimezone: true }),
    periodEnd: timestamp('period_end', { withTimezone: true }),
    createdByUserId: uuid('created_by_user_id').references(() => users.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    paidAt: timestamp('paid_at', { withTimezone: true }),
  },
  (t) => [uniqueIndex('billing_invoices_number_uq').on(t.accountId, t.number)],
);
