import { Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, desc, eq, gt, isNull, lt, ne, or, sql } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { refreshTokens, userProfiles, userSessions, users } from '../../db/schema';
import { EventStream } from '../events/event-stream.service';

export type AuthMethod = 'password' | 'otp' | 'telegram' | 'google' | 'sso_oidc' | 'sso_saml' | 'signup' | 'legacy';

export interface SessionMeta {
  method: AuthMethod;
  mfa?: boolean;
  ip?: string | null;
  userAgent?: string | null;
}

export interface SessionPayload {
  id: string;
  current: boolean;
  accountId: string | null;
  authMethod: string;
  mfa: boolean;
  userAgent: string | null;
  ip: string | null;
  createdAt: string;
  lastUsedAt: string;
}

export interface AccountSessionPayload extends SessionPayload {
  userId: string;
  email: string;
  fullName: string;
}

/** How often (at most) a request bumps `last_used_at` — keeps the guard from writing on every call. */
const TOUCH_INTERVAL_MS = 60_000;

/**
 * Login sessions (`user_sessions`): one per login, keyed by the refresh-token
 * family id. Revocation is the single kill switch: it revokes the family's
 * refresh tokens and the guard refuses access tokens whose `sid` names a
 * revoked session, so a revoked device is out on its very next request.
 */
