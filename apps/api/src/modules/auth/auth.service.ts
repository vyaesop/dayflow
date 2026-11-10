import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { OAuth2Client } from 'google-auth-library';
import { eq } from 'drizzle-orm';
import * as argon2 from 'argon2';
import { randomBytes } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import {
  accountMembers,
  accounts,
  notificationPrefs,
  userProfiles,
  users,
  workspaces,
} from '../../db/schema';
import type { AuthContext, MfaChallengePayload, SelectTokenPayload, SignupTokenPayload } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { MailService } from '../mail/mail.service';
import { BoardSeederService } from '../boards/board-seeder.service';
import { AuditService } from '../security/audit.service';
import { MfaService } from '../security/mfa.service';
import { PasswordPolicyService } from '../security/password-policy.service';
import { SecurityPolicyService, ssoRequired } from '../security/security-policy.service';
import { SessionRegistry, type AuthMethod } from '../security/session-registry.service';
import { OtpService } from './otp.service';
import { SessionService, type AccountSummary, type AuthSession } from './session.service';
import { TokenService } from './token.service';
import type { CompleteSignupDto } from './dto/auth.dto';

export type OtpVerifyResult =
  | { status: 'new_user'; signupToken: string }
  | { status: 'existing'; selectToken: string; accounts: AccountSummary[] };

export type PasswordLoginResult =
  | { status: 'ok'; session: AuthSession }
  | { status: 'choose'; selectToken: string; accounts: AccountSummary[] }
  | { status: '2fa_required'; challengeToken: string };

