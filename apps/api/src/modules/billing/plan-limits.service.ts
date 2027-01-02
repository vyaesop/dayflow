import { HttpException, HttpStatus, Inject, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, count, eq, inArray, sql } from 'drizzle-orm';
import type { Env } from '../../config/env';
import { Database, DRIZZLE, type Executor, type Tx } from '../../db/db.module';
import { boardIsLive } from '../../db/live';
import { accountBilling, accountMembers, boards } from '../../db/schema';
import { entitlements, type Entitlements } from './plans';

/** Viewers and guests are free. */
export const SEAT_ROLES = ['admin', 'member'] as const;

export const usesSeat = (role: string): boolean => (SEAT_ROLES as readonly string[]).includes(role);

/**
 * What an account's plan lets it add. Limits only ever refuse *adding*:
 * nobody is removed and nothing is hidden when a plan runs out.
 * With BILLING_MODE=off every check passes.
 */
@Injectable()
export class PlanLimitsService {
  readonly enabled: boolean;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    config: ConfigService<Env, true>,
  ) {
    this.enabled = config.get('BILLING_MODE', { infer: true }) !== 'off';
  }

  /** Call inside the transaction that adds the member, before the write. */
  async assertSeat(tx: Tx, accountId: string): Promise<void> {
    if (!this.enabled) return;
    await lockBilling(tx, accountId);
    const { seats } = await this.of(accountId, tx);
    if (seats !== null && (await this.seatsUsed(accountId, tx)) >= seats) {
      throw limitReached('plan_limit_seats', seats, `Your plan includes ${seats} seats. Add seats or upgrade to add more people.`);
    }
  }

  /** Call inside the transaction that creates or restores boards, before the write. */
  async assertBoards(tx: Tx, accountId: string, adding = 1): Promise<void> {
    if (!this.enabled || adding === 0) return;
    await lockBilling(tx, accountId);
    const limit = (await this.of(accountId, tx)).boards;
    if (limit !== null && (await this.boardsUsed(accountId, tx)) + adding > limit) {
      throw limitReached('plan_limit_boards', limit, `The Free plan includes ${limit} boards. Upgrade to create more.`);
    }
  }

  async of(accountId: string, exec: Executor = this.db): Promise<Entitlements> {
    const [row] = await exec.select().from(accountBilling).where(eq(accountBilling.accountId, accountId)).limit(1);
    return entitlements(row ?? null);
  }

  async seatsUsed(accountId: string, exec: Executor = this.db): Promise<number> {
    const [row] = await exec
      .select({ n: count() })
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.status, 'active'), inArray(accountMembers.role, [...SEAT_ROLES])));
    return Number(row.n);
  }

  async boardsUsed(accountId: string, exec: Executor = this.db): Promise<number> {
    const [row] = await exec.select({ n: count() }).from(boards).where(and(eq(boards.accountId, accountId), boardIsLive()));
    return Number(row.n);
  }
}

/** Serialises everything that reads or changes an account's plan, so two requests cannot share the last seat. */
export async function lockBilling(tx: Tx, accountId: string): Promise<void> {
  await tx.execute(sql`select pg_advisory_xact_lock(hashtext(${`billing:${accountId}`}))`);
}

function limitReached(code: string, limit: number, message: string): HttpException {
  return new HttpException({ statusCode: HttpStatus.PAYMENT_REQUIRED, code, limit, message }, HttpStatus.PAYMENT_REQUIRED);
}
