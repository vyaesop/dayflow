import { MiddlewareConsumer, Module, NestModule } from '@nestjs/common';
import { json } from 'express';
import { ScimAdminController, ScimAuthGuard, ScimController } from './scim.controller';
import { ScimService } from './scim.service';

/** SCIM 2.0 provisioning (Users → memberships, Groups → teams) plus token management for admins. */
@Module({
  controllers: [ScimController, ScimAdminController],
  providers: [ScimService, ScimAuthGuard],
})
export class ScimModule implements NestModule {
  configure(consumer: MiddlewareConsumer): void {
    // Okta and Entra ID send `application/scim+json`, which the default JSON parser skips.
    consumer.apply(json({ type: ['application/scim+json'], limit: '1mb' })).forRoutes(ScimController);
  }
}
