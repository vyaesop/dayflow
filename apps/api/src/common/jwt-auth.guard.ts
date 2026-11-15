import { CanActivate, ExecutionContext, Injectable, Optional, UnauthorizedException } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';
import { bindRequestAccount } from '../db/tenant-scope';
import { SessionGate } from '../modules/security/session-gate.service';
import { authenticateApiToken, type ApiTokenRequest } from './api-token-auth';
import { AccessTokenPayload, AuthContext, parseClientId } from './auth-context';

export interface AuthedRequest extends Request {
  auth: AuthContext;
}

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly jwt: JwtService,
    private readonly reflector: Reflector,
    // Session revocation, membership status, current role and IP allowlist (global SecurityModule).
    @Optional() private readonly gate?: SessionGate,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthedRequest>();
    const header = request.headers.authorization;
    if (!header?.startsWith('Bearer ')) {
      throw new UnauthorizedException('Missing bearer token');
    }
    // API tokens (dfp_/dfa_): resolved by the platform middleware, scope-checked here.
    if (/^Bearer df[pa]_/.test(header)) {
      request.auth = {
        ...authenticateApiToken(request as ApiTokenRequest, context, this.reflector),
        clientId: parseClientId(request.headers['x-client-id']),
        actorType: 'token',
      };
      bindRequestAccount(request.auth.accountId);
      // Tokens obey the same membership status, current role and IP allowlist as sessions.
      await this.gate?.check(request);
      return true;
    }
    try {
      const payload = await this.jwt.verifyAsync<AccessTokenPayload>(header.slice(7));
      if (payload.typ !== 'access') throw new Error('wrong token type');
      request.auth = {
        userId: payload.sub,
        accountId: payload.acc,
        role: payload.role,
        clientId: parseClientId(request.headers['x-client-id']),
        sessionId: payload.sid,
        actorType: 'user',
      };
    } catch {
      throw new UnauthorizedException('Invalid or expired token');
    }
    // Row-level security: from here on this request sees only its account's rows.
    bindRequestAccount(request.auth.accountId);
    await this.gate?.check(request);
    return true;
  }
}
