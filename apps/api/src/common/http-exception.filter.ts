import { ArgumentsHost, Catch, ExceptionFilter, HttpException, HttpStatus, Logger, Optional } from '@nestjs/common';
import type { Request, Response } from 'express';
import { ErrorReporter } from '../modules/observability/error-reporter.service';
import { routeLabel } from '../modules/observability/metrics.service';
import type { AuthedRequest } from './jwt-auth.guard';
import { QUIET_PATHS } from './logging.interceptor';
import { requestIdOf } from './request-context';

/**
 * Normalizes every error to `{ statusCode, message, error, requestId }` and
 * guarantees unexpected failures are logged with their stack but never leak
 * internals to the client. The request id lets a user-reported error be
 * matched to its log lines (and Sentry event) without exposing anything else.
 *
 * 5xx errors go to the ErrorReporter (Sentry when configured) with only the
 * route template, method, status, request id and user id — never the body,
 * query string or headers.
 */
@Catch()
export class HttpExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger('Http');

  constructor(@Optional() private readonly reporter?: ErrorReporter) {}

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();
    const requestId = requestIdOf(request);
    const tag = requestId ? ` req=${requestId}` : '';

    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const body = exception.getResponse();
      // A probe answering 503 (draining, database down) is the probe working,
      // not a bug — it must not flood the error log or Sentry every few seconds.
      if (status >= 500 && !QUIET_PATHS.has(request.path)) {
        this.logger.error(`${request.method} ${request.url} -> ${status}${tag}`, exception.stack);
        this.report(exception, request, status, requestId);
      }
      const shaped = typeof body === 'string' ? { statusCode: status, message: body } : body;
      response.status(status).json({ ...shaped, requestId });
      return;
    }

    const stack = exception instanceof Error ? exception.stack : String(exception);
    this.logger.error(`${request.method} ${request.url} -> unhandled${tag}`, stack);
    this.report(exception, request, HttpStatus.INTERNAL_SERVER_ERROR, requestId);
    response.status(HttpStatus.INTERNAL_SERVER_ERROR).json({
      statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
      message: 'Something went wrong on our side. Please try again.',
      error: 'Internal Server Error',
      requestId,
    });
  }

  private report(exception: unknown, request: Request, status: number, requestId: string | undefined): void {
    this.reporter?.capture(exception, {
      requestId,
      method: request.method,
      route: routeLabel(request),
      status,
      userId: (request as Partial<AuthedRequest>).auth?.userId,
    });
  }
}
