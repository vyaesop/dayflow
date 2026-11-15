import { CallHandler, ExecutionContext, Injectable, NestInterceptor, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Observable } from 'rxjs';
import { bypassRequest } from './tenant-scope';

const RLS_BYPASS = 'dayflow:rls-bypass';

/**
 * Marks a route whose work must cross or precede accounts (sign-in, OTP,
 * SSO callbacks, invitation pages, capability-URL downloads): its handler
 * runs with row-level security bypassed. The route must do its own tenant
 * checks — exactly as every route did before RLS. `reason` is a stable
 * dotted name counted in `db_rls_bypass_total`; every use is listed in
 * docs/security/tenant-isolation.md. Prefer `withRlsBypass` around the one
 * query that needs it when the rest of the route is tenant-scoped.
 */
export const RlsBypass = (reason: string) => SetMetadata(RLS_BYPASS, reason);

@Injectable()
export class RlsBypassInterceptor implements NestInterceptor {
  constructor(private readonly reflector: Reflector) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const reason = this.reflector.getAllAndOverride<string | undefined>(RLS_BYPASS, [context.getHandler(), context.getClass()]);
    if (reason) bypassRequest(reason);
    return next.handle();
  }
}
