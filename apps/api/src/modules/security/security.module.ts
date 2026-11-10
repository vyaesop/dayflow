import { Global, Inject, Module, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { HttpAdapterHost } from '@nestjs/core';
import { Logger } from '@nestjs/common';
import type { Env } from '../../config/env';
import { JobsService } from '../events/jobs.service';
import { AuditService } from './audit.service';
import { CryptoBox } from './crypto-box';
import { MemberProvisioningService } from './member-provisioning.service';
import { MfaService } from './mfa.service';
import { PasswordPolicyService } from './password-policy.service';
import { SecurityController } from './security.controller';
import { SecurityPolicyService } from './security-policy.service';
import { SessionGate } from './session-gate.service';
import { SessionRegistry } from './session-registry.service';

const DAY_MS = 24 * 60 * 60 * 1000;

/** `TRUST_PROXY` → Express `trust proxy` value. */
export function parseTrustProxy(raw: string | undefined): boolean | number | string | undefined {
  if (raw === undefined) return undefined;
  const v = raw.trim();
  if (v === 'true') return true;
  if (v === 'false') return false;
  if (/^\d+$/.test(v)) return Number(v);
  return v;
}

/**
 * Identity & security core, global so the auth guard and any write path can
 * reach the audit log, session registry and policy checks: audit log (+
 * retention job), login sessions and the per-request SessionGate, account
 * security policy (require-2FA, IP allowlist), TOTP 2FA, password policy and
 * the at-rest CryptoBox. SSO and SCIM live in their own modules on top.
 */
@Global()
@Module({
  controllers: [SecurityController],
  providers: [
    AuditService,
    CryptoBox,
    MemberProvisioningService,
    MfaService,
    PasswordPolicyService,
    SecurityPolicyService,
    SessionGate,
    SessionRegistry,
  ],
  exports: [AuditService, CryptoBox, MemberProvisioningService, MfaService, PasswordPolicyService, SecurityPolicyService, SessionGate, SessionRegistry],
})
export class SecurityModule implements OnModuleInit {
  constructor(
    @Inject(ConfigService) private readonly config: ConfigService<Env, true>,
    private readonly adapterHost: HttpAdapterHost,
    private readonly jobs: JobsService,
    private readonly sessions: SessionRegistry,
  ) {}

  onModuleInit(): void {
    // `trust proxy` is read per request, so setting it here (after routes are
    // registered) still applies to every request.
    const trust = parseTrustProxy(this.config.get('TRUST_PROXY', { infer: true }));
    const instance = this.adapterHost.httpAdapter?.getInstance?.() as { set?: (k: string, v: unknown) => void } | undefined;
    if (trust !== undefined && instance?.set) instance.set('trust proxy', trust);

    this.jobs.register(
      'security.purge_sessions',
      async () => {
        const n = await this.sessions.purgeStale(new Date(Date.now() - 30 * DAY_MS));
        new Logger('SecurityModule').log(`Purged ${n} stale sessions`);
      },
      { maxAttempts: 3, backoffMs: 60_000 },
    );
    this.jobs.schedule('security.purge_sessions', { dailyAtUtc: '04:55' });
  }
}
