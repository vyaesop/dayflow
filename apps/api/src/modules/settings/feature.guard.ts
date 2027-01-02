import { applyDecorators, CanActivate, ExecutionContext, Injectable, Optional, SetMetadata, UseGuards } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { ApiExtension } from '@nestjs/swagger';
import { JwtAuthGuard, type AuthedRequest } from '../../common/jwt-auth.guard';
import { SessionGate } from '../security/session-gate.service';
import type { Feature } from './settings.schema';
import { SettingsService } from './settings.service';

export const FEATURE_METADATA = 'dayflow:requiresFeature';

/**
 * Turns a handler (or every handler of a controller) off when the caller's
 * organisation disabled `feature`: 403 `{ code: 'feature_disabled', feature }`.
 *
 * The guard authenticates the request itself when no earlier guard has, so
 * it works whatever order it lands in next to `@UseGuards(JwtAuthGuard)`.
 */
export function RequiresFeature(feature: Feature) {
  return applyDecorators(SetMetadata(FEATURE_METADATA, feature), ApiExtension('x-dayflow-feature', feature), UseGuards(FeatureGuard));
}

@Injectable()
export class FeatureGuard implements CanActivate {
  private readonly auth: JwtAuthGuard;

  constructor(
    private readonly reflector: Reflector,
    private readonly settings: SettingsService,
    jwt: JwtService,
    @Optional() gate?: SessionGate,
  ) {
    this.auth = new JwtAuthGuard(jwt, reflector, gate);
  }

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const feature = this.reflector.getAllAndOverride<Feature | undefined>(FEATURE_METADATA, [context.getHandler(), context.getClass()]);
    if (!feature) return true;
    const request = context.switchToHttp().getRequest<AuthedRequest>();
    if (!request.auth) await this.auth.canActivate(context);
    await this.settings.assertEnabled(request.auth.accountId, feature);
    return true;
  }
}
