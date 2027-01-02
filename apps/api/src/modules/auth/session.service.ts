import { ForbiddenException, Inject, Injectable, UnauthorizedException } from '@nestjs/common';
import { and, desc, eq } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { accountMembers, accounts, userProfiles, users } from '../../db/schema';
import { AuditService } from '../security/audit.service';
import { SecurityPolicyService } from '../security/security-policy.service';
import type { SessionMeta } from '../security/session-registry.service';
import { TokenService } from './token.service';

/** How a session came to be: the login method, whether 2FA was passed, and the client. */
export type CreateSessionOptions = Partial<SessionMeta> & {
  /** Recorded in the audit entry when the session came from somewhere other than a login (e.g. `switch`). */
  via?: string;
};

export interface AccountSummary {
  id: string;
  name: string;
  slug: string;
  logoUrl: string | null;
  role: string;
  lastUsedAt: string | null;
}

export interface MePayload {
  user: {
    id: string;
    email: string;
    fullName: string;
    avatarUrl: string | null;
    personalStatus: string | null;
    language: string;
    /** Per-user overrides of the organisation defaults (null = follow the organisation). */
    timezone: string | null;
    calendarDisplay: string | null;
    onboardingCompleted: boolean;
    setupChecklist: string[];
  };
  account: AccountSummary;
  accounts: AccountSummary[];
}

export interface AuthSession extends MePayload {
  accessToken: string;
  accessExpiresInSec: number;
  refreshToken: string;
  sessionId: string;
}

@Injectable()
export class SessionService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly tokens: TokenService,
    private readonly policy: SecurityPolicyService,
    private readonly audit: AuditService,
  ) {}

  /** Deactivated members keep their data but cannot open a session for the account. */
  async assertActiveMembership(userId: string, accountId: string): Promise<void> {
    const [membership] = await this.db
      .select({ status: accountMembers.status })
      .from(accountMembers)
      .where(and(eq(accountMembers.userId, userId), eq(accountMembers.accountId, accountId)))
      .limit(1);
    if (!membership) throw new UnauthorizedException('You are not a member of this account');
    if (membership.status === 'deactivated') {
      throw new ForbiddenException('This account has been deactivated for you');
    }
  }

  async accountsForUser(userId: string): Promise<AccountSummary[]> {
    const rows = await this.db
      .select({
        id: accounts.id,
        name: accounts.name,
        slug: accounts.slug,
        logoUrl: accounts.logoUrl,
        role: accountMembers.role,
        lastUsedAt: accountMembers.lastUsedAt,
      })
      .from(accountMembers)
      .innerJoin(accounts, eq(accountMembers.accountId, accounts.id))
      .where(and(eq(accountMembers.userId, userId), eq(accountMembers.status, 'active')))
      .orderBy(desc(accountMembers.lastUsedAt));
    return rows.map((r) => ({ ...r, lastUsedAt: r.lastUsedAt?.toISOString() ?? null }));
  }

  async buildMe(userId: string, accountId: string): Promise<MePayload> {
    const [row] = await this.db
      .select({
        id: users.id,
        email: users.email,
        fullName: userProfiles.fullName,
        avatarUrl: userProfiles.avatarUrl,
        personalStatus: userProfiles.personalStatus,
        language: userProfiles.language,
        timezone: userProfiles.timezone,
        calendarDisplay: userProfiles.calendarDisplay,
        onboardingCompletedAt: userProfiles.onboardingCompletedAt,
        setupChecklist: userProfiles.setupChecklist,
      })
      .from(users)
      .innerJoin(userProfiles, eq(userProfiles.userId, users.id))
      .where(eq(users.id, userId))
      .limit(1);
    if (!row) throw new UnauthorizedException('User not found');

    const allAccounts = await this.accountsForUser(userId);
    const account = allAccounts.find((a) => a.id === accountId);
    if (!account) throw new UnauthorizedException('Not a member of this account');

    return {
      user: {
        id: row.id,
        email: row.email,
        fullName: row.fullName,
        avatarUrl: row.avatarUrl,
        personalStatus: row.personalStatus,
        language: row.language,
        timezone: row.timezone,
        calendarDisplay: row.calendarDisplay,
        onboardingCompleted: row.onboardingCompletedAt != null,
        setupChecklist: row.setupChecklist,
      },
      account,
      accounts: allAccounts,
    };
  }

  /**
   * Opens a session for a member. Every login path ends here, so this is
   * where account policy applies: IP allowlist, SSO enforcement (with the
   * audited admin OTP break-glass) and require-2FA for password logins.
   */
  async createSession(
    userId: string,
    accountId: string,
    userAgent?: string,
    options: CreateSessionOptions = {},
  ): Promise<AuthSession> {
    await this.assertActiveMembership(userId, accountId);
    const me = await this.buildMe(userId, accountId);
    const method = options.method ?? 'legacy';
    const { breakGlass } = await this.policy.assertSessionAllowed({
      userId,
      accountId,
      role: me.account.role,
      method,
      mfa: !!options.mfa,
      ip: options.ip,
    });
    await this.db
      .update(accountMembers)
      .set({ lastUsedAt: new Date() })
      .where(and(eq(accountMembers.userId, userId), eq(accountMembers.accountId, accountId)));
    const pair = await this.tokens.issuePair(
      { userId, accountId, role: me.account.role as 'admin' | 'member' | 'viewer' | 'guest' },
      userAgent,
      { ...options, method },
    );
    await this.audit.record(
      { userId, accountId, ip: options.ip, userAgent },
      {
        action: breakGlass ? 'auth.login.break_glass' : 'auth.login.succeeded',
        targetType: 'session',
        targetId: pair.sessionId,
        metadata: { method, mfa: !!options.mfa, ...(options.via ? { via: options.via } : {}) },
      },
    );
    return { ...me, ...pair };
  }
}
