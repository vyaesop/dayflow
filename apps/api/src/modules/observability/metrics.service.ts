import { Inject, Injectable } from '@nestjs/common';
import type { NextFunction, Request, Response } from 'express';
import { collectDefaultMetrics, Gauge, Histogram, Registry } from 'prom-client';
import { DB_POOL, type DbPool } from '../../db/db.module';
import { rlsBypassCounts } from '../../db/tenant-scope';

/**
 * The route *template* a request matched (`/v1/boards/:id`), never the raw
 * path: raw paths carry ids, and one label value per id would grow the
 * metric without bound. Requests no route matched share one label.
 */
export function routeLabel(req: Pick<Request, 'baseUrl'> & { route?: { path?: unknown } }): string {
  const path = req.route?.path;
  if (typeof path !== 'string') return 'unmatched';
  return `${req.baseUrl ?? ''}${path}` || '/';
}

/**
 * Prometheus metrics for this process. Each instance owns its registry
 * (rather than prom-client's global one) so a second Nest app in the same
 * process — tests, serverless re-inits — never trips "metric already
 * registered".
 */
@Injectable()
export class MetricsService {
  readonly registry = new Registry();
  private readonly httpDuration: Histogram<'method' | 'route' | 'status_code'>;

  constructor(@Inject(DB_POOL) pool: DbPool) {
    collectDefaultMetrics({ register: this.registry });

    this.httpDuration = new Histogram({
      name: 'http_server_request_duration_seconds',
      help: 'HTTP request latency by route template and status code',
      labelNames: ['method', 'route', 'status_code'],
      buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10],
      registers: [this.registry],
    });

    // Sampled at scrape time straight from the pool, so they are never stale.
    const poolGauge = (name: string, help: string, read: () => number) =>
      new Gauge({
        name,
        help,
        registers: [this.registry],
        collect() {
          this.set(read());
        },
      });
    poolGauge('db_pool_connections', 'Open connections in the database pool', () => pool.totalCount);
    poolGauge('db_pool_connections_idle', 'Idle connections in the database pool', () => pool.idleCount);
    poolGauge('db_pool_requests_waiting', 'Queries waiting for a free pool connection', () => pool.waitingCount);
    // Every entry into a row-level-security bypass, by its named reason (audit trail for DB_RLS=enforce).
    new Gauge({
      name: 'db_rls_bypass_total',
      help: 'Row-level security bypass entries since start, by reason',
      labelNames: ['reason'],
      registers: [this.registry],
      collect() {
        for (const [reason, n] of rlsBypassCounts()) this.set({ reason }, n);
      },
    });
  }

  observeRequest(method: string, route: string, statusCode: number, seconds: number): void {
    this.httpDuration.observe({ method, route, status_code: String(statusCode) }, seconds);
  }

  /**
   * Express middleware timing every request to `finish`. It runs outside
   * Nest's interceptor chain on purpose, so 404s, guard rejections and
   * filter-shaped errors are all measured with the status actually sent.
   */
  middleware(): (req: Request, res: Response, next: NextFunction) => void {
    return (req, res, next) => {
      const startedAt = process.hrtime.bigint();
      res.once('finish', () => {
        const seconds = Number(process.hrtime.bigint() - startedAt) / 1e9;
        this.observeRequest(req.method, routeLabel(req), res.statusCode, seconds);
      });
      next();
    };
  }

  async render(): Promise<{ contentType: string; body: string }> {
    return { contentType: this.registry.contentType, body: await this.registry.metrics() };
  }
}
