import { Module, OnModuleInit } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { JobsService } from '../events/jobs.service';
import { OidcService } from './oidc.service';
import { SsoConfigService } from './sso-config.service';
import { SsoAdminController, SsoLoginController } from './sso.controller';
import { SsoLoginService } from './sso-login.service';

/** Per-account SSO (OIDC + SAML 2.0), domain verification and the login hand-off. */
@Module({
  imports: [AuthModule],
  controllers: [SsoLoginController, SsoAdminController],
  providers: [OidcService, SsoConfigService, SsoLoginService],
  exports: [SsoConfigService],
})
export class SsoModule implements OnModuleInit {
  constructor(
    private readonly jobs: JobsService,
    private readonly login: SsoLoginService,
  ) {}

  onModuleInit(): void {
    this.jobs.register('sso.purge_states', async () => void (await this.login.purgeExpired()), { maxAttempts: 3, backoffMs: 60_000 });
    this.jobs.schedule('sso.purge_states', { dailyAtUtc: '05:00' });
  }
}
