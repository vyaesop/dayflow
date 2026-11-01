import { AsyncLocalStorage } from 'node:async_hooks';
import { randomUUID } from 'node:crypto';
import type { NextFunction, Request, Response } from 'express';

export const REQUEST_ID_HEADER = 'X-Request-Id';

/**
 * Accept an upstream id (load balancer, client retry, another service) only
 * when it is short and boring — it ends up in logs and response headers, so
 * anything that could smuggle newlines or markup is replaced.
 */
const ACCEPTABLE_ID = /^[A-Za-z0-9._:-]{1,128}$/;

export function resolveRequestId(incoming: string | string[] | undefined): string {
  const value = Array.isArray(incoming) ? incoming[0] : incoming;
  return value && ACCEPTABLE_ID.test(value) ? value : randomUUID();
}

interface RequestContext {
  requestId: string;
}

const storage = new AsyncLocalStorage<RequestContext>();

/**
 * The id of the request currently executing, from anywhere in its async call
 * tree — which is how log lines written deep inside a service still carry it
 * without every method threading a parameter through.
 */
export function currentRequestId(): string | undefined {
  return storage.getStore()?.requestId;
}

/** For code holding the request object (filters, interceptors) — falls back to the normalized header. */
export function requestIdOf(request: Request): string | undefined {
  const header = request.headers[REQUEST_ID_HEADER.toLowerCase()];
  return currentRequestId() ?? (typeof header === 'string' ? header : undefined);
}

/**
 * First middleware in the chain: settles the request id, echoes it on the
 * response (so a user-reported error can be matched to its log lines), and
 * runs the rest of the request inside the async context.
 */
export function requestIdMiddleware(req: Request, res: Response, next: NextFunction): void {
  const requestId = resolveRequestId(req.headers[REQUEST_ID_HEADER.toLowerCase()]);
  req.headers[REQUEST_ID_HEADER.toLowerCase()] = requestId;
  res.setHeader(REQUEST_ID_HEADER, requestId);
  storage.run({ requestId }, next);
}
