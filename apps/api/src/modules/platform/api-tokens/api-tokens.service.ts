import { BadRequestException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { and, count, desc, eq, isNull, or, sql } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../../db/db.module';
import { withRlsBypass } from '../../../db/tenant-scope';
import { apiTokens, userProfiles } from '../../../db/schema';
import { isApiScope, type ApiScope } from '../../../common/api-scopes';
import type { AuthContext } from '../../../common/auth-context';
import { AuditService } from '../../security/audit.service';
import { EventsService } from '../../events/events.service';
import { rowsOf } from '../../events/jobs.service';
import { platformConfig } from '../platform-config';
import { charge, effectivePolicy, rateLimitHeaders, type RateLimitPolicy } from './rate-limit';
import { generateToken, hashToken, lastFour, parseToken, TOKEN_PREFIXES, type TokenKind } from './token-format';

const MAX_TOKENS_PER_USER = 50;

export interface CreateTokenInput {
  name: string;
  kind?: TokenKind;
  scopes: string[];
  expiresInDays?: number;
  expiresAt?: string;
  rateLimitPerMinute?: number;
  rateLimitBurst?: number;
}

export interface TokenSummary {
  id: string;
  name: string;
  kind: TokenKind;
  /** Display form, e.g. `dfp_…9fQ2`. */
  display: string;
  prefix: string;
  lastFour: string;
  scopes: string[];
  userId: string;
  userName: string | null;
  expiresAt: string | null;
  revokedAt: string | null;
  lastUsedAt: string | null;
  lastUsedIp: string | null;
  rateLimit: RateLimitPolicy;
  createdAt: string;
  status: 'active' | 'expired' | 'revoked';
}

export interface TokenAuthResult {
  auth: AuthContext;
  allowed: boolean;
  headers: Record<string, string>;
  retryAfterSec: number;
}

/**
 * API tokens: creation (secret shown once), listing, revocation, and the
 * per-request authentication + rate-limit charge used by the middleware.
 */
@Injectable()
export class ApiTokensService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly events: EventsService,
    private readonly audit: AuditService,
  ) {}

  private defaults(): RateLimitPolicy {
    const cfg = platformConfig();
    return { perMinute: cfg.API_RATE_LIMIT_PER_MINUTE, burst: cfg.API_RATE_LIMIT_BURST };
  }

  async create(auth: AuthContext, input: CreateTokenInput): Promise<TokenSummary & { token: string }> {
    const kind: TokenKind = input.kind ?? 'personal';
    if (kind === 'account' && auth.role !== 'admin') throw new ForbiddenException('Only account admins can create account tokens');

    const scopes = [...new Set(input.scopes)];
    if (scopes.length === 0) throw new BadRequestException('A token needs at least one scope');
    for (const scope of scopes) if (!isApiScope(scope)) throw new BadRequestException(`Unknown scope "${scope}"`);
    if (scopes.includes('admin') && kind !== 'account') {
      throw new BadRequestException('The admin scope is only available on account tokens (dfa_)');
    }

    let expiresAt: Date | null = null;
    if (input.expiresAt) {
      expiresAt = new Date(input.expiresAt);
      if (Number.isNaN(expiresAt.getTime())) throw new BadRequestException('expiresAt must be an ISO timestamp');
    } else if (input.expiresInDays) {
      expiresAt = new Date(Date.now() + input.expiresInDays * 86_400_000);
    }
    if (expiresAt && expiresAt.getTime() <= Date.now()) throw new BadRequestException('expiresAt must be in the future');

    const [{ n }] = await this.db
      .select({ n: count() })
      .from(apiTokens)
      .where(and(eq(apiTokens.accountId, auth.accountId), eq(apiTokens.userId, auth.userId), isNull(apiTokens.revokedAt)));
    if (Number(n) >= MAX_TOKENS_PER_USER) throw new BadRequestException(`At most ${MAX_TOKENS_PER_USER} active tokens per user`);

    const token = generateToken(kind);
    const row = await this.events.transaction(async (tx) => {
      const [created] = await tx
      .insert(apiTokens)
      .values({
        accountId: auth.accountId,
        userId: auth.userId,
        kind,
        name: input.name.trim(),
        tokenHash: hashToken(token),
        prefix: TOKEN_PREFIXES[kind],
        lastFour: lastFour(token),
        scopes,
        expiresAt,
        rateLimitPerMinute: input.rateLimitPerMinute ?? null,
        rateLimitBurst: input.rateLimitBurst ?? null,
      })
      .returning();
      await this.events.record(tx, auth, {
        type: 'account.api_token_created',
        payload: { tokenId: created.id, kind, name: created.name, scopes, ownerUserId: auth.userId },
      });
      await this.audit.record(
        auth,
        { action: 'api_token.created', targetType: 'api_token', targetId: created.id, metadata: { kind, name: created.name, scopes } },
        tx,
      );
      return created;
    });
    const [summary] = await this.present([{ ...row, userName: null }]);
    return { ...summary, token };
  }

  /**
   * The caller's own tokens; admins additionally see the account tokens, and
   * with `all` every member's tokens (for oversight and revocation).
   */
  async list(auth: AuthContext, options: { all?: boolean } = {}): Promise<TokenSummary[]> {
    const admin = auth.role === 'admin';
    const visibility = admin && options.all
      ? undefined
      : admin
        ? or(eq(apiTokens.userId, auth.userId), eq(apiTokens.kind, 'account'))
        : and(eq(apiTokens.userId, auth.userId), eq(apiTokens.kind, 'personal'));
    const rows = await this.db
      .select({ token: apiTokens, userName: userProfiles.fullName })
      .from(apiTokens)
      .leftJoin(userProfiles, eq(userProfiles.userId, apiTokens.userId))
      .where(and(eq(apiTokens.accountId, auth.accountId), visibility))
      .orderBy(desc(apiTokens.createdAt));
    return this.present(rows.map((r) => ({ ...r.token, userName: r.userName })));
  }

  /** Revokes immediately. Owners revoke their own; admins revoke any token in the account. */
  async revoke(auth: AuthContext, tokenId: string): Promise<{ ok: true }> {
    const [row] = await this.db
      .select()
      .from(apiTokens)
      .where(and(eq(apiTokens.id, tokenId), eq(apiTokens.accountId, auth.accountId)))
      .limit(1);
    if (!row || (row.userId !== auth.userId && auth.role !== 'admin')) throw new NotFoundException('Token not found');
    if (!row.revokedAt) {
      await this.events.transaction(async (tx) => {
        await tx
          .update(apiTokens)
          .set({ revokedAt: new Date(), revokedByUserId: auth.userId })
          .where(and(eq(apiTokens.id, tokenId), isNull(apiTokens.revokedAt)));
        await this.events.record(tx, auth, {
          type: 'account.api_token_revoked',
          payload: { tokenId, kind: row.kind, name: row.name, ownerUserId: row.userId },
        });
        await this.audit.record(
          auth,
          { action: 'api_token.revoked', targetType: 'api_token', targetId: tokenId, metadata: { kind: row.kind, name: row.name, ownerUserId: row.userId } },
          tx,
        );
      });
    }
    return { ok: true };
  }

  /**
   * Authenticates a raw bearer token and charges one request to its bucket,
   * in one statement. Returns null when the token is malformed, unknown,
   * revoked, expired, or its user is no longer an active member (or, for an
   * account token, no longer an admin) — so removing or deactivating someone
   * stops their tokens on the very next request.
   */
  async authenticate(raw: string, ip: string | undefined): Promise<TokenAuthResult | null> {
    const parsed = parseToken(raw);
    if (!parsed) return null;
    const defaults = this.defaults();
    // The token names its account, so the lookup runs before (and across) accounts.
    const res = await withRlsBypass('api-token.lookup', () => this.db.execute(sql`
      with cur as (
        select t.id, t.user_id, t.account_id, t.kind, t.scopes, m.role,
               least(${defaults.perMinute}, coalesce(t.rate_limit_per_minute, ${defaults.perMinute}))::float8 as per_minute,
               least(${defaults.burst}, coalesce(t.rate_limit_burst, ${defaults.burst}))::float8 as burst,
               t.bucket_tokens, t.bucket_refilled_at
        from ${apiTokens} t
        join account_members m on m.account_id = t.account_id and m.user_id = t.user_id and m.status = 'active'
        where t.token_hash = ${hashToken(parsed.token)}
          and t.revoked_at is null
          and (t.expires_at is null or t.expires_at > now())
          and (t.kind <> 'account' or m.role = 'admin')
        for update of t
      ), calc as (
        select cur.*,
               least(cur.burst, coalesce(cur.bucket_tokens, cur.burst)
                 + greatest(0, extract(epoch from (now() - coalesce(cur.bucket_refilled_at, now())))) * cur.per_minute / 60.0) as avail
        from cur
      ), upd as (
        update ${apiTokens} t
        set bucket_tokens = case when calc.avail >= 1 then calc.avail - 1 else calc.avail end,
            bucket_refilled_at = now(),
            last_used_at = case when calc.avail >= 1 then now() else t.last_used_at end,
            last_used_ip = case when calc.avail >= 1 then ${ip ?? null} else t.last_used_ip end
        from calc where t.id = calc.id
        returning t.id
      )
      select calc.id, calc.user_id, calc.account_id, calc.kind, calc.scopes, calc.role, calc.per_minute, calc.burst, calc.avail,
             (select count(*) from upd) as updated
      from calc`));
    const row = rowsOf(res)[0];
    if (!row) return null;

    const policy: RateLimitPolicy = { perMinute: Number(row.per_minute), burst: Number(row.burst) };
    const { allowed, remaining } = charge(Number(row.avail));
    const headers = rateLimitHeaders(policy, remaining, allowed);
    return {
      auth: {
        userId: String(row.user_id),
        accountId: String(row.account_id),
        role: row.role as AuthContext['role'],
        apiToken: { id: String(row.id), kind: row.kind as TokenKind, scopes: (row.scopes as string[]) ?? [] },
      },
      allowed,
      headers,
      retryAfterSec: allowed ? 0 : Number(headers['Retry-After']),
    };
  }

  private async present(
    rows: Array<typeof apiTokens.$inferSelect & { userName: string | null }>,
  ): Promise<TokenSummary[]> {
    const defaults = this.defaults();
    const now = Date.now();
    return rows.map((row) => ({
      id: row.id,
      name: row.name,
      kind: row.kind as TokenKind,
      display: `${row.prefix}…${row.lastFour}`,
      prefix: row.prefix,
      lastFour: row.lastFour,
      scopes: row.scopes as ApiScope[],
      userId: row.userId,
      userName: row.userName,
      expiresAt: row.expiresAt?.toISOString() ?? null,
      revokedAt: row.revokedAt?.toISOString() ?? null,
      lastUsedAt: row.lastUsedAt?.toISOString() ?? null,
      lastUsedIp: row.lastUsedIp,
      rateLimit: effectivePolicy(defaults, { perMinute: row.rateLimitPerMinute, burst: row.rateLimitBurst }),
      createdAt: row.createdAt.toISOString(),
      status: row.revokedAt ? 'revoked' : row.expiresAt && row.expiresAt.getTime() <= now ? 'expired' : 'active',
    }));
  }
}
