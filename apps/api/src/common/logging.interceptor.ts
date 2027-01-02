import { CallHandler, ExecutionContext, Injectable, Logger, NestInterceptor } from '@nestjs/common';
import type { Response } from 'express';
import { Observable } from 'rxjs';
import { tap } from 'rxjs/operators';
import type { AuthedRequest } from './jwt-auth.guard';
import { requestIdOf } from './request-context';

/** Probe and scrape endpoints are hit every few seconds; logging them would drown real traffic. */
export const QUIET_PATHS = new Set(['/healthz', '/readyz', '/metrics']);

/**
 * One line per request: method, path, status, duration, request id, and the
 * acting user when known. In JSON mode the request id is also a field.
 */
@Injectable()
export class LoggingInterceptor implements NestInterceptor {
  private readonly logger = new Logger('Http');

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    if (context.getType() !== 'http') return next.handle();
    const request = context.switchToHttp().getRequest<AuthedRequest>();
    const response = context.switchToHttp().getResponse<Response>();
    if (QUIET_PATHS.has(request.path)) return next.handle();

    const startedAt = Date.now();
    const requestId = requestIdOf(request);
    const suffix = (): string =>
      `${requestId ? ` req=${requestId}` : ''}${request.auth ? ` user=${request.auth.userId}` : ''}`;
    return next.handle().pipe(
      tap({
        next: () =>
          this.logger.log(`${request.method} ${request.url} ${response.statusCode} ${Date.now() - startedAt}ms${suffix()}`),
        error: (err: unknown) => {
          const status = err instanceof Error && 'getStatus' in err ? (err as { getStatus(): number }).getStatus() : 500;
          this.logger.warn(`${request.method} ${request.url} ${status} ${Date.now() - startedAt}ms${suffix()}`);
        },
      }),
    );
  }
}
