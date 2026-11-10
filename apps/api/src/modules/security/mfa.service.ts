import { BadRequestException, HttpException, HttpStatus, Inject, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, count, eq, isNull, sql } from 'drizzle-orm';
import { createHash } from 'node:crypto';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { mfaRecoveryCodes, userMfa, users } from '../../db/schema';
import type { Env } from '../../config/env';
import { CryptoBox } from './crypto-box';
import {
  base32Decode,
  generateRecoveryCodes,
  generateTotpSecret,
  normalizeRecoveryCode,
  otpauthUri,
  timeStep,
  verifyTotp,
} from './totp';

/** Wrong codes allowed before the second factor locks for LOCKOUT_MS (mirrors the OTP service). */
const LOCKOUT_THRESHOLD = 5;
const LOCKOUT_MS = 15 * 60 * 1000;
const RECOVERY_CODE_COUNT = 10;

export interface MfaStatus {
  enabled: boolean;
  enabledAt: string | null;
  recoveryCodesRemaining: number;
  pendingEnrollment: boolean;
}

function sha256(value: string): string {
  return createHash('sha256').update(value).digest('hex');
}

/**
 * TOTP second factor: enrollment (secret + otpauth URI, confirmed with a
 * first code), verification with replay protection (a time step is accepted
 * at most once), one-time recovery codes (stored hashed), and a per-user
 * lockout after repeated wrong codes.
 */
