import { ExecutionContext, ForbiddenException, HttpException, HttpStatus, UnauthorizedException } from '@nestjs/common';
import type { Reflector } from '@nestjs/core';
import type { Request } from 'express';
import { API_SCOPE_METADATA, requiredScope, scopeSatisfied, type ScopeRule } from './api-scopes';
import type { AuthContext } from './auth-context';

/**
 * What the API-token middleware (modules/platform) resolved for a request
 * that presented `Authorization: Bearer dfp_…|dfa_…`. The middleware does
 * the database work (lookup, member status, rate-limit charge) before the
 * global IP throttler runs, so valid token traffic is limited per token
 * instead of per IP; the guard below turns this state into an AuthContext.
 */
export interface ApiTokenRequestState {
  auth?: AuthContext;
  rateLimited?: { retryAfterSec: number };
}

export interface ApiTokenRequest extends Request {
  apiToken?: ApiTokenRequestState;
}

/** True when the request carries an API token that authenticated (rate limited or not). */
export function hasAuthenticatedApiToken(request: unknown): boolean {
  return Boolean((request as ApiTokenRequest | undefined)?.apiToken?.auth);
}

/**
 * Authenticates a token request for a guarded route: valid, within its rate
 * limit, and holding the scope the route declares via `@ApiTokenScope`.
 * Routes without a declaration are closed to tokens.
 */
export function authenticateApiToken(request: ApiTokenRequest, context: ExecutionContext, reflector: Reflector): AuthContext {
  const state = request.apiToken;
  if (!state?.auth) throw new UnauthorizedException('Invalid, expired or revoked API token');
  if (state.rateLimited) {
    throw new HttpException(
      {
        statusCode: HttpStatus.TOO_MANY_REQUESTS,
        message: `Rate limit exceeded for this API token; retry in ${state.rateLimited.retryAfterSec}s`,
        error: 'Too Many Requests',
        code: 'rate_limited',
      },
      HttpStatus.TOO_MANY_REQUESTS,
    );
  }
  const rule = reflector.getAllAndOverride<ScopeRule | undefined>(API_SCOPE_METADATA, [context.getHandler(), context.getClass()]);
  if (!rule) {
    throw new ForbiddenException({
      statusCode: HttpStatus.FORBIDDEN,
      message: 'This endpoint is not available to API tokens',
      error: 'Forbidden',
      code: 'token_not_allowed',
    });
  }
  const needed = requiredScope(rule, request.method);
  if (!scopeSatisfied(state.auth.apiToken?.scopes ?? [], needed)) {
    throw new ForbiddenException({
      statusCode: HttpStatus.FORBIDDEN,
      message: `This API token lacks the "${needed}" scope`,
      error: 'Forbidden',
      code: 'insufficient_scope',
      requiredScope: needed,
    });
  }
  return { ...state.auth };
}
