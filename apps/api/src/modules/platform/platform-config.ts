import { z } from 'zod';

const int = (min: number, max: number, fallback: number) =>
  z.preprocess(
    (v) => (typeof v === 'string' && v.trim() === '' ? undefined : v),
    z.coerce.number().int().min(min).max(max).default(fallback),
  );
const flag = z
  .string()
  .optional()
  .transform((v) => v === 'true');

/**
 * Settings of the developer platform (tokens, webhooks, import/export).
 * Parsed from the process environment on its own so the platform module owns
 * its knobs; every one has a production-safe default.
 */
const schema = z.object({
  NODE_ENV: z.string().default('development'),
  /** Sustained per-token request rate. */
  API_RATE_LIMIT_PER_MINUTE: int(1, 100_000, 300),
  /** Token-bucket capacity: how many requests a token may make in a burst. */
  API_RATE_LIMIT_BURST: int(1, 100_000, 60),
  /** Consecutive failed delivery attempts before a webhook is disabled. */
  WEBHOOK_MAX_CONSECUTIVE_FAILURES: int(1, 1_000, 20),
  /** Delivery attempts per event before it is marked failed. */
  WEBHOOK_MAX_ATTEMPTS: int(1, 20, 8),
  /** Base of the exponential retry backoff (30s → 1m → 2m … capped at 1h by the queue). */
  WEBHOOK_RETRY_BASE_MS: int(50, 3_600_000, 30_000),
  /** Per-attempt timeout. */
  WEBHOOK_TIMEOUT_MS: int(500, 60_000, 10_000),
  /**
   * Development/test escape hatch: allow http:// and private/loopback
   * targets. Ignored in production — SSRF protection is always on there.
   */
  WEBHOOK_ALLOW_PRIVATE_TARGETS: flag,
  /** Key material for encrypting webhook signing secrets (defaults to one derived from JWT_SECRET). */
  WEBHOOK_SECRET_KEY: z.string().optional(),
  JWT_SECRET: z.string().optional(),
  /** Largest accepted import file. */
  IMPORT_MAX_BYTES: int(1_024, 100 * 1024 * 1024, 20 * 1024 * 1024),
  /** Largest accepted import, in data rows. */
  IMPORT_MAX_ROWS: int(1, 1_000_000, 50_000),
  /** Boards with more items than this must be exported through the async job. */
  EXPORT_SYNC_MAX_ITEMS: int(1, 1_000_000, 2_000),
});

export type PlatformConfig = z.infer<typeof schema> & { production: boolean; allowPrivateTargets: boolean };

let cached: PlatformConfig | null = null;

export function platformConfig(env: NodeJS.ProcessEnv = process.env): PlatformConfig {
  if (env === process.env && cached) return cached;
  const parsed = schema.parse(env);
  const production = parsed.NODE_ENV === 'production';
  const config: PlatformConfig = {
    ...parsed,
    production,
    allowPrivateTargets: !production && parsed.WEBHOOK_ALLOW_PRIVATE_TARGETS,
  };
  if (env === process.env) cached = config;
  return config;
}
