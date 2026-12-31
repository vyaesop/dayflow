import { Module, OnModuleInit } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { JobsService } from '../events/jobs.service';
import { OidcService } from './oidc.service';
import { SsoConfigService } from './sso-config.service';
import { SsoAdminController, SsoLoginController } from './sso.controller';
import { SsoLoginService } from './sso-login.service';
import { TelegramLoginController } from './telegram.controller';
import { TelegramLoginService } from './telegram-login.service';

/** Per-account SSO (OIDC + SAML 2.0), domain verification and the login hand-off; plus Telegram login, which shares the OIDC client. */
@Module({
  imports: [AuthModule],
  controllers: [SsoLoginController, SsoAdminController, TelegramLoginController],
  providers: [OidcService, SsoConfigService, SsoLoginService, TelegramLoginService],
  exports: [SsoConfigService],
})
export class SsoModule implements OnModuleInit {
  constructor(
    private readonly jobs: JobsService,
    private readonly login: SsoLoginService,
    private readonly telegram: TelegramLoginService,
  ) {}

  onModuleInit(): void {
    this.jobs.register('sso.purge_states', async () => void (await this.login.purgeExpired()), { maxAttempts: 3, backoffMs: 60_000 });
    this.jobs.schedule('sso.purge_states', { dailyAtUtc: '05:00' });
    this.jobs.register('telegram.purge_logins', async () => void (await this.telegram.purgeExpired()), { maxAttempts: 3, backoffMs: 60_000 });
    this.jobs.schedule('telegram.purge_logins', { dailyAtUtc: '05:05' });
  }
}
