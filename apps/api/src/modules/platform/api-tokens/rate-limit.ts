/**
 * Per-token rate limiting with a token bucket: capacity `burst`, refilled at
 * `perMinute / 60` tokens per second, one token per request (no complexity
 * weighting). The bucket state lives on the `api_tokens` row and is charged
 * atomically by the authentication query; this module holds the pure
 * arithmetic and the response headers.
 *
 * Headers follow the IETF RateLimit header fields draft:
 *   RateLimit-Limit      bucket capacity (the burst)
 *   RateLimit-Remaining  whole requests left right now
 *   RateLimit-Reset      seconds until the bucket is full again
 *   RateLimit-Policy     "<perMinute>;w=60;burst=<burst>"
 *   Retry-After          (429 only) seconds until one request is allowed
 */
export interface RateLimitPolicy {
  perMinute: number;
  burst: number;
}

/** Per-token overrides may only lower the platform defaults. */
export function effectivePolicy(
  defaults: RateLimitPolicy,
  overrides: { perMinute?: number | null; burst?: number | null },
): RateLimitPolicy {
  const pick = (base: number, override?: number | null) =>
    typeof override === 'number' && override > 0 ? Math.min(base, override) : base;
  return { perMinute: pick(defaults.perMinute, overrides.perMinute), burst: pick(defaults.burst, overrides.burst) };
}

/** Bucket level after `elapsedMs` of refill (pure mirror of the SQL, for tests and docs). */
export function refill(policy: RateLimitPolicy, tokens: number | null, elapsedMs: number): number {
  const start = tokens ?? policy.burst;
  return Math.min(policy.burst, start + (Math.max(0, elapsedMs) / 1000) * (policy.perMinute / 60));
}

/** Charges one request against a bucket at level `available`. */
export function charge(available: number): { allowed: boolean; remaining: number } {
  return available >= 1 ? { allowed: true, remaining: available - 1 } : { allowed: false, remaining: available };
}

export function rateLimitHeaders(policy: RateLimitPolicy, remaining: number, allowed: boolean): Record<string, string> {
  const perSecond = policy.perMinute / 60;
  const headers: Record<string, string> = {
    'RateLimit-Limit': String(policy.burst),
    'RateLimit-Remaining': String(Math.max(0, Math.floor(remaining))),
    'RateLimit-Reset': String(Math.max(0, Math.ceil((policy.burst - remaining) / perSecond))),
    'RateLimit-Policy': `${policy.perMinute};w=60;burst=${policy.burst}`,
  };
  if (!allowed) headers['Retry-After'] = String(Math.max(1, Math.ceil((1 - remaining) / perSecond)));
  return headers;
}
