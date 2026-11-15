import { Injectable, NestMiddleware, Optional } from '@nestjs/common';
import type { NextFunction, Response } from 'express';
import type { ApiTokenRequest } from '../../../common/api-token-auth';
import { featureDisabled, SettingsService } from '../../settings/settings.service';
import { ApiTokensService } from './api-tokens.service';
import { bearerOf, looksLikeApiToken } from './token-format';

/**
 * Resolves `Authorization: Bearer dfp_…|dfa_…` before guards run: one query
 * authenticates the token and charges its rate-limit bucket, and the
 * `RateLimit-*` headers are set on the response. It never rejects by itself —
 * `JwtAuthGuard` answers 401/403/429 on guarded routes, so unguarded routes
 * behave exactly as before.
 */
@Injectable()
export class ApiTokenMiddleware implements NestMiddleware {
  constructor(
    private readonly tokens: ApiTokensService,
    @Optional() private readonly settings?: SettingsService,
  ) {}

  async use(req: ApiTokenRequest, res: Response, next: NextFunction): Promise<void> {
    const bearer = bearerOf(req.headers.authorization);
    if (!bearer || !looksLikeApiToken(bearer)) return next();
    try {
      const result = await this.tokens.authenticate(bearer, req.ip);
      if (!result) {
        req.apiToken = {};
      } else if (this.settings && !(await this.settings.isEnabled(result.auth.accountId, 'public_api'))) {
        // The organisation turned the public API off: its tokens stop working everywhere.
        return next(featureDisabled('public_api'));
      } else {
        for (const [name, value] of Object.entries(result.headers)) res.setHeader(name, value);
        req.apiToken = {
          auth: result.auth,
          rateLimited: result.allowed ? undefined : { retryAfterSec: result.retryAfterSec },
        };
      }
      next();
    } catch (err) {
      next(err);
    }
  }
}