/** Where a request came from — recorded on sessions and audit entries. */
export interface ClientMeta {
  ip?: string | null;
  userAgent?: string;
}

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);
  private readonly devEcho: boolean;
  private readonly googleClient: OAuth2Client | null;
  private readonly googleClientId: string | null;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly otp: OtpService,
    private readonly tokens: TokenService,
    private readonly sessions: SessionService,
    private readonly mail: MailService,
    private readonly jwt: JwtService,
    private readonly seeder: BoardSeederService,
    config: ConfigService<Env, true>,
    private readonly audit: AuditService,
    private readonly mfa: MfaService,
    private readonly passwords: PasswordPolicyService,
    private readonly policy: SecurityPolicyService,
    private readonly registry: SessionRegistry,
  ) {
    this.devEcho = config.get('NODE_ENV', { infer: true }) !== 'production' && !!config.get('OTP_DEV_ECHO', { infer: true });
    const googleClientId = config.get('GOOGLE_CLIENT_ID', { infer: true });
    this.googleClientId = googleClientId ?? null;
    this.googleClient = googleClientId ? new OAuth2Client(googleClientId) : null;
  }

  async requestOtp(email: string, purpose: 'signup' | 'login'): Promise<{ ok: true; resendAfterSec: number; devCode?: string }> {
    const normalized = normalizeEmail(email);
    const code = await this.otp.issue(normalized, purpose);
    await this.mail.sendOtpEmail(normalized, code, purpose);
    if (this.devEcho) {
      this.logger.log(`[dev] OTP for ${normalized}: ${code}`);
      return { ok: true, resendAfterSec: 30, devCode: code };
    }
    return { ok: true, resendAfterSec: 30 };
  }

  async verifyOtp(email: string, code: string, client: ClientMeta = {}): Promise<OtpVerifyResult> {
    const normalized = normalizeEmail(email);
    try {
      await this.otp.verifyAndConsume(normalized, code);
    } catch (err) {
      await this.auditLoginFailure(normalized, 'otp', 'invalid_code', client);
      throw err;
    }

    const [user] = await this.db.select().from(users).where(eq(users.email, normalized)).limit(1);
    if (!user) {
      const payload: SignupTokenPayload = { email: normalized, typ: 'signup' };
      const signupToken = await this.jwt.signAsync(payload, { expiresIn: '30m' });
      return { status: 'new_user', signupToken };
    }

    if (!user.emailVerifiedAt) {
      await this.db.update(users).set({ emailVerifiedAt: new Date() }).where(eq(users.id, user.id));
    }
    const payload: SelectTokenPayload = { sub: user.id, typ: 'select', amr: 'otp' };
    const selectToken = await this.jwt.signAsync(payload, { expiresIn: '10m' });
    const accountList = await this.sessions.accountsForUser(user.id);
    return { status: 'existing', selectToken, accounts: accountList };
  }

  async completeSignup(dto: CompleteSignupDto, userAgent?: string, client: ClientMeta = {}): Promise<AuthSession> {
    let payload: SignupTokenPayload;
    try {
      payload = await this.jwt.verifyAsync<SignupTokenPayload>(dto.signupToken);
      if (payload.typ !== 'signup') throw new Error();
    } catch {
      throw new UnauthorizedException('Sign-up session expired. Please verify your email again.');
    }

    const email = payload.email;
    const [existing] = await this.db.select({ id: users.id }).from(users).where(eq(users.email, email)).limit(1);
    if (existing) {
      throw new ConflictException('An account with this email already exists. Please log in.');
    }
    await this.passwords.assertAcceptable(dto.password);

    const passwordHash = await argon2.hash(dto.password);
    const { userId, accountId } = await this.db.transaction(async (tx) => {
      const [user] = await tx
        .insert(users)
        .values({ email, passwordHash, emailVerifiedAt: new Date() })
        .returning({ id: users.id });

      await tx.insert(userProfiles).values({
        userId: user.id,
        fullName: dto.fullName.trim(),
        useFor: dto.useFor,
        manageCategory: dto.manageCategory,
        workCategory: dto.workCategory,
        onboardingCompletedAt: new Date(),
        setupChecklist: ['create_first_board'],
      });
      await tx.insert(notificationPrefs).values({ userId: user.id });

      const accountName = `${firstNameOf(dto.fullName)}'s team`;
      const [account] = await tx
        .insert(accounts)
        .values({ name: accountName, slug: slugify(accountName) })
        .returning({ id: accounts.id });
      await tx.insert(accountMembers).values({
        accountId: account.id,
        userId: user.id,
        role: 'admin',
        lastUsedAt: new Date(),
      });

      return { userId: user.id, accountId: account.id };
    });

    // Seed workspace + first board outside the user transaction to keep it small.
    const [workspace] = await this.db
      .insert(workspaces)
      .values({ accountId, name: 'Main workspace', createdByUserId: userId })
      .returning({ id: workspaces.id });
    await this.seeder.seedFirstBoard({ accountId, workspaceId: workspace.id, userId });

    return this.sessions.createSession(userId, accountId, userAgent, { method: 'signup', ip: client.ip });
  }

  async selectAccount(selectToken: string, accountId: string, userAgent?: string, client: ClientMeta = {}): Promise<AuthSession> {
    let payload: SelectTokenPayload;
    try {
      payload = await this.jwt.verifyAsync<SelectTokenPayload>(selectToken);
      if (payload.typ !== 'select') throw new Error();
    } catch {
      throw new UnauthorizedException('Login session expired. Please start again.');
    }
    return this.sessions.createSession(payload.sub, accountId, userAgent, {
      method: (payload.amr as AuthMethod | undefined) ?? 'otp',
      mfa: !!payload.mfa,
      ip: client.ip,
    });
  }

  async passwordLogin(email: string, password: string, userAgent?: string, client: ClientMeta = {}): Promise<PasswordLoginResult> {
    const normalized = normalizeEmail(email);
    const [user] = await this.db.select().from(users).where(eq(users.email, normalized)).limit(1);
    if (!user?.passwordHash || !(await argon2.verify(user.passwordHash, password))) {
      await this.auditLoginFailure(normalized, 'password', 'invalid_credentials', client);
      throw new UnauthorizedException('Incorrect email or password.');
    }

    const allowed = await this.passwordAccounts(user.id, normalized, client);
    if (await this.mfa.isEnabled(user.id)) {
      const payload: MfaChallengePayload = {
        sub: user.id,
        typ: 'mfa',
        purpose: 'verify',
        ...(allowed.length === 1 ? { acc: allowed[0].id } : {}),
      };
      return { status: '2fa_required', challengeToken: await this.jwt.signAsync(payload, { expiresIn: '10m' }) };
    }
    return this.finishPasswordLogin(user.id, allowed, false, userAgent, client);
  }

  /** Accounts a password login may open: active ones whose SSO enforcement does not refuse it. */
  private async passwordAccounts(userId: string, email: string, client: ClientMeta): Promise<AccountSummary[]> {
    const accountList = await this.sessions.accountsForUser(userId);
    if (accountList.length === 0) {
      throw new UnauthorizedException('This user has no active accounts.');
    }
    const enforcement = await this.policy.ssoEnforcement(accountList.map((a) => a.id));
    const allowed = accountList.filter((a) => !enforcement.get(a.id)?.enforce);
    if (allowed.length === 0) {
      await this.auditLoginFailure(email, 'password', 'sso_required', client);
      throw ssoRequired(accountList[0].id);
    }
    return allowed;
  }

  private async finishPasswordLogin(
    userId: string,
    allowed: AccountSummary[],
    mfa: boolean,
    userAgent: string | undefined,
    client: ClientMeta,
  ): Promise<PasswordLoginResult> {
    if (allowed.length === 1) {
      return {
        status: 'ok',
        session: await this.sessions.createSession(userId, allowed[0].id, userAgent, { method: 'password', mfa, ip: client.ip }),
      };
    }
    const payload: SelectTokenPayload = { sub: userId, typ: 'select', amr: 'password', mfa };
    const selectToken = await this.jwt.signAsync(payload, { expiresIn: '10m' });
    return { status: 'choose', selectToken, accounts: allowed };
  }

  private async verifyChallenge(challengeToken: string): Promise<MfaChallengePayload> {
    try {
      const payload = await this.jwt.verifyAsync<MfaChallengePayload>(challengeToken);
      if (payload.typ !== 'mfa') throw new Error();
      return payload;
    } catch {
      throw new UnauthorizedException({ code: 'challenge_expired', message: 'Login session expired. Please start again.' });
    }
  }

  /** Password login, step 2 when 2FA is required but not set up: returns the TOTP secret. */
  async startLoginEnrollment(challengeToken: string): Promise<{ secret: string; otpauthUri: string }> {
    const payload = await this.verifyChallenge(challengeToken);
    if (payload.purpose !== 'setup') {
      throw new BadRequestException({ code: '2fa_already_enabled', message: 'Two-factor authentication is already on.' });
    }
    return this.mfa.startEnrollment(payload.sub);
  }

  /**
   * Password login, step 2: a TOTP or recovery code (or, for `setup`
   * challenges, the first code from the newly added authenticator, which
   * turns 2FA on and returns recovery codes once).
   */
  async completeSecondFactor(
    challengeToken: string,
    code: string,
    userAgent?: string,
    client: ClientMeta = {},
  ): Promise<PasswordLoginResult & { recoveryCodes?: string[] }> {
    const payload = await this.verifyChallenge(challengeToken);
    const actor = { userId: payload.sub, accountId: payload.acc ?? null, ip: client.ip, userAgent };
    let recoveryCodes: string[] | undefined;
    try {
      if (payload.purpose === 'setup') {
        recoveryCodes = (await this.mfa.confirmEnrollment(payload.sub, code)).recoveryCodes;
        await this.audit.record(actor, { action: 'auth.2fa.enabled', targetType: 'user', targetId: payload.sub, metadata: { during: 'login' } });
      } else {
        const kind = await this.mfa.verify(payload.sub, code);
        if (kind === 'recovery') {
          await this.audit.record(actor, { action: 'auth.2fa.recovery_code_used', targetType: 'user', targetId: payload.sub });
        }
      }
    } catch (err) {
      await this.audit.record(actor, { action: 'auth.2fa.failed', targetType: 'user', targetId: payload.sub });
      throw err;
    }

    const [user] = await this.db.select({ email: users.email }).from(users).where(eq(users.id, payload.sub)).limit(1);
    if (!user) throw new UnauthorizedException();
    let result: PasswordLoginResult;
    if (payload.acc) {
      result = {
        status: 'ok',
        session: await this.sessions.createSession(payload.sub, payload.acc, userAgent, { method: 'password', mfa: true, ip: client.ip }),
      };
    } else {
      const allowed = await this.passwordAccounts(payload.sub, user.email, client);
      result = await this.finishPasswordLogin(payload.sub, allowed, true, userAgent, client);
    }
    return recoveryCodes ? { ...result, recoveryCodes } : result;
  }

  /** One failed-login audit row per account the user belongs to (or one unattributed row). */
  private async auditLoginFailure(email: string, method: string, reason: string, client: ClientMeta): Promise<void> {
    const [user] = await this.db.select({ id: users.id }).from(users).where(eq(users.email, email)).limit(1);
    const accountIds = user ? (await this.sessions.accountsForUser(user.id)).map((a) => a.id) : [];
    await this.audit.recordForAccounts(
      { userId: user?.id ?? null, ip: client.ip, userAgent: client.userAgent },
      accountIds,
      { action: 'auth.login.failed', targetType: 'user', targetId: user?.id ?? null, metadata: { method, reason, email } },
    );
  }

  async googleLogin(idToken: string, userAgent?: string, client: ClientMeta = {}): Promise<AuthSession> {
    if (!this.googleClient || !this.googleClientId) {
      throw new BadRequestException('Google sign-in is not configured on this server.');
    }
    // `audience` is mandatory: without it any Google OAuth client's tokens
    // would be accepted, letting a third-party app log in as its users here.
    let info;
    try {
      const ticket = await this.googleClient.verifyIdToken({ idToken, audience: this.googleClientId });
      info = ticket.getPayload();
    } catch {
      throw new UnauthorizedException('Google token could not be verified.');
    }
    if (!info?.email || !info.sub) {
      throw new UnauthorizedException('Google token could not be verified.');
    }
    const email = normalizeEmail(info.email);

    const [existing] = await this.db.select().from(users).where(eq(users.email, email)).limit(1);
    if (existing) {
      if (!existing.googleSub) {
        await this.db.update(users).set({ googleSub: info.sub, emailVerifiedAt: existing.emailVerifiedAt ?? new Date() }).where(eq(users.id, existing.id));
      }
      const accountList = await this.sessions.accountsForUser(existing.id);
      if (accountList.length === 0) throw new UnauthorizedException('This user has no active accounts.');
      return this.sessions.createSession(existing.id, accountList[0].id, userAgent, { method: 'google', ip: client.ip });
    }

    // First-time Google user: provision like a signup, onboarding still pending.
    const fullName = info.name ?? email.split('@')[0];
    const { userId, accountId } = await this.db.transaction(async (tx) => {
      const [user] = await tx
        .insert(users)
        .values({ email, googleSub: info.sub, emailVerifiedAt: new Date() })
        .returning({ id: users.id });
      await tx.insert(userProfiles).values({
        userId: user.id,
        fullName,
        avatarUrl: info.picture,
        setupChecklist: ['create_first_board'],
      });
      await tx.insert(notificationPrefs).values({ userId: user.id });
      const accountName = `${firstNameOf(fullName)}'s team`;
      const [account] = await tx
        .insert(accounts)
        .values({ name: accountName, slug: slugify(accountName) })
        .returning({ id: accounts.id });
      await tx.insert(accountMembers).values({ accountId: account.id, userId: user.id, role: 'admin', lastUsedAt: new Date() });
      return { userId: user.id, accountId: account.id };
    });
    const [workspace] = await this.db
      .insert(workspaces)
      .values({ accountId, name: 'Main workspace', createdByUserId: userId })
      .returning({ id: workspaces.id });
    await this.seeder.seedFirstBoard({ accountId, workspaceId: workspace.id, userId });
    return this.sessions.createSession(userId, accountId, userAgent, { method: 'google', ip: client.ip });
  }

  async refresh(rawToken: string, userAgent?: string, client: ClientMeta = {}): Promise<AuthSession> {
    const { ctx, refreshToken, sessionId } = await this.tokens.rotate(rawToken, userAgent, client.ip);
    if (!ctx.accountId) throw new UnauthorizedException('Session expired. Please log in again.');
    await this.sessions.assertActiveMembership(ctx.userId, ctx.accountId);
    await this.policy.assertIpAllowed(ctx.accountId, client.ip);
    const me = await this.sessions.buildMe(ctx.userId, ctx.accountId);
    const access = await this.tokens.signAccess({
      userId: ctx.userId,
      accountId: ctx.accountId,
      role: me.account.role as AuthContext['role'],
      sessionId,
    });
    return { ...me, ...access, refreshToken, sessionId };
  }

  async logout(rawToken: string, client: ClientMeta = {}): Promise<void> {
    const revoked = await this.tokens.revoke(rawToken);
    if (revoked) {
      await this.audit.record(
        { userId: revoked.userId, accountId: revoked.accountId, ip: client.ip, userAgent: client.userAgent },
        { action: 'auth.logout', targetType: 'session', targetId: revoked.sessionId },
      );
    }
  }

  /**
   * Switching accounts opens a session for the other account that inherits
   * how this one was authenticated, so a password session cannot be used to
   * step around another account's SSO enforcement or 2FA requirement.
   */
  async switchAccount(auth: AuthContext, accountId: string, userAgent?: string): Promise<AuthSession> {
    const source = auth.sessionId ? await this.registry.get(auth.sessionId) : null;
    const inherited = source?.authMethod;
    const method = (inherited && inherited !== 'legacy' && inherited !== 'signup' ? inherited : 'password') as AuthMethod;
    return this.sessions.createSession(auth.userId, accountId, userAgent, {
      method,
      mfa: source?.mfa ?? false,
      ip: auth.ip,
      via: 'switch',
    });
  }

  async changePassword(auth: AuthContext, currentPassword: string, newPassword: string): Promise<void> {
    const [user] = await this.db.select().from(users).where(eq(users.id, auth.userId)).limit(1);
    if (!user) throw new UnauthorizedException();
    if (user.passwordHash && !(await argon2.verify(user.passwordHash, currentPassword))) {
      throw new BadRequestException('Current password is incorrect.');
    }
    await this.passwords.assertAcceptable(newPassword, { userId: auth.userId, currentHash: user.passwordHash });
    const newHash = await argon2.hash(newPassword);
    await this.db.transaction(async (tx) => {
      await tx.update(users).set({ passwordHash: newHash, updatedAt: new Date() }).where(eq(users.id, auth.userId));
      await this.passwords.remember(tx, auth.userId, user.passwordHash);
    });
    // Every other device is signed out; this one stays signed in.
    await this.tokens.revokeAllForUser(auth.userId, auth.sessionId);
    await this.audit.record(auth, { action: 'auth.password.changed', targetType: 'user', targetId: auth.userId });
  }
}

function normalizeEmail(email: string): string {
  return email.trim().toLowerCase();
}

/** Exported for unit tests; used to derive the default account name. */
export function firstNameOf(fullName: string): string {
  return fullName.trim().split(/\s+/)[0] || 'My';
}

/** Exported for unit tests. Appends 6 random hex chars to keep slugs unique. */
export function slugify(name: string): string {
  const base = name
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return `${base}-${randomBytes(3).toString('hex')}`;
}
