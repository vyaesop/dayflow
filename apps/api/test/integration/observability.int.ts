import { randomUUID } from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { apiUrl, expectStatus, request, signup, type Session } from './client';
import { spawnApi, type SpawnedApi } from './spawn-api';

describe('request ids', () => {
  it('generates one when the caller sends none', async () => {
    const res = await request('GET', '/healthz');
    expect(res.headers.get('x-request-id')).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('propagates a caller-supplied id and replaces an unsafe one', async () => {
    const echoed = await request('GET', '/healthz', { headers: { 'X-Request-Id': 'it-trace-1' } });
    expect(echoed.headers.get('x-request-id')).toBe('it-trace-1');

    const unsafe = await request('GET', '/healthz', { headers: { 'X-Request-Id': 'a b<c>' } });
    expect(unsafe.headers.get('x-request-id')).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('is included in error bodies so a reported error can be traced', async () => {
    const unauthenticated = await request('GET', '/v1/workspaces', { headers: { 'X-Request-Id': 'it-trace-401' } });
    expect(unauthenticated.status).toBe(401);
    expect(unauthenticated.body).toMatchObject({ statusCode: 401, requestId: 'it-trace-401' });

    const alice = await signup();
    const missing = await alice.call('GET', `/v1/boards/${randomUUID()}`);
    expect(missing.status).toBe(404);
    expect(missing.body.requestId).toBe(missing.headers.get('x-request-id'));
  });
});

describe('probes', () => {
  it('/healthz is liveness only, /readyz proves the database answers', async () => {
    expect(expectStatus(await request('GET', '/healthz'), 200).body.ok).toBe(true);
    expect(expectStatus(await request('GET', '/readyz'), 200).body).toEqual({ ok: true, checks: { database: 'ok' } });
  });

  it('live outside the /v1 prefix', async () => {
    expect((await request('GET', '/v1/readyz')).status).toBe(404);
    expect((await request('GET', '/v1/metrics')).status).toBe(404);
  });
});

describe('/metrics without a token', () => {
  it('exposes latency by route template, pool and process metrics', async () => {
    const alice = await signup();
    expectStatus(await alice.call('GET', `/v1/boards/${randomUUID()}`), 404);
    const res = await fetch(`${apiUrl()}/metrics`);
    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toContain('text/plain');
    const body = await res.text();
    expect(body).toMatch(/http_server_request_duration_seconds_count\{method="GET",route="\/v1\/boards\/:id",status_code="404"\} \d+/);
    expect(body).toMatch(/http_server_request_duration_seconds_count\{method="POST",route="\/v1\/auth\/signup\/complete",status_code="201"\}/);
    expect(body).toMatch(/^db_pool_connections \d+/m);
    expect(body).toContain('process_resident_memory_bytes');
    // Concrete ids never become label values.
    expect(body).not.toMatch(/route="[^"]*[0-9a-f]{8}-[0-9a-f]{4}/);
  });
});

describe('an API configured with METRICS_TOKEN, JSON logs and a drain delay', () => {
  let api: SpawnedApi;
  let alice: Session;

  beforeAll(async () => {
    api = await spawnApi({ METRICS_TOKEN: 'scrape-me', LOG_FORMAT: 'json', SHUTDOWN_DRAIN_DELAY_MS: '1500' });
    alice = await signup();
  });
  afterAll(async () => {
    await api?.stop('SIGKILL');
  });

  it('requires the bearer token for /metrics', async () => {
    const anonymous = await fetch(`${api.url}/metrics`);
    expect(anonymous.status).toBe(401);
    expect(((await anonymous.json()) as { requestId: string }).requestId).toBe(anonymous.headers.get('x-request-id'));
    expect((await fetch(`${api.url}/metrics`, { headers: { authorization: 'Bearer nope' } })).status).toBe(401);

    const ok = await fetch(`${api.url}/metrics`, { headers: { authorization: 'Bearer scrape-me' } });
    expect(ok.status).toBe(200);
    expect(await ok.text()).toContain('http_server_request_duration_seconds');
  });

  it('writes JSON log lines stamped with the request id', async () => {
    await fetch(`${api.url}/v1/workspaces`, {
      headers: { authorization: `Bearer ${alice.accessToken}`, 'X-Request-Id': 'json-log-1' },
    });
    await new Promise((r) => setTimeout(r, 200));
    const lines = api
      .output()
      .split('\n')
      .filter((l) => l.startsWith('{'))
      .map((l) => JSON.parse(l) as Record<string, unknown>);
    expect(lines.length).toBeGreaterThan(0);
    const access = lines.find((l) => l.requestId === 'json-log-1');
    expect(access).toMatchObject({ level: 'info', context: 'Http' });
    expect(String(access!.msg)).toContain('GET /v1/workspaces 200');
  });

  // Windows cannot deliver SIGTERM to a child (kill() terminates it outright),
  // so the graceful path is exercised on POSIX hosts — CI runs it.
  it.skipIf(process.platform === 'win32')('drains on SIGTERM: readiness fails first, then the pool closes', async () => {
    const exited = new Promise<void>((r) => api.child.once('exit', () => r()));
    api.child.kill('SIGTERM');

    // During the drain delay the listener is still up and serving.
    await new Promise((r) => setTimeout(r, 400));
    const ready = await fetch(`${api.url}/readyz`);
    expect(ready.status).toBe(503);
    expect(((await ready.json()) as { message: string }).message).toBe('Shutting down');
    expect((await fetch(`${api.url}/healthz`)).status).toBe(200);

    await exited;
    expect(api.output()).toContain('readiness is now failing');
    expect(api.output()).toContain('Database pool closed');
    expect(api.output()).not.toContain('forcing exit');
  });
});