@Injectable()
export class MfaService {
  private readonly issuer: string;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly box: CryptoBox,
    config: ConfigService<Env, true>,
  ) {
    this.issuer = config.get('MFA_ISSUER', { infer: true });
  }

  async status(userId: string): Promise<MfaStatus> {
    const [row] = await this.db.select().from(userMfa).where(eq(userMfa.userId, userId)).limit(1);
    const [codes] = await this.db
      .select({ n: count() })
      .from(mfaRecoveryCodes)
      .where(and(eq(mfaRecoveryCodes.userId, userId), isNull(mfaRecoveryCodes.usedAt)));
    return {
      enabled: !!row?.enabledAt,
      enabledAt: row?.enabledAt?.toISOString() ?? null,
      recoveryCodesRemaining: row?.enabledAt ? Number(codes?.n ?? 0) : 0,
      pendingEnrollment: !!row?.pendingSecretEnc,
    };
  }

  async isEnabled(userId: string): Promise<boolean> {
    const [row] = await this.db.select({ enabledAt: userMfa.enabledAt }).from(userMfa).where(eq(userMfa.userId, userId)).limit(1);
    return !!row?.enabledAt;
  }

  /** Starts (or restarts) enrollment. The secret is only active once confirmed with a code. */
  async startEnrollment(userId: string): Promise<{ secret: string; otpauthUri: string }> {
    const [user] = await this.db.select({ email: users.email }).from(users).where(eq(users.id, userId)).limit(1);
    if (!user) throw new BadRequestException('User not found');
    if (await this.isEnabled(userId)) {
      throw new BadRequestException({ code: '2fa_already_enabled', message: 'Two-factor authentication is already on.' });
    }
    const secret = generateTotpSecret();
    const sealed = this.box.encrypt(secret, `totp:${userId}`);
    await this.db
      .insert(userMfa)
      .values({ userId, pendingSecretEnc: sealed })
      .onConflictDoUpdate({ target: userMfa.userId, set: { pendingSecretEnc: sealed, updatedAt: new Date() } });
    return { secret, otpauthUri: otpauthUri({ secret, issuer: this.issuer, account: user.email }) };
  }

  /** Confirms enrollment with a code from the app; returns the recovery codes (shown once). */
  async confirmEnrollment(userId: string, code: string, exec: Executor = this.db): Promise<{ recoveryCodes: string[] }> {
    await this.assertNotLocked(userId);
    const [row] = await this.db.select().from(userMfa).where(eq(userMfa.userId, userId)).limit(1);
    if (row?.enabledAt) throw new BadRequestException({ code: '2fa_already_enabled', message: 'Two-factor authentication is already on.' });
    if (!row?.pendingSecretEnc) throw new BadRequestException({ code: '2fa_not_enrolling', message: 'Start setup first.' });
    const secret = this.box.decrypt(row.pendingSecretEnc, `totp:${userId}`);
    const step = verifyTotp(base32Decode(secret), code, Date.now());
    if (step === null) {
      await this.recordFailure(userId);
      throw new BadRequestException({ code: 'invalid_code', message: 'That code is not right. Check the time on your device and try again.' });
    }
    const recoveryCodes = generateRecoveryCodes(RECOVERY_CODE_COUNT);
    await exec
      .update(userMfa)
      .set({
        secretEnc: row.pendingSecretEnc,
        pendingSecretEnc: null,
        enabledAt: new Date(),
        lastUsedStep: step,
        failedAttempts: 0,
        lockedUntil: null,
        updatedAt: new Date(),
      })
      .where(eq(userMfa.userId, userId));
    await this.replaceRecoveryCodes(exec, userId, recoveryCodes);
    return { recoveryCodes };
  }

  /**
   * Verifies a TOTP or recovery code for an enabled user. Wrong codes count
   * toward the lockout; success clears it. Returns which kind matched.
   */
  async verify(userId: string, code: string): Promise<'totp' | 'recovery'> {
    await this.assertNotLocked(userId);
    const [row] = await this.db.select().from(userMfa).where(eq(userMfa.userId, userId)).limit(1);
    if (!row?.enabledAt || !row.secretEnc) {
      throw new BadRequestException({ code: '2fa_not_enabled', message: 'Two-factor authentication is not on.' });
    }

    const trimmed = code.trim();
    if (/^\d{6}$/.test(trimmed.replace(/\s+/g, ''))) {
      const secret = this.box.decrypt(row.secretEnc, `totp:${userId}`);
      const step = verifyTotp(base32Decode(secret), trimmed, Date.now());
      if (step !== null && step > row.lastUsedStep) {
        // Conditional update: two concurrent requests with the same code cannot both pass.
        const claimed = await this.db
          .update(userMfa)
          .set({ lastUsedStep: step, failedAttempts: 0, lockedUntil: null, updatedAt: new Date() })
          .where(and(eq(userMfa.userId, userId), sql`${userMfa.lastUsedStep} < ${step}`))
          .returning({ userId: userMfa.userId });
        if (claimed.length) return 'totp';
      }
    } else {
      const normalized = normalizeRecoveryCode(trimmed);
      const used = await this.db
        .update(mfaRecoveryCodes)
        .set({ usedAt: new Date() })
        .where(
          and(eq(mfaRecoveryCodes.userId, userId), eq(mfaRecoveryCodes.codeHash, sha256(normalized)), isNull(mfaRecoveryCodes.usedAt)),
        )
        .returning({ id: mfaRecoveryCodes.id });
      if (used.length) {
        await this.db.update(userMfa).set({ failedAttempts: 0, lockedUntil: null, updatedAt: new Date() }).where(eq(userMfa.userId, userId));
        return 'recovery';
      }
    }
    await this.recordFailure(userId);
    throw new BadRequestException({ code: 'invalid_code', message: 'That code is not right.' });
  }

  async disable(userId: string): Promise<void> {
    await this.db.delete(mfaRecoveryCodes).where(eq(mfaRecoveryCodes.userId, userId));
    await this.db.delete(userMfa).where(eq(userMfa.userId, userId));
  }

  async regenerateRecoveryCodes(userId: string): Promise<{ recoveryCodes: string[] }> {
    const recoveryCodes = generateRecoveryCodes(RECOVERY_CODE_COUNT);
    await this.db.transaction((tx) => this.replaceRecoveryCodes(tx, userId, recoveryCodes));
    return { recoveryCodes };
  }

  /** Current step for tests and diagnostics. */
  currentStep(nowMs = Date.now()): number {
    return timeStep(nowMs);
  }

  private async replaceRecoveryCodes(exec: Executor, userId: string, codes: string[]): Promise<void> {
    await exec.delete(mfaRecoveryCodes).where(eq(mfaRecoveryCodes.userId, userId));
    await exec.insert(mfaRecoveryCodes).values(codes.map((c) => ({ userId, codeHash: sha256(normalizeRecoveryCode(c)) })));
  }

  private async recordFailure(userId: string): Promise<void> {
    const [row] = await this.db
      .update(userMfa)
      .set({ failedAttempts: sql`${userMfa.failedAttempts} + 1`, updatedAt: new Date() })
      .where(eq(userMfa.userId, userId))
      .returning({ failedAttempts: userMfa.failedAttempts });
    if ((row?.failedAttempts ?? 0) >= LOCKOUT_THRESHOLD) {
      await this.db
        .update(userMfa)
        .set({ lockedUntil: new Date(Date.now() + LOCKOUT_MS), failedAttempts: 0, updatedAt: new Date() })
        .where(eq(userMfa.userId, userId));
    }
  }

  private async assertNotLocked(userId: string): Promise<void> {
    const [row] = await this.db.select({ lockedUntil: userMfa.lockedUntil }).from(userMfa).where(eq(userMfa.userId, userId)).limit(1);
    if (row?.lockedUntil && row.lockedUntil > new Date()) {
      throw new HttpException(
        { code: '2fa_locked', message: 'Too many wrong codes. Try again in a few minutes.' },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
  }
}