@Injectable()
export class SessionRegistry {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly stream: EventStream,
  ) {}

  async create(
    exec: Executor,
    input: { id: string; userId: string; accountId: string | null; meta: SessionMeta; expiresAt: Date },
  ): Promise<void> {
    await exec
      .insert(userSessions)
      .values({
        id: input.id,
        userId: input.userId,
        accountId: input.accountId,
        authMethod: input.meta.method,
        mfa: input.meta.mfa ?? false,
        userAgent: input.meta.userAgent?.slice(0, 512) ?? null,
        ip: input.meta.ip ?? null,
        expiresAt: input.expiresAt,
      })
      .onConflictDoNothing();
  }

  async get(id: string): Promise<typeof userSessions.$inferSelect | null> {
    const [row] = await this.db.select().from(userSessions).where(eq(userSessions.id, id)).limit(1);
    return row ?? null;
  }

  /** Records activity on refresh: extends expiry, notes the latest address. */
  async touch(exec: Executor, id: string, ip: string | null | undefined, expiresAt?: Date): Promise<void> {
    await exec
      .update(userSessions)
      .set({ lastUsedAt: new Date(), ...(ip ? { ip } : {}), ...(expiresAt ? { expiresAt } : {}) })
      .where(eq(userSessions.id, id));
  }

  /** Cheap, rate-limited activity bump from the request guard. */
  async touchLazily(id: string, ip: string | null): Promise<void> {
    await this.db
      .update(userSessions)
      .set({ lastUsedAt: new Date(), ...(ip ? { ip } : {}) })
      .where(and(eq(userSessions.id, id), lt(userSessions.lastUsedAt, new Date(Date.now() - TOUCH_INTERVAL_MS))));
  }

  async revoke(id: string, reason: string, exec: Executor = this.db): Promise<boolean> {
    const rows = await exec
      .update(userSessions)
      .set({ revokedAt: new Date(), revokedReason: reason })
      .where(and(eq(userSessions.id, id), isNull(userSessions.revokedAt)))
      .returning({ id: userSessions.id });
    await exec
      .update(refreshTokens)
      .set({ revokedAt: new Date() })
      .where(and(eq(refreshTokens.familyId, id), isNull(refreshTokens.revokedAt)));
    // Open realtime connections of this session disconnect (after commit).
    if (rows.length > 0) await this.stream.publishAccessChange({ sessionId: id }, exec);
    return rows.length > 0;
  }

  /**
   * Revokes a user's sessions — all of them, or only those for one account,
   * optionally sparing one (the caller's own). Returns how many were active.
   */
  async revokeForUser(
    userId: string,
    options: { accountId?: string; exceptId?: string; reason: string },
    exec: Executor = this.db,
  ): Promise<number> {
    const sessionScope = and(
      eq(userSessions.userId, userId),
      isNull(userSessions.revokedAt),
      options.accountId ? eq(userSessions.accountId, options.accountId) : undefined,
      options.exceptId ? ne(userSessions.id, options.exceptId) : undefined,
    );
    const rows = await exec
      .update(userSessions)
      .set({ revokedAt: new Date(), revokedReason: options.reason })
      .where(sessionScope)
      .returning({ id: userSessions.id });
    // Refresh tokens are revoked by owner (not only via the session rows) so
    // families that predate session tracking are covered too.
    await exec
      .update(refreshTokens)
      .set({ revokedAt: new Date() })
      .where(
        and(
          eq(refreshTokens.userId, userId),
          isNull(refreshTokens.revokedAt),
          options.accountId ? eq(refreshTokens.accountId, options.accountId) : undefined,
          options.exceptId ? ne(refreshTokens.familyId, options.exceptId) : undefined,
        ),
      );
    // Realtime connections of the user re-check (deactivation and removal come through here too).
    await this.stream.publishAccessChange({ userId, ...(options.accountId ? { accountId: options.accountId } : {}) }, exec);
    return rows.length;
  }

  async listActive(userId: string, currentId: string | undefined): Promise<SessionPayload[]> {
    const rows = await this.db
      .select()
      .from(userSessions)
      .where(
        and(
          eq(userSessions.userId, userId),
          isNull(userSessions.revokedAt),
          or(isNull(userSessions.expiresAt), gt(userSessions.expiresAt, new Date())),
        ),
      )
      .orderBy(desc(userSessions.lastUsedAt))
      .limit(200);
    return rows.map((r) => ({
      id: r.id,
      current: r.id === currentId,
      accountId: r.accountId,
      authMethod: r.authMethod,
      mfa: r.mfa,
      userAgent: r.userAgent,
      ip: r.ip,
      createdAt: r.createdAt.toISOString(),
      lastUsedAt: r.lastUsedAt.toISOString(),
    }));
  }

  /** Active sessions of every member of an account (admin view), newest activity first. */
  async listForAccount(accountId: string, currentId: string | undefined): Promise<AccountSessionPayload[]> {
    const rows = await this.db
      .select({
        session: userSessions,
        email: users.email,
        fullName: userProfiles.fullName,
      })
      .from(userSessions)
      .innerJoin(users, eq(users.id, userSessions.userId))
      .leftJoin(userProfiles, eq(userProfiles.userId, userSessions.userId))
      .where(
        and(
          eq(userSessions.accountId, accountId),
          isNull(userSessions.revokedAt),
          or(isNull(userSessions.expiresAt), gt(userSessions.expiresAt, new Date())),
        ),
      )
      .orderBy(desc(userSessions.lastUsedAt))
      .limit(500);
    return rows.map(({ session: r, email, fullName }) => ({
      id: r.id,
      current: r.id === currentId,
      accountId: r.accountId,
      userId: r.userId,
      email,
      fullName: fullName ?? email,
      authMethod: r.authMethod,
      mfa: r.mfa,
      userAgent: r.userAgent,
      ip: r.ip,
      createdAt: r.createdAt.toISOString(),
      lastUsedAt: r.lastUsedAt.toISOString(),
    }));
  }

  /** The session's account, or 404 when it does not exist. */
  async accountOf(id: string): Promise<{ accountId: string | null; userId: string }> {
    const [row] = await this.db
      .select({ accountId: userSessions.accountId, userId: userSessions.userId })
      .from(userSessions)
      .where(eq(userSessions.id, id))
      .limit(1);
    if (!row) throw new NotFoundException('Session not found');
    return row;
  }

  async assertOwned(userId: string, id: string): Promise<void> {
    const [row] = await this.db
      .select({ id: userSessions.id })
      .from(userSessions)
      .where(and(eq(userSessions.id, id), eq(userSessions.userId, userId)))
      .limit(1);
    if (!row) throw new NotFoundException('Session not found');
  }

  /** Housekeeping: sessions whose refresh tokens are long gone. */
  async purgeStale(olderThan: Date): Promise<number> {
    const rows = await this.db
      .delete(userSessions)
      .where(or(lt(userSessions.expiresAt, olderThan), lt(userSessions.revokedAt, olderThan)))
      .returning({ id: userSessions.id });
    return rows.length;
  }

  /** Raw state for the guard: is the session usable? (missing counts as revoked). */
  async isActive(id: string): Promise<boolean> {
    const res = await this.db.execute(
      sql`select 1 from ${userSessions} where ${userSessions.id} = ${id} and ${userSessions.revokedAt} is null limit 1`,
    );
    const rows = Array.isArray(res) ? res : ((res as { rows?: unknown[] }).rows ?? []);
    return rows.length > 0;
  }
}
