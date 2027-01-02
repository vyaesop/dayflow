import { BadRequestException, Inject, Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, desc, eq, inArray } from 'drizzle-orm';
import * as argon2 from 'argon2';
import { createHash } from 'node:crypto';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { passwordHistory } from '../../db/schema';
import type { Env } from '../../config/env';

/** Parses a HIBP range response (`SUFFIX:COUNT` lines) and returns the count for `suffix` (0 when absent). */
export function breachCountFromRange(body: string, suffix: string): number {
  const wanted = suffix.toUpperCase();
  for (const line of body.split(/\r?\n/)) {
    const [hashSuffix, count] = line.trim().split(':');
    if (hashSuffix?.toUpperCase() === wanted) return Number(count) || 0;
  }
  return 0;
}

/**
 * Password rules applied to every new password (sign-up, change):
 * minimum length (PASSWORD_MIN_LENGTH), optional breached-password check
 * against Have I Been Pwned's k-anonymity range API (PASSWORD_BREACH_CHECK —
 * only the first 5 hex chars of the SHA-1 leave the server, and any failure
 * of the service is logged and ignored), and no reuse of the current or last
 * PASSWORD_HISTORY_COUNT passwords.
 */
@Injectable()
export class PasswordPolicyService {
  private readonly logger = new Logger(PasswordPolicyService.name);
  readonly minLength: number;
  readonly historyCount: number;
  private readonly breachCheck: boolean;
  private readonly hibpUrl: string;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    config: ConfigService<Env, true>,
  ) {
    this.minLength = config.get('PASSWORD_MIN_LENGTH', { infer: true });
    this.historyCount = config.get('PASSWORD_HISTORY_COUNT', { infer: true });
    this.breachCheck = config.get('PASSWORD_BREACH_CHECK', { infer: true });
    this.hibpUrl = config.get('HIBP_API_URL', { infer: true }).replace(/\/+$/, '');
  }

  /** The rules, for the admin security page. */
  describe(): { minLength: number; historyCount: number; breachCheck: boolean } {
    return { minLength: this.minLength, historyCount: this.historyCount, breachCheck: this.breachCheck };
  }

  /** Throws 400 `{ code }` when `password` may not be used. `currentHash` is the user's current password hash, if any. */
  async assertAcceptable(password: string, options: { userId?: string; currentHash?: string | null } = {}): Promise<void> {
    if (password.length < this.minLength) {
      throw new BadRequestException({ code: 'password_too_short', message: `Use at least ${this.minLength} characters.` });
    }
    if (options.userId && this.historyCount > 0) {
      const previous = await this.db
        .select({ passwordHash: passwordHistory.passwordHash })
        .from(passwordHistory)
        .where(eq(passwordHistory.userId, options.userId))
        .orderBy(desc(passwordHistory.createdAt))
        .limit(this.historyCount);
      const hashes = [options.currentHash, ...previous.map((p) => p.passwordHash)].filter((h): h is string => !!h);
      for (const hash of hashes) {
        if (await argon2.verify(hash, password).catch(() => false)) {
          throw new BadRequestException({
            code: 'password_reused',
            message: `Choose a password you have not used for your last ${this.historyCount} changes.`,
          });
        }
      }
    }
    if (this.breachCheck && (await this.breachCount(password)) > 0) {
      throw new BadRequestException({
        code: 'password_breached',
        message: 'This password has appeared in a data breach. Choose a different one.',
      });
    }
  }

  /** Remembers the outgoing hash and trims history to the configured depth. */
  async remember(exec: Executor, userId: string, previousHash: string | null | undefined): Promise<void> {
    if (!previousHash || this.historyCount === 0) return;
    await exec.insert(passwordHistory).values({ userId, passwordHash: previousHash });
    const keep = await exec
      .select({ id: passwordHistory.id })
      .from(passwordHistory)
      .where(eq(passwordHistory.userId, userId))
      .orderBy(desc(passwordHistory.createdAt))
      .limit(this.historyCount);
    const all = await exec.select({ id: passwordHistory.id }).from(passwordHistory).where(eq(passwordHistory.userId, userId));
    const stale = all.map((r) => r.id).filter((id) => !keep.some((k) => k.id === id));
    if (stale.length) {
      await exec.delete(passwordHistory).where(and(eq(passwordHistory.userId, userId), inArray(passwordHistory.id, stale)));
    }
  }

  /** Breach count from HIBP; 0 on any failure (fail-open, logged). */
  async breachCount(password: string): Promise<number> {
    const sha1 = createHash('sha1').update(password).digest('hex').toUpperCase();
    const prefix = sha1.slice(0, 5);
    try {
      const res = await fetch(`${this.hibpUrl}/range/${prefix}`, {
        headers: { 'Add-Padding': 'true', 'User-Agent': 'Dayflow-API' },
        signal: AbortSignal.timeout(3_000),
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      return breachCountFromRange(await res.text(), sha1.slice(5));
    } catch (err) {
      this.logger.warn(`Breached-password check unavailable, allowing the password: ${(err as Error).message}`);
      return 0;
    }
  }
}
