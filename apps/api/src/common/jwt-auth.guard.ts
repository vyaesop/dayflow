import { CanActivate, ExecutionContext, Injectable, Optional, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';
import { SessionGate } from '../modules/security/session-gate.service';
import { AccessTokenPayload, AuthContext, parseClientId } from './auth-context';

export interface AuthedRequest extends Request {
  auth: AuthContext;
}

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly jwt: JwtService,
    // Session revocation, membership status, current role and IP allowlist (global SecurityModule).
    @Optional() private readonly gate?: SessionGate,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthedRequest>();
    const header = request.headers.authorization;
    if (!header?.startsWith('Bearer ')) {
      throw new UnauthorizedException('Missing bearer token');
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
    await this.gate?.check(request);
    return true;
  }
}
