import { BadRequestException, ForbiddenException, Inject, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { eq, inArray } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import { accountSecurityPolicies, accountSettings, ssoConnections, userMfa } from '../../db/schema';
import type { AuthContext, MfaChallengePayload } from '../../common/auth-context';
import { EventStream } from '../events/event-stream.service';
import { AuditService } from './audit.service';
import { PasswordPolicyService } from './password-policy.service';
import { canonicalizeCidrList, ipAllowed, normalizeIp } from './cidr';
import type { AuthMethod } from './session-registry.service';

export interface SecurityPolicyPayload {
  require2fa: boolean;
  ipAllowlist: string[];
  /** The caller's address as the API sees it — what the allowlist is matched against. */
  yourIp: string | null;
  updatedAt: string | null;
  /** Server-configured password rules (PASSWORD_* env), shown read-only to admins. */
  passwordPolicy: { minLength: number; historyCount: number; breachCheck: boolean };
}

export interface SsoEnforcement {
  enabled: boolean;
  enforce: boolean;
}

/** Methods that do not go through the account's IdP. */
const NON_SSO_METHODS: ReadonlySet<string> = new Set(['password', 'otp', 'telegram', 'google']);

/**
 * Account-level security policy: require-2FA for password logins, the IP
 * allowlist, and the SSO enforcement decision at session creation.
 */
@Injectable()
export class SecurityPolicyService {
  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly jwt: JwtService,
    private readonly audit: AuditService,
    private readonly stream: EventStream,
    private readonly passwords: PasswordPolicyService,
  ) {}

  async get(auth: AuthContext): Promise<SecurityPolicyPayload> {
    this.assertAdmin(auth);
    const [row] = await this.db
      .select()
      .from(accountSecurityPolicies)
      .where(eq(accountSecurityPolicies.accountId, auth.accountId))
      .limit(1);
    return {
      require2fa: row?.require2fa ?? false,
      ipAllowlist: row?.ipAllowlist ?? [],
      yourIp: normalizeIp(auth.ip),
      updatedAt: row?.updatedAt.toISOString() ?? null,
      passwordPolicy: this.passwords.describe(),
    };
  }

  async update(
    auth: AuthContext,
    patch: { require2fa?: boolean; ipAllowlist?: string[] },
  ): Promise<SecurityPolicyPayload> {
    this.assertAdmin(auth);
    const before = await this.get(auth);
    let allowlist = before.ipAllowlist;
    if (patch.ipAllowlist) {
      const { valid, invalid } = canonicalizeCidrList(patch.ipAllowlist);
      if (invalid.length) {
        throw new BadRequestException({ code: 'invalid_cidr', message: `Not a valid IP or CIDR block: ${invalid.join(', ')}`, invalid });
      }
      // Lock-out guard: the admin saving the list must still be inside it.
      const ip = normalizeIp(auth.ip);
      if (valid.length > 0 && !ipAllowed(ip, valid)) {
        throw new BadRequestException({
          code: 'ip_allowlist_excludes_you',
          message: `This list would lock you out: your current address ${ip ?? '(unknown)'} is not in it.`,
          yourIp: ip,
        });
      }
      allowlist = valid;
    }
    const require2fa = patch.require2fa ?? before.require2fa;
    await this.db
      .insert(accountSecurityPolicies)
      .values({ accountId: auth.accountId, require2fa, ipAllowlist: allowlist, updatedByUserId: auth.userId, updatedAt: new Date() })
      .onConflictDoUpdate({
        target: accountSecurityPolicies.accountId,
        set: { require2fa, ipAllowlist: allowlist, updatedByUserId: auth.userId, updatedAt: new Date() },
      });
    await this.audit.record(auth, {
      action: 'security.policy_updated',
      targetType: 'account',
      targetId: auth.accountId,
      metadata: {
        before: { require2fa: before.require2fa, ipAllowlist: before.ipAllowlist },
        after: { require2fa, ipAllowlist: allowlist },
      },
    });
    // Open realtime connections from addresses no longer allowed disconnect.
    if (patch.ipAllowlist) await this.stream.publishAccessChange({ accountId: auth.accountId });
    return this.get(auth);
  }

  async allowlistFor(accountId: string): Promise<string[]> {
    const [row] = await this.db
      .select({ ipAllowlist: accountSecurityPolicies.ipAllowlist })
      .from(accountSecurityPolicies)
      .where(eq(accountSecurityPolicies.accountId, accountId))
      .limit(1);
    return row?.ipAllowlist ?? [];
  }

  async assertIpAllowed(accountId: string, ip: string | null | undefined): Promise<void> {
    const list = await this.allowlistFor(accountId);
    if (!ipAllowed(normalizeIp(ip), list)) throw ipNotAllowed();
  }

  async ssoEnforcement(accountIds: string[]): Promise<Map<string, SsoEnforcement>> {
    if (accountIds.length === 0) return new Map();
    const rows = await this.db
      .select({
        accountId: ssoConnections.accountId,
        enabled: ssoConnections.enabled,
        enforce: ssoConnections.enforce,
        features: accountSettings.features,
      })
      .from(ssoConnections)
      .leftJoin(accountSettings, eq(accountSettings.accountId, ssoConnections.accountId))
      .where(inArray(ssoConnections.accountId, accountIds));
    // An organisation that switched the SSO module off is never SSO-enforced (no lock-out).
    const ssoOn = (features: unknown) => (features as Record<string, unknown> | null)?.sso !== false;
    return new Map(
      rows.map((r) => {
        const enabled = r.enabled && ssoOn(r.features);
        return [r.accountId, { enabled, enforce: enabled && r.enforce }];
      }),
    );
  }

  /**
   * The policy gate every new session passes (SessionService.createSession):
   * IP allowlist, SSO enforcement (admins keep an audited OTP break-glass),
   * and require-2FA for password logins. Throws a 403 with a machine-readable
   * `code` the client can act on.
   */
  async assertSessionAllowed(input: {
    userId: string;
    accountId: string;
    role: string;
    method: AuthMethod;
    mfa: boolean;
    ip?: string | null;
  }): Promise<{ breakGlass: boolean }> {
    await this.assertIpAllowed(input.accountId, input.ip);

    let breakGlass = false;
    if (NON_SSO_METHODS.has(input.method)) {
      const sso = (await this.ssoEnforcement([input.accountId])).get(input.accountId);
      if (sso?.enforce) {
        if (input.role === 'admin' && input.method === 'otp') breakGlass = true;
        else throw ssoRequired(input.accountId);
      }
    }

    if (input.method === 'password' && !input.mfa) {
      const [policy] = await this.db
        .select({ require2fa: accountSecurityPolicies.require2fa })
        .from(accountSecurityPolicies)
        .where(eq(accountSecurityPolicies.accountId, input.accountId))
        .limit(1);
      if (policy?.require2fa) {
        const [mfa] = await this.db
          .select({ enabledAt: userMfa.enabledAt })
          .from(userMfa)
          .where(eq(userMfa.userId, input.userId))
          .limit(1);
        const purpose = mfa?.enabledAt ? 'verify' : 'setup';
        const payload: MfaChallengePayload = { sub: input.userId, typ: 'mfa', purpose, acc: input.accountId };
        const challengeToken = await this.jwt.signAsync(payload, { expiresIn: '10m' });
        throw new ForbiddenException({
          code: purpose === 'setup' ? '2fa_setup_required' : '2fa_required',
          message:
            purpose === 'setup'
              ? 'This account requires two-factor authentication. Set it up to continue.'
              : 'Enter the code from your authenticator app.',
          challengeToken,
        });
      }
    }
    return { breakGlass };
  }

  private assertAdmin(auth: AuthContext): void {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can manage security settings');
  }
}

export function ipNotAllowed(): ForbiddenException {
  return new ForbiddenException({ code: 'ip_not_allowed', message: 'Access from your network is not allowed for this account.' });
}

export function ssoRequired(accountId: string): ForbiddenException {
  return new ForbiddenException({
    code: 'sso_required',
    message: 'This account requires single sign-on. Continue with SSO.',
    accountId,
  });
}
