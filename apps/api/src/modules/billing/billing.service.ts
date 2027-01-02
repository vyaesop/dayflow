import { BadRequestException, ConflictException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, desc, eq, max } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { Database, DRIZZLE, type Tx } from '../../db/db.module';
import { accountBilling, billingInvoices } from '../../db/schema';
import { AuditService } from '../security/audit.service';
import { lockBilling, PlanLimitsService } from './plan-limits.service';
import { addInterval, entitlements, FREE_LIMITS, proratedSeats, TRIAL_DAYS, type Interval } from './plans';

type Invoice = typeof billingInvoices.$inferSelect;

/**
 * Plans, the trial and invoices (docs/api/billing.md).
 *
 * Buying is two steps: an invoice is created `pending`, then {@link settle}
 * marks it paid and applies it. Today only the demo checkout settles; a real
 * payment provider plugs in by taking the payment for the pending invoice and
 * calling `settle` from its verified webhook.
 */
@Injectable()
export class BillingService {
  private readonly mode: Env['BILLING_MODE'];
  private readonly currency: string;
  private readonly prices: Record<Interval, number>;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly limits: PlanLimitsService,
    private readonly audit: AuditService,
    config: ConfigService<Env, true>,
  ) {
    this.mode = config.get('BILLING_MODE', { infer: true });
    this.currency = config.get('BILLING_CURRENCY', { infer: true });
    this.prices = {
      month: config.get('BILLING_PRICE_MONTH', { infer: true }),
      year: config.get('BILLING_PRICE_YEAR', { infer: true }),
    };
  }

  async overview(auth: AuthContext) {
    if (this.mode === 'off') return { mode: 'off' as const };
    assertAdmin(auth);
    const [[row], seatsUsed, boardsUsed, invoices] = await Promise.all([
      this.db.select().from(accountBilling).where(eq(accountBilling.accountId, auth.accountId)).limit(1),
      this.limits.seatsUsed(auth.accountId),
      this.limits.boardsUsed(auth.accountId),
      this.db.select().from(billingInvoices).where(eq(billingInvoices.accountId, auth.accountId)).orderBy(desc(billingInvoices.number)).limit(100),
    ]);
    const now = entitlements(row ?? null);
    return {
      mode: this.mode,
      plan: now.plan,
      trial: now.trial,
      interval: now.plan === 'pro' ? row.interval : null,
      /** When the running period ends, or when the last one did. */
      periodEnd: row?.currentPeriodEnd.toISOString() ?? null,
      seats: { used: seatsUsed, limit: now.seats },
      boards: { used: boardsUsed, limit: now.boards },
      free: FREE_LIMITS,
      trialDays: TRIAL_DAYS,
      trialAvailable: !row,
      currency: this.currency,
      prices: this.prices,
      invoices: invoices.filter((i) => i.status !== 'void').map(present),
    };
  }

  async startTrial(auth: AuthContext) {
    this.assertOn(auth);
    await this.db.transaction(async (tx) => {
      await lockBilling(tx, auth.accountId);
      if (await this.period(tx, auth.accountId)) throw new ConflictException({ statusCode: 409, code: 'trial_used', message: 'This account has already used its trial' });
      const now = new Date();
      await tx.insert(accountBilling).values({
        accountId: auth.accountId,
        kind: 'trial',
        currentPeriodEnd: new Date(now.getTime() + TRIAL_DAYS * 86_400_000),
        trialStartedAt: now,
      });
      await this.audit.record(auth, { action: 'billing.trial_started' }, tx);
    });
    return this.overview(auth);
  }

  /** An invoice for the next month or year. A running paid period keeps its seats and is extended. */
  async checkout(auth: AuthContext, dto: { seats: number; interval: Interval }) {
    this.assertOn(auth);
    return this.db.transaction(async (tx) => {
      await lockBilling(tx, auth.accountId);
      const row = await this.period(tx, auth.accountId);
      const paid = row?.kind === 'paid' && row.currentPeriodEnd > new Date();
      if (paid && row.seats !== dto.seats) {
        throw new BadRequestException({ statusCode: 400, code: 'seats_fixed', message: `Renewing keeps your ${row.seats} seats. Add seats separately; to have fewer, renew after this period ends.` });
      }
      const used = await this.limits.seatsUsed(auth.accountId, tx);
      if (dto.seats < used) {
        throw new BadRequestException({ statusCode: 400, code: 'seats_too_few', message: `${used} people use a seat, so you need at least ${used}` });
      }
      return this.invoice(tx, auth, { kind: 'period', seats: dto.seats, interval: dto.interval, amountMinor: dto.seats * this.prices[dto.interval] });
    });
  }

  /** An invoice for more seats until the end of the running paid period. */
  async addSeats(auth: AuthContext, seats: number) {
    this.assertOn(auth);
    return this.db.transaction(async (tx) => {
      await lockBilling(tx, auth.accountId);
      const row = await this.period(tx, auth.accountId);
      if (!row || row.kind !== 'paid' || row.currentPeriodEnd <= new Date()) throw new BadRequestException('Seats can be added to a paid plan only');
      if (seats <= row.seats!) throw new BadRequestException(`You already have ${row.seats} seats`);
      const interval = row.interval as Interval;
      const amountMinor = proratedSeats(seats - row.seats!, this.prices[interval], interval, row.currentPeriodEnd);
      return this.invoice(tx, auth, { kind: 'seats', seats, interval, amountMinor });
    });
  }

  /** The demo checkout's "pay" button: settles without taking money. */
  async payDemo(auth: AuthContext, invoiceId: string) {
    this.assertOn(auth);
    if (this.mode !== 'demo') throw new NotFoundException();
    await this.settle(auth.accountId, invoiceId, auth);
    return this.overview(auth);
  }

  /** Marks a pending invoice paid and applies it. Repeating it changes nothing, so webhooks may retry. */
  async settle(accountId: string, invoiceId: string, actor: AuthContext): Promise<void> {
    await this.db.transaction(async (tx) => {
      await lockBilling(tx, accountId);
      const [invoice] = await tx
        .select()
        .from(billingInvoices)
        .where(and(eq(billingInvoices.id, invoiceId), eq(billingInvoices.accountId, accountId)))
        .limit(1);
      if (!invoice) throw new NotFoundException('Invoice not found');
      if (invoice.status === 'paid') return;
      const now = new Date();
      const row = await this.period(tx, accountId);
      const runningPaid = row?.kind === 'paid' && row.currentPeriodEnd > now;
      if (invoice.status === 'void' || (invoice.kind === 'seats' && !runningPaid)) {
        throw new ConflictException({ statusCode: 409, code: 'invoice_expired', message: 'This invoice is no longer valid. Start the checkout again.' });
      }

      const start = invoice.kind === 'seats' || !runningPaid ? now : row.currentPeriodEnd;
      const end = invoice.kind === 'seats' ? row!.currentPeriodEnd : addInterval(start, invoice.interval as Interval);
      const values = { kind: 'paid', seats: invoice.seats, interval: invoice.interval, currentPeriodEnd: end, updatedAt: now };
      await tx.insert(accountBilling).values({ accountId, ...values }).onConflictDoUpdate({ target: accountBilling.accountId, set: values });
      await tx.update(billingInvoices).set({ status: 'paid', paidAt: now, periodStart: start, periodEnd: end }).where(eq(billingInvoices.id, invoice.id));
      await this.audit.record(
        actor,
        { action: 'billing.invoice_paid', targetType: 'invoice', targetId: invoice.id, metadata: { number: invoice.number, kind: invoice.kind, seats: invoice.seats, interval: invoice.interval, provider: invoice.provider } },
        tx,
      );
    });
  }

  private async period(tx: Tx, accountId: string) {
    const [row] = await tx.select().from(accountBilling).where(eq(accountBilling.accountId, accountId)).limit(1);
    return row ?? null;
  }

  /** Only the newest checkout can be paid: older pending ones are voided. */
  private async invoice(tx: Tx, auth: AuthContext, values: Pick<Invoice, 'kind' | 'seats' | 'interval' | 'amountMinor'>) {
    await tx
      .update(billingInvoices)
      .set({ status: 'void' })
      .where(and(eq(billingInvoices.accountId, auth.accountId), eq(billingInvoices.status, 'pending')));
    const [last] = await tx.select({ n: max(billingInvoices.number) }).from(billingInvoices).where(eq(billingInvoices.accountId, auth.accountId));
    const [row] = await tx
      .insert(billingInvoices)
      .values({ ...values, accountId: auth.accountId, number: (last.n ?? 0) + 1, currency: this.currency, provider: this.mode, createdByUserId: auth.userId })
      .returning();
    return present(row);
  }

  private assertOn(auth: AuthContext): void {
    if (this.mode === 'off') throw new NotFoundException('Billing is not enabled');
    assertAdmin(auth);
  }
}

function assertAdmin(auth: AuthContext): void {
  if (auth.role !== 'admin') throw new ForbiddenException({ statusCode: 403, code: 'admin_required', message: 'Only account admins can manage billing' });
}

function present(i: Invoice) {
  return {
    id: i.id,
    number: `INV-${String(i.number).padStart(4, '0')}`,
    kind: i.kind,
    status: i.status,
    seats: i.seats,
    interval: i.interval,
    amountMinor: i.amountMinor,
    currency: i.currency,
    provider: i.provider,
    periodStart: i.periodStart?.toISOString() ?? null,
    periodEnd: i.periodEnd?.toISOString() ?? null,
    createdAt: i.createdAt.toISOString(),
    paidAt: i.paidAt?.toISOString() ?? null,
  };
}
