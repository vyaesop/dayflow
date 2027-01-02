import { Injectable, Logger, OnApplicationShutdown } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type * as SentryNode from '@sentry/node';
import type { Event } from '@sentry/node';
import type { Env } from '../../config/env';

export interface ErrorContext {
  requestId?: string;
  method?: string;
  /** The route template (`/v1/boards/:id`), never the concrete URL — ids and query strings stay out. */
  route?: string;
  status?: number;
  userId?: string;
}

/** Request fields that may carry credentials or user content; never forwarded. */
const SAFE_HEADERS = new Set(['user-agent', 'content-type', 'content-length', 'x-request-id']);

/**
 * Last line of defence before an event leaves the process: whatever an
 * integration or a future caller attached, request bodies, cookies, query
 * strings and every header outside a small allowlist (so `authorization`,
 * `cookie` and any `x-*-token`) are dropped.
 */
export function scrubSentryEvent<T extends Event>(event: T): T {
  if (event.request) {
    delete event.request.data;
    delete event.request.cookies;
    delete event.request.query_string;
    delete event.request.env;
    if (event.request.url) event.request.url = event.request.url.split('?')[0];
    if (event.request.headers) {
      event.request.headers = Object.fromEntries(
        Object.entries(event.request.headers).filter(([name]) => SAFE_HEADERS.has(name.toLowerCase())),
      );
    }
  }
  if (event.user) event.user = event.user.id ? { id: event.user.id } : undefined;
  return event;
}

/**
 * Optional Sentry capture for server errors. With SENTRY_DSN unset the SDK is
 * never even required, so deployments without Sentry pay nothing.
 *
 * The SDK runs with no default integrations: no automatic HTTP/Express
 * instrumentation means nothing collects request bodies or headers behind our
 * back — events carry only what {@link capture} attaches explicitly (route
 * template, method, status, request id, user id).
 */
@Injectable()
export class ErrorReporter implements OnApplicationShutdown {
  private readonly logger = new Logger('ErrorReporter');
  private sentry: typeof SentryNode | null = null;

  constructor(config: ConfigService<Env, true>) {
    const dsn = config.get('SENTRY_DSN', { infer: true });
    if (!dsn) return;
    try {
      // eslint-disable-next-line @typescript-eslint/no-require-imports
      const sentry = require('@sentry/node') as typeof SentryNode;
      sentry.init({
        dsn,
        environment: config.get('SENTRY_ENVIRONMENT', { infer: true }) ?? config.get('NODE_ENV', { infer: true }),
        release: process.env.APP_VERSION || undefined,
        defaultIntegrations: false,
        enableRuntimeChannelInjection: false,
        tracesSampleRate: 0,
        dataCollection: {
          userInfo: false,
          cookies: false,
          httpHeaders: false,
          httpBodies: [],
          urlQueryParams: false,
        },
        beforeSend: (event) => scrubSentryEvent(event),
        beforeBreadcrumb: () => null,
      });
      this.sentry = sentry;
      this.logger.log('Sentry error capture enabled');
    } catch (err) {
      // Error reporting must never stop the API from booting.
      this.logger.warn(`Sentry could not be initialised: ${String(err)}`);
    }
  }

  get enabled(): boolean {
    return this.sentry !== null;
  }

  capture(error: unknown, context: ErrorContext = {}): void {
    const sentry = this.sentry;
    if (!sentry) return;
    try {
      sentry.withScope((scope) => {
        if (context.requestId) scope.setTag('request_id', context.requestId);
        if (context.route) scope.setTag('route', context.route);
        if (context.method) scope.setTag('method', context.method);
        if (context.status) scope.setTag('status_code', String(context.status));
        if (context.userId) scope.setUser({ id: context.userId });
        sentry.captureException(error);
      });
    } catch (err) {
      this.logger.warn(`Sentry capture failed: ${String(err)}`);
    }
  }

  /** Flush queued events so the last errors before a deploy are not lost. */
  async onApplicationShutdown(): Promise<void> {
    await this.sentry?.close(2_000).catch(() => false);
  }
}
