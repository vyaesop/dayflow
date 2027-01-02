import { z } from 'zod';
import { parseServiceAccount } from './fcm-account';
import './zod-messages';

/** `KEY=` in a .env file arrives as '' — for optional settings that must mean "unset", not "invalid". */
const unsetIfBlank = <T extends z.ZodTypeAny>(schema: T) =>
  z.preprocess((v) => (typeof v === 'string' && v.trim() === '' ? undefined : v), schema);

/** A `true`/anything-else switch; only the literal string `true` turns it on. */
const flag = z
  .string()
  .optional()
  .transform((v) => v === 'true');

const envSchema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
    PORT: z.coerce.number().int().positive().default(4000),
    DATABASE_URL: z.string().min(1),
    // Hosted database (e.g. Neon). Takes precedence over DATABASE_URL when set.
    DB_LIVE_URL: z.string().optional(),
    DIRECT_DATABASE_URL: z.string().optional(),
    // Postgres row-level security backstop (docs/security/tenant-isolation.md).
    // `enforce` requires DATABASE_URL to use the non-owner app role.
    DB_RLS: unsetIfBlank(z.enum(['off', 'enforce']).default('off')),
    JWT_SECRET: z.string().min(16),
    ACCESS_TOKEN_TTL_SEC: z.coerce.number().int().positive().default(900),
    REFRESH_TOKEN_TTL_DAYS: z.coerce.number().int().positive().default(30),
    OTP_DEV_ECHO: flag,
    RESEND_API_KEY: z.string().optional(),
    MAIL_FROM: z.string().default('Dayflow <no-reply@dayflow.app>'),
    /** "Continue with Telegram": Client ID and secret from @BotFather → bot → Login Widget. Unset = button hidden. */
    TELEGRAM_CLIENT_ID: unsetIfBlank(z.string().trim().optional()),
    TELEGRAM_CLIENT_SECRET: unsetIfBlank(z.string().trim().optional()),
    /** Only overridden by tests. */
    TELEGRAM_ISSUER: unsetIfBlank(z.string().url().default('https://oauth.telegram.org')),
    /**
     * Firebase service account JSON (raw or base64) for push notifications
     * through FCM. Unset = push is off and the app never asks for permission.
     */
    FCM_SERVICE_ACCOUNT: unsetIfBlank(z.string().optional()),
    /**
     * Plans and seat/board limits. `off` = everything is unlimited and billing
     * is hidden. `demo` = the full flow with a checkout that takes no money.
     */
    BILLING_MODE: unsetIfBlank(z.enum(['off', 'demo']).default('off')),
    /** ISO 4217 code; prices are per seat in its minor unit (900 = 9.00). */
    BILLING_CURRENCY: unsetIfBlank(z.string().regex(/^[A-Z]{3}$/).default('USD')),
    BILLING_PRICE_MONTH: unsetIfBlank(z.coerce.number().int().min(1).max(1_000_000).default(900)),
    BILLING_PRICE_YEAR: unsetIfBlank(z.coerce.number().int().min(1).max(1_000_000).default(9000)),
    CORS_ORIGINS: z.string().default(''),
    /** Where uploaded files live. Required on read-only checkouts (serverless → /tmp/uploads). */
    UPLOAD_DIR: unsetIfBlank(z.string().optional()),
    /**
     * Where file bytes live: `local` (disk under UPLOAD_DIR — dev, single long-running host)
     * or `s3` (any S3-compatible bucket: AWS S3, Cloudflare R2, MinIO).
     */
    STORAGE_DRIVER: unsetIfBlank(z.enum(['local', 's3']).default('local')),
    S3_BUCKET: unsetIfBlank(z.string().optional()),
    /** AWS region; R2 uses `auto`. */
    S3_REGION: unsetIfBlank(z.string().default('auto')),
    /** Custom endpoint for non-AWS providers, e.g. https://<account>.r2.cloudflarestorage.com. */
    S3_ENDPOINT: unsetIfBlank(z.string().url().optional()),
    /** Optional — when unset the AWS SDK's default credential chain (env, IAM role) applies. */
    S3_ACCESS_KEY_ID: unsetIfBlank(z.string().optional()),
    S3_SECRET_ACCESS_KEY: unsetIfBlank(z.string().optional()),
    /** Path-style addressing (`endpoint/bucket/key`); needed by MinIO and most local S3 servers. */
    S3_FORCE_PATH_STYLE: flag,
    /** Prepended to every object key, so one bucket can serve several environments. */
    S3_KEY_PREFIX: z
      .string()
      .default('')
      .transform((v) => v.trim().replace(/^\/+|\/+$/g, '')),
    /** Lifetime of presigned GET/PUT URLs. Short: a leaked URL should stop working quickly. */
    S3_PRESIGN_TTL_SEC: unsetIfBlank(z.coerce.number().int().min(30).max(3600).default(300)),
    /** Lets clients PUT bytes straight to the bucket (POST /v1/files/uploads + finalize). */
    S3_DIRECT_UPLOADS: flag,
    /** How long a file check-out lock lasts before it lapses on its own (minutes). */
    FILE_LOCK_TTL_MINUTES: unsetIfBlank(z.coerce.number().int().min(1).max(60 * 24 * 30).default(240)),
    /** `json` = one JSON object per log line (default in production), `text` = Nest's coloured lines. */
    LOG_FORMAT: unsetIfBlank(z.enum(['json', 'text']).optional()),
    /** When set, GET /metrics requires `Authorization: Bearer <token>`. */
    METRICS_TOKEN: unsetIfBlank(z.string().optional()),
    /** Sentry DSN for server-side error capture; unset = Sentry is never loaded. */
    SENTRY_DSN: unsetIfBlank(z.string().url().optional()),
    SENTRY_ENVIRONMENT: unsetIfBlank(z.string().optional()),
    /**
     * On SIGTERM, /readyz reports 503 for this long before the HTTP server stops
     * accepting connections, so a load balancer can stop routing here first.
     */
    SHUTDOWN_DRAIN_DELAY_MS: unsetIfBlank(z.coerce.number().int().min(0).max(60_000).default(0)),
    /** Hard deadline for a graceful shutdown; the process exits non-zero after it. */
    SHUTDOWN_TIMEOUT_MS: unsetIfBlank(z.coerce.number().int().min(1_000).max(120_000).default(15_000)),
    /** Public https origin of this API, used to build clickable links in emails (invites). */
    PUBLIC_BASE_URL: z
      .string()
      .url()
      .optional()
      .transform((v) => v?.replace(/\/+$/, '')),
    /**
     * Shared secret for `/v1/internal/jobs/drain` (sent as `Authorization:
     * Bearer <secret>`, which is what Vercel Cron does). Unset disables the
     * endpoint.
     */
    CRON_SECRET: z
      .string()
      .optional()
      .transform((v) => (v?.trim() ? v.trim() : undefined))
      .refine((v) => v === undefined || v.length >= 16, 'must be at least 16 characters'),
    /**
     * `inline` runs the job worker inside the API process (long-running
     * hosts); `off` leaves jobs to `npm run worker` or the drain endpoint.
     * Serverless entrypoints never start the loop regardless.
     */
    JOBS_WORKER: z.enum(['inline', 'off']).default('inline'),
    /** Idle poll interval of the job worker; LISTEN/NOTIFY wakes it sooner when available. */
    JOBS_POLL_MS: z.coerce.number().int().min(50).max(60_000).default(1_000),
    // How often open realtime connections re-check their session, membership and IP allowlist
    // (revocations and policy changes also trigger an immediate re-check).
    REALTIME_RECHECK_MS: z.coerce.number().int().min(1_000).max(3_600_000).default(60_000),
    // --- Identity & security (see docs/api/identity-security.md) ---
    /** AES-256-GCM key for secrets at rest (SSO client credentials, TOTP seeds). 32 bytes base64/hex, or ≥ 32 chars. */
    APP_ENCRYPTION_KEY: unsetIfBlank(z.string().optional()),
    /** The previous key during a rotation; only used to decrypt. */
    APP_ENCRYPTION_KEY_PREVIOUS: unsetIfBlank(z.string().optional()),
    /** Audit log rows older than this are purged by the daily retention job. */
    AUDIT_RETENTION_DAYS: unsetIfBlank(z.coerce.number().int().min(1).max(3650).default(365)),
    PASSWORD_MIN_LENGTH: unsetIfBlank(z.coerce.number().int().min(8).max(128).default(8)),
    /** A new password may not equal the current one or any of the last N. 0 disables. */
    PASSWORD_HISTORY_COUNT: unsetIfBlank(z.coerce.number().int().min(0).max(24).default(5)),
    /** Check new passwords against Have I Been Pwned (k-anonymity range API; fail-open). */
    PASSWORD_BREACH_CHECK: flag,
    HIBP_API_URL: unsetIfBlank(z.string().url().default('https://api.pwnedpasswords.com')),
    /**
     * Express `trust proxy`: unset = the socket address is the client IP. Set
     * to `true`, a hop count, or a comma list of subnets/`loopback` behind a
     * load balancer, or IP allowlists will see the proxy's address.
     */
    TRUST_PROXY: unsetIfBlank(z.string().optional()),
    /** Web return URLs an SSO login may hand off to (comma list, exact prefix match). `dayflow://sso/callback` is always allowed. */
    SSO_RETURN_URLS: z.string().default(''),
    /** Clock skew tolerated when validating id_tokens and SAML assertions. */
    SSO_CLOCK_SKEW_SEC: unsetIfBlank(z.coerce.number().int().min(0).max(600).default(120)),
    /** DNS servers (`host[:port]`, comma list) for domain verification; default = system resolver. */
    SSO_DNS_SERVERS: unsetIfBlank(z.string().optional()),
    /** Issuer label shown in authenticator apps. */
    MFA_ISSUER: z.string().default('Dayflow'),
  })
  .superRefine((env, ctx) => {
    if (env.STORAGE_DRIVER === 's3' && !env.S3_BUCKET) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['S3_BUCKET'],
        message: 'required when STORAGE_DRIVER=s3',
      });
    }
    if (!!env.S3_ACCESS_KEY_ID !== !!env.S3_SECRET_ACCESS_KEY) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['S3_SECRET_ACCESS_KEY'],
        message: 'S3_ACCESS_KEY_ID and S3_SECRET_ACCESS_KEY must be set together',
      });
    }
    if (!!env.TELEGRAM_CLIENT_ID !== !!env.TELEGRAM_CLIENT_SECRET) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['TELEGRAM_CLIENT_SECRET'],
        message: 'TELEGRAM_CLIENT_ID and TELEGRAM_CLIENT_SECRET must be set together',
      });
    }
    if (env.FCM_SERVICE_ACCOUNT && !parseServiceAccount(env.FCM_SERVICE_ACCOUNT)) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['FCM_SERVICE_ACCOUNT'],
        message: 'must be a Firebase service account JSON (raw or base64) with project_id, client_email and private_key',
      });
    }
    if (env.NODE_ENV !== 'production') return;
    // Production must fail at boot rather than silently degrade.
    if (!env.RESEND_API_KEY) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['RESEND_API_KEY'],
        message: 'required in production — without it OTP and invite emails are never delivered',
      });
    }
    if (env.TELEGRAM_CLIENT_ID && !env.PUBLIC_BASE_URL) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['PUBLIC_BASE_URL'],
        message: 'required for Telegram login — it forms the redirect URL registered with @BotFather',
      });
    }
    if (env.JWT_SECRET.length < 32) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['JWT_SECRET'],
        message: 'must be at least 32 characters in production',
      });
    }
  });

export type Env = z.infer<typeof envSchema>;

export function validateEnv(config: Record<string, unknown>): Env {
  const result = envSchema.safeParse(config);
  if (!result.success) {
    const issues = result.error.issues.map((i) => `${i.path.join('.')}: ${i.message}`).join('\n  ');
    throw new Error(`Invalid environment configuration:\n  ${issues}`);
  }
  return result.data;
}
