import { Inject, Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { and, eq } from 'drizzle-orm';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import { refreshTokens, userSessions } from '../../db/schema';
import type { AccessTokenPayload, AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { AuditService } from '../security/audit.service';
import { SessionRegistry, type SessionMeta } from '../security/session-registry.service';

export interface TokenPair {
  accessToken: string;
  accessExpiresInSec: number;
  refreshToken: string;
  /** The login session these tokens belong to (see GET /me/sessions). */
  sessionId: string;
}

function sha256(value: string): string {
  return createHash('sha256').update(value).digest('hex');
}

@Injectable()
export class TokenService {
  private readonly accessTtlSec: number;
  private readonly refreshTtlDays: number;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly jwt: JwtService,
    config: ConfigService<Env, true>,
    private readonly sessions: SessionRegistry,
    private readonly audit: AuditService,
  ) {
    this.accessTtlSec = config.get('ACCESS_TOKEN_TTL_SEC', { infer: true });
    this.refreshTtlDays = config.get('REFRESH_TOKEN_TTL_DAYS', { infer: true });
  }

  /** Opens a new login session (user_sessions row + refresh family) and mints its first token pair. */
  async issuePair(ctx: AuthContext, userAgent?: string, meta: Partial<SessionMeta> = {}): Promise<TokenPair> {
    const sessionId = randomUUID();
    await this.sessions.create(this.db, {
      id: sessionId,
      userId: ctx.userId,
      accountId: ctx.accountId || null,
      meta: { method: meta.method ?? 'legacy', mfa: meta.mfa, ip: meta.ip, userAgent: meta.userAgent ?? userAgent },
      expiresAt: this.refreshExpiry(),
    });
    const payload: AccessTokenPayload = { sub: ctx.userId, acc: ctx.accountId, role: ctx.role, typ: 'access', sid: sessionId };
    const accessToken = await this.jwt.signAsync(payload, { expiresIn: this.accessTtlSec });
    const refreshToken = await this.createRefreshToken(ctx, sessionId, userAgent);
    return { accessToken, accessExpiresInSec: this.accessTtlSec, refreshToken, sessionId };
  }

  private refreshExpiry(): Date {
    return new Date(Date.now() + this.refreshTtlDays * 24 * 60 * 60 * 1000);
  }

  /**
   * Rotates a refresh token. Reuse of an already-rotated token revokes the whole
   * family (stolen-token defense) and forces re-login.
   *
   * Rotation runs in a transaction with the token row locked, so two
   * concurrent refreshes with the same token cannot both succeed — the loser
   * observes the row as already rotated and is treated as reuse.
   */
  async rotate(
    rawToken: string,
    userAgent?: string,
    ip?: string | null,
  ): Promise<{ ctx: { userId: string; accountId: string | null }; refreshToken: string; sessionId: string }> {
    const tokenHash = sha256(rawToken);

    const outcome = await this.db.transaction(async (tx) => {
      const [row] = await tx
        .select()
        .from(refreshTokens)
        .where(eq(refreshTokens.tokenHash, tokenHash))
        .limit(1)
        .for('update');

      if (!row || row.expiresAt < new Date()) return { kind: 'invalid' as const };
      if (row.revokedAt || row.replacedById) {
        // A token revoked together with its session (sign-out, admin revoke)
        // is a dead session, not theft; only a rotated-away token is reuse.
        if (!row.replacedById) return { kind: 'invalid' as const };
        return { kind: 'reused' as const, familyId: row.familyId, userId: row.userId, accountId: row.accountId };
      }
      const [session] = await tx
        .select({ revokedAt: userSessions.revokedAt })
        .from(userSessions)
        .where(eq(userSessions.id, row.familyId))
        .limit(1);
      if (session?.revokedAt) return { kind: 'invalid' as const };
      if (!session) {
        // A family that predates session tracking gets its row on first refresh.
        await this.sessions.create(tx, {
          id: row.familyId,
          userId: row.userId,
          accountId: row.accountId,
          meta: { method: 'legacy', ip, userAgent },
          expiresAt: this.refreshExpiry(),
        });
      } else {
        await this.sessions.touch(tx, row.familyId, ip, this.refreshExpiry());
      }

      const newRaw = randomBytes(48).toString('base64url');
      const [replacement] = await tx
        .insert(refreshTokens)
        .values({
          userId: row.userId,
          accountId: row.accountId,
          tokenHash: sha256(newRaw),
          familyId: row.familyId,
          userAgent,
          expiresAt: new Date(Date.now() + this.refreshTtlDays * 24 * 60 * 60 * 1000),
        })
        .returning({ id: refreshTokens.id });
      await tx
        .update(refreshTokens)
        .set({ replacedById: replacement.id, revokedAt: new Date() })
        .where(eq(refreshTokens.id, row.id));

      return { kind: 'ok' as const, userId: row.userId, accountId: row.accountId, refreshToken: newRaw, sessionId: row.familyId };
    });

    if (outcome.kind === 'reused') {
      // Must persist even though the caller gets an error, so it happens
      // outside the (rolled-back-on-throw) transaction.
      await this.db
        .update(refreshTokens)
        .set({ revokedAt: new Date() })
        .where(and(eq(refreshTokens.familyId, outcome.familyId), eq(refreshTokens.userId, outcome.userId)));
      await this.sessions.revoke(outcome.familyId, 'refresh_reuse');
      await this.audit.record(
        { userId: outcome.userId, accountId: outcome.accountId, ip, userAgent },
        { action: 'auth.refresh_reuse_detected', targetType: 'session', targetId: outcome.familyId },
      );
      throw new UnauthorizedException('Session expired. Please log in again.');
    }
    if (outcome.kind === 'invalid') {
      throw new UnauthorizedException('Session expired. Please log in again.');
    }

    return {
      ctx: { userId: outcome.userId, accountId: outcome.accountId },
      refreshToken: outcome.refreshToken,
      sessionId: outcome.sessionId,
    };
  }

  async signAccess(ctx: AuthContext): Promise<{ accessToken: string; accessExpiresInSec: number }> {
    const payload: AccessTokenPayload = { sub: ctx.userId, acc: ctx.accountId, role: ctx.role, typ: 'access', sid: ctx.sessionId };
    return {
      accessToken: await this.jwt.signAsync(payload, { expiresIn: this.accessTtlSec }),
      accessExpiresInSec: this.accessTtlSec,
    };
  }

  /** Logout: revokes the token's whole session. Returns who it belonged to (null for unknown tokens). */
  async revoke(rawToken: string): Promise<{ userId: string; accountId: string | null; sessionId: string } | null> {
    const [row] = await this.db
      .update(refreshTokens)
      .set({ revokedAt: new Date() })
      .where(eq(refreshTokens.tokenHash, sha256(rawToken)))
      .returning({ userId: refreshTokens.userId, accountId: refreshTokens.accountId, familyId: refreshTokens.familyId });
    if (!row) return null;
    await this.sessions.revoke(row.familyId, 'logout');
    return { userId: row.userId, accountId: row.accountId, sessionId: row.familyId };
  }

  /** Revokes every session of the user, optionally sparing one (the caller's). */
  async revokeAllForUser(userId: string, exceptSessionId?: string): Promise<void> {
    await this.sessions.revokeForUser(userId, { exceptId: exceptSessionId, reason: 'password_changed' });
  }

  private async createRefreshToken(ctx: AuthContext, familyId: string, userAgent?: string): Promise<string> {
    const raw = randomBytes(48).toString('base64url');
    await this.db.insert(refreshTokens).values({
      userId: ctx.userId,
      accountId: ctx.accountId || null,
      tokenHash: sha256(raw),
      familyId,
      userAgent,
      expiresAt: this.refreshExpiry(),
    });
    return raw;
  }
}
