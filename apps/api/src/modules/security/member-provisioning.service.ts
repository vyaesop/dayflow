import { Inject, Injectable } from '@nestjs/common';
import { and, eq } from 'drizzle-orm';
import { Database, DRIZZLE, type Tx } from '../../db/db.module';
import { accountMembers, notificationPrefs, userProfiles, users } from '../../db/schema';
import { PlanLimitsService, usesSeat } from '../billing/plan-limits.service';
import type { EventActor } from '../events/event-types';
import { EventsService } from '../events/events.service';
import { SessionRegistry } from './session-registry.service';

export type AccountRole = 'admin' | 'member' | 'viewer' | 'guest';

/**
 * Creating users and memberships on behalf of an identity provider — SSO
 * just-in-time provisioning and SCIM. Users created this way have no
 * password (they sign in through SSO or email OTP) and a verified email,
 * since the IdP vouches for it on a domain the account has proven it owns.
 */
@Injectable()
export class MemberProvisioningService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly sessions: SessionRegistry,
    private readonly limits: PlanLimitsService,
  ) {}

  /** Finds the user for `email`, creating user + profile + notification prefs when absent. */
  async ensureUser(tx: Tx, email: string, fullName?: string): Promise<{ userId: string; created: boolean }> {
    const normalized = email.trim().toLowerCase();
    const [existing] = await tx.select({ id: users.id }).from(users).where(eq(users.email, normalized)).limit(1);
    if (existing) return { userId: existing.id, created: false };
    const [user] = await tx
      .insert(users)
      .values({ email: normalized, emailVerifiedAt: new Date() })
      .onConflictDoNothing()
      .returning({ id: users.id });
    if (!user) {
      // Lost a race with a concurrent provisioning of the same email.
      const [again] = await tx.select({ id: users.id }).from(users).where(eq(users.email, normalized)).limit(1);
      return { userId: again.id, created: false };
    }
    await tx.insert(userProfiles).values({
      userId: user.id,
      fullName: (fullName?.trim() || normalized.split('@')[0]).slice(0, 120),
      setupChecklist: ['create_first_board'],
      // The IdP-provisioned member joins an existing account; no onboarding wizard.
      onboardingCompletedAt: new Date(),
    });
    await tx.insert(notificationPrefs).values({ userId: user.id }).onConflictDoNothing();
    return { userId: user.id, created: true };
  }

  async membership(accountId: string, userId: string, exec: Database | Tx = this.db) {
    const [row] = await exec
      .select()
      .from(accountMembers)
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.userId, userId)))
      .limit(1);
    return row ?? null;
  }

  /** Adds an active membership (idempotent) and records `account.member_joined`. */
  async addMember(tx: Tx, actor: EventActor, accountId: string, userId: string, role: AccountRole, active = true): Promise<boolean> {
    if (active && usesSeat(role) && !(await this.membership(accountId, userId, tx))) await this.limits.assertSeat(tx, accountId);
    const inserted = await tx
      .insert(accountMembers)
      .values({ accountId, userId, role, status: active ? 'active' : 'deactivated' })
      .onConflictDoNothing()
      .returning({ id: accountMembers.id });
    if (inserted.length) {
      await this.events.record(tx, { ...actor, accountId }, { type: 'account.member_joined', payload: { userId, role } });
    }
    return inserted.length > 0;
  }

  /**
   * Activates or deactivates a membership. Deactivation also signs the
   * member out of the account everywhere (sessions + refresh tokens); the
   * guard refuses their access tokens and API tokens from the next request.
   */
  async setActive(actor: EventActor, accountId: string, userId: string, active: boolean): Promise<boolean> {
    const status = active ? 'active' : 'deactivated';
    const changed = await this.events.transaction(async (tx) => {
      if (active) {
        const current = await this.membership(accountId, userId, tx);
        if (current && current.status !== 'active' && usesSeat(current.role)) await this.limits.assertSeat(tx, accountId);
      }
      const rows = await tx
        .update(accountMembers)
        .set({ status })
        .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.userId, userId)))
        .returning({ id: accountMembers.id });
      if (rows.length) {
        await this.events.record(tx, { ...actor, accountId }, { type: 'account.member_status_changed', payload: { userId, status } });
      }
      return rows.length > 0;
    });
    if (changed && !active) await this.sessions.revokeForUser(userId, { accountId, reason: 'deactivated' });
    return changed;
  }

  /** Removes the membership and signs the user out of the account. */
  async remove(actor: EventActor, accountId: string, userId: string): Promise<boolean> {
    const removed = await this.events.transaction(async (tx) => {
      const rows = await tx
        .delete(accountMembers)
        .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.userId, userId)))
        .returning({ id: accountMembers.id });
      if (rows.length) await this.events.record(tx, { ...actor, accountId }, { type: 'account.member_removed', payload: { userId } });
      return rows.length > 0;
    });
    if (removed) await this.sessions.revokeForUser(userId, { accountId, reason: 'removed' });
    return removed;
  }
}
