import type { NextFunction, Request, Response } from 'express';
import { describe, expect, it } from 'vitest';
import { createAppLogger, JsonLogger } from './app-logger';
import { currentRequestId, requestIdMiddleware, resolveRequestId } from './request-context';

function runMiddleware(headers: Record<string, string | undefined>): Promise<{ id: string | undefined; responseHeader: string | undefined }> {
  const req = { headers: { ...headers } } as unknown as Request;
  const set: Record<string, string> = {};
  const res = { setHeader: (k: string, v: string) => (set[k] = v) } as unknown as Response;
  return new Promise((resolve) => {
    const next: NextFunction = () => {
      // Async hop: the context must survive into later ticks of the same request.
      setImmediate(() => resolve({ id: currentRequestId(), responseHeader: set['X-Request-Id'] }));
    };
    requestIdMiddleware(req, res, next);
  });
}

describe('request ids', () => {
  it('keeps a well-formed upstream id', () => {
    expect(resolveRequestId('abc-123_DEF.4:5')).toBe('abc-123_DEF.4:5');
    expect(resolveRequestId(['first', 'second'])).toBe('first');
  });

  it('replaces missing, oversized or unsafe ids with a fresh uuid', () => {
    const uuid = /^[0-9a-f-]{36}$/;
    expect(resolveRequestId(undefined)).toMatch(uuid);
    expect(resolveRequestId('')).toMatch(uuid);
    expect(resolveRequestId('x'.repeat(129))).toMatch(uuid);
    expect(resolveRequestId('evil\r\nSet-Cookie: a=b')).toMatch(uuid);
    expect(resolveRequestId('<script>')).toMatch(uuid);
  });

  it('echoes the id on the response and exposes it to the async call tree', async () => {
    const { id, responseHeader } = await runMiddleware({ 'x-request-id': 'trace-42' });
    expect(id).toBe('trace-42');
    expect(responseHeader).toBe('trace-42');
  });

  it('generates an id when none is sent, and none leaks outside a request', async () => {
    const { id, responseHeader } = await runMiddleware({});
    expect(id).toMatch(/^[0-9a-f-]{36}$/);
    expect(responseHeader).toBe(id);
    expect(currentRequestId()).toBeUndefined();
  });
});

describe('JsonLogger', () => {
  function capture(): { logger: JsonLogger; lines: Array<Record<string, unknown>> } {
    const lines: Array<Record<string, unknown>> = [];
    return { logger: new JsonLogger((line) => lines.push(JSON.parse(line))), lines };
  }

  it('writes one JSON object per call with level, message and context', () => {
    const { logger, lines } = capture();
    logger.log('Dayflow API ready', 'Bootstrap');
    expect(lines[0]).toMatchObject({ level: 'info', msg: 'Dayflow API ready', context: 'Bootstrap' });
    expect(typeof lines[0].time).toBe('string');
  });

  it('follows Nest’s (message, stack, context) convention for errors', () => {
    const { logger, lines } = capture();
    logger.error('GET /v1/x -> unhandled', 'Error: boom\n    at x', 'Http');
    expect(lines[0]).toMatchObject({ level: 'error', msg: 'GET /v1/x -> unhandled', stack: 'Error: boom\n    at x', context: 'Http' });
    logger.error('no stack', undefined, 'Http');
    expect(lines[1]).toMatchObject({ msg: 'no stack', context: 'Http' });
    expect(lines[1].stack).toBeUndefined();
  });

  it('serializes Error and object messages', () => {
    const { logger, lines } = capture();
    logger.warn(new Error('bad thing'), 'Svc');
    expect(lines[0]).toMatchObject({ level: 'warn', msg: 'bad thing', context: 'Svc' });
    logger.log({ jobs: 3 }, 'Worker');
    expect(lines[1]).toMatchObject({ msg: '', data: { jobs: 3 }, context: 'Worker' });
  });

  it('stamps the current request id', async () => {
    const { logger, lines } = capture();
    const req = { headers: { 'x-request-id': 'req-7' } } as unknown as Request;
    const res = { setHeader: () => undefined } as unknown as Response;
    await new Promise<void>((resolve) =>
      requestIdMiddleware(req, res, () => {
        logger.log('inside', 'Svc');
        resolve();
      }),
    );
    logger.log('outside', 'Svc');
    expect(lines[0].requestId).toBe('req-7');
    expect(lines[1].requestId).toBeUndefined();
  });

  it('honours log level filtering', () => {
    const { logger, lines } = capture();
    logger.setLogLevels(['error']);
    logger.log('hidden');
    logger.error('shown');
    expect(lines.map((l) => l.msg)).toEqual(['shown']);
  });
});

describe('createAppLogger', () => {
  it('logs JSON in production and text elsewhere, unless LOG_FORMAT says otherwise', () => {
    expect(createAppLogger({ NODE_ENV: 'production' })).toBeInstanceOf(JsonLogger);
    expect(createAppLogger({ NODE_ENV: 'development' })).not.toBeInstanceOf(JsonLogger);
    expect(createAppLogger({ NODE_ENV: 'development', LOG_FORMAT: 'json' })).toBeInstanceOf(JsonLogger);
    expect(createAppLogger({ NODE_ENV: 'production', LOG_FORMAT: 'text' })).not.toBeInstanceOf(JsonLogger);
  });
});
