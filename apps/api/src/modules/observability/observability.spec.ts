import { describe, expect, it } from 'vitest';
import type { DbPool } from '../../db/db.module';
import { scrubSentryEvent } from './error-reporter.service';
import { metricsAuthorized } from './metrics.controller';
import { MetricsService, routeLabel } from './metrics.service';

describe('routeLabel', () => {
  it('uses the matched route template, never the concrete path', () => {
    expect(routeLabel({ baseUrl: '', route: { path: '/v1/boards/:id' } })).toBe('/v1/boards/:id');
    expect(routeLabel({ baseUrl: '/api', route: { path: '/x' } })).toBe('/api/x');
  });

  it('collapses unmatched requests into one label to bound cardinality', () => {
    expect(routeLabel({ baseUrl: '' })).toBe('unmatched');
  });
});

describe('metricsAuthorized', () => {
  it('is open when no token is configured', () => {
    expect(metricsAuthorized(undefined, undefined)).toBe(true);
  });

  it('requires the exact bearer token when one is configured', () => {
    expect(metricsAuthorized('s3cret', 'Bearer s3cret')).toBe(true);
    expect(metricsAuthorized('s3cret', undefined)).toBe(false);
    expect(metricsAuthorized('s3cret', 'Bearer wrong')).toBe(false);
    expect(metricsAuthorized('s3cret', 's3cret')).toBe(false);
    expect(metricsAuthorized('s3cret', 'Bearer s3cret-and-more')).toBe(false);
  });
});

describe('MetricsService', () => {
  const pool = { totalCount: 4, idleCount: 3, waitingCount: 1 } as unknown as DbPool;

  it('exposes the latency histogram, pool gauges and process metrics', async () => {
    const metrics = new MetricsService(pool);
    metrics.observeRequest('GET', '/v1/boards/:id', 200, 0.042);
    const { contentType, body } = await metrics.render();

    expect(contentType).toContain('text/plain');
    expect(body).toContain('http_server_request_duration_seconds_bucket{le="0.05",method="GET",route="/v1/boards/:id",status_code="200"} 1');
    expect(body).toContain('db_pool_connections 4');
    expect(body).toContain('db_pool_connections_idle 3');
    expect(body).toContain('db_pool_requests_waiting 1');
    expect(body).toContain('process_cpu_user_seconds_total');
  });

  it('gives every instance its own registry', () => {
    expect(() => {
      new MetricsService(pool);
      new MetricsService(pool);
    }).not.toThrow();
  });
});

describe('scrubSentryEvent', () => {
  it('drops bodies, cookies, query strings and every credential-bearing header', () => {
    const event = scrubSentryEvent({
      request: {
        url: 'https://api.dayflow.app/v1/auth/login?token=abc',
        method: 'POST',
        data: { password: 'hunter2' },
        cookies: { session: 'x' },
        query_string: 'token=abc',
        headers: {
          authorization: 'Bearer eyJ...',
          Cookie: 'session=x',
          'x-api-token': 'k',
          'user-agent': 'Dayflow/1.0',
          'x-request-id': 'req-1',
        },
      },
      user: { id: 'u1', email: 'a@b.c', ip_address: '1.2.3.4' },
    });

    expect(event.request).toEqual({
      url: 'https://api.dayflow.app/v1/auth/login',
      method: 'POST',
      headers: { 'user-agent': 'Dayflow/1.0', 'x-request-id': 'req-1' },
    });
    expect(event.user).toEqual({ id: 'u1' });
  });

  it('leaves events without request data alone', () => {
    expect(scrubSentryEvent({ message: 'x' })).toEqual({ message: 'x' });
  });
});
