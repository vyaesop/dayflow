import { MiddlewareConsumer, Module, NestModule, RequestMethod } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { DeprecationInterceptor } from '../../common/deprecation';
import { BoardsModule } from '../boards/boards.module';
import { FilesModule } from '../files/files.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { ViewsModule } from '../views/views.module';
import { ApiTokenMiddleware } from './api-tokens/api-token.middleware';
import { ApiTokensController } from './api-tokens/api-tokens.controller';
import { ApiTokensService } from './api-tokens/api-tokens.service';
import { BoardExportsController } from './exports/exports.controller';
import { XlsxExportService } from './exports/xlsx-export.service';
import { ImportsController } from './imports/imports.controller';
import { ImportsService } from './imports/imports.service';
import { WebhooksController } from './webhooks/webhooks.controller';
import { WebhooksService } from './webhooks/webhooks.service';

/**
 * Developer platform: API tokens + per-token rate limits, the public
 * OpenAPI document and deprecation headers, webhooks, and board
 * import/export. See docs/api/platform.md.
 */
@Module({
  imports: [NotificationsModule, BoardsModule, ViewsModule, FilesModule],
  controllers: [ApiTokensController, WebhooksController, ImportsController, BoardExportsController],
  providers: [
    ApiTokensService,
    WebhooksService,
    ImportsService,
    XlsxExportService,
    { provide: APP_INTERCEPTOR, useClass: DeprecationInterceptor },
  ],
})
export class PlatformModule implements NestModule {
  configure(consumer: MiddlewareConsumer): void {
    consumer.apply(ApiTokenMiddleware).forRoutes({ path: '*', method: RequestMethod.ALL });
  }
}
