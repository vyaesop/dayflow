import { Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { JwtModule } from '@nestjs/jwt';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { validateEnv, type Env } from './config/env';
import { hasAuthenticatedApiToken } from './common/api-token-auth';
import { HttpExceptionFilter } from './common/http-exception.filter';
import { LoggingInterceptor } from './common/logging.interceptor';
import { DbModule } from './db/db.module';
import { AccessModule } from './modules/access/access.module';
import { ActivityModule } from './modules/activity/activity.module';
import { AdminModule } from './modules/admin/admin.module';
import { AgileModule } from './modules/agile/agile.module';
import { ApprovalsModule } from './modules/approvals/approvals.module';
import { BudgetModule } from './modules/budget/budget.service';
import { ArchiveModule } from './modules/archive/archive.module';
import { AuthModule } from './modules/auth/auth.module';
import { AutomationsModule } from './modules/automations/automations.module';
import { BoardsModule } from './modules/boards/boards.module';
import { BillingModule } from './modules/billing/billing.module';
import { DocumentsModule } from './modules/documents/documents.module';
import { DashboardsModule } from './modules/dashboards/dashboards.module';
import { EventsModule } from './modules/events/events.module';
import { FilesModule } from './modules/files/files.module';
import { HealthModule } from './modules/health/health.module';
import { HomeModule } from './modules/home/home.module';
import { IdempotencyModule } from './modules/idempotency/idempotency.module';
import { ItemsModule } from './modules/items/items.module';
import { MailModule } from './modules/mail/mail.module';
import { MaintenanceModule } from './modules/maintenance/maintenance.module';
import { ScimModule } from './modules/scim/scim.module';
import { SecurityModule } from './modules/security/security.module';
import { SettingsModule } from './modules/settings/settings.module';
import { SsoModule } from './modules/sso/sso.module';
import { MembersModule } from './modules/members/members.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { QueryModule } from './modules/query/query.module';
import { PlatformModule } from './modules/platform/platform.module';
import { PacksModule } from './modules/packs/packs.module';
import { FormsModule } from './modules/forms/forms.module';
import { MapsModule } from './modules/maps/maps.module';
import { ObservabilityModule } from './modules/observability/observability.module';
import { RealtimeModule } from './modules/realtime/realtime.module';
import { RelationsModule } from './modules/relations/relations.module';
import { SearchModule } from './modules/search/search.module';
import { TeamsModule } from './modules/teams/teams.module';
import { UsersModule } from './modules/users/users.module';
import { ViewsModule } from './modules/views/views.module';
import { WorkspacesModule } from './modules/workspaces/workspaces.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true, validate: validateEnv }),
    JwtModule.registerAsync({
      global: true,
      inject: [ConfigService],
      useFactory: (config: ConfigService<Env, true>) => ({
        secret: config.get('JWT_SECRET', { infer: true }),
      }),
    }),
    ThrottlerModule.forRoot({
      throttlers: [{ limit: 120, ttl: 60_000 }],
      // The integration suite signs up dozens of users from one IP; never honoured in production.
      // Requests with a valid API token are limited per token instead (see PlatformModule).
      skipIf: (ctx) =>
        (process.env.THROTTLE_DISABLED === 'true' && process.env.NODE_ENV !== 'production') ||
        hasAuthenticatedApiToken(ctx.switchToHttp().getRequest()),
    }),
    DbModule,
    ObservabilityModule,
    EventsModule,
    IdempotencyModule,
    AccessModule,
    RelationsModule,
    RealtimeModule,
    MailModule,
    AuthModule,
    UsersModule,
    MembersModule,
    TeamsModule,
    WorkspacesModule,
    BoardsModule,
    ViewsModule,
    ActivityModule,
    AgileModule,
    ApprovalsModule,
    BudgetModule,
    ArchiveModule,
    ItemsModule,
    FilesModule,
    HomeModule,
    SearchModule,
    QueryModule,
    DashboardsModule,
    DocumentsModule,
    BillingModule,
    NotificationsModule,
    AdminModule,
    HealthModule,
    MaintenanceModule,
    SecurityModule,
    SettingsModule,
    SsoModule,
    ScimModule,
    AutomationsModule,
    PlatformModule,
    PacksModule,
    MapsModule,
    FormsModule,
  ],
  providers: [
    { provide: APP_GUARD, useClass: ThrottlerGuard },
    { provide: APP_FILTER, useClass: HttpExceptionFilter },
    { provide: APP_INTERCEPTOR, useClass: LoggingInterceptor },
  ],
})
export class AppModule {}
