import { createHash } from 'node:crypto';

/**
 * Pure helpers behind the `Idempotency-Key` header (see
 * docs/architecture/offline.md): key validation and the request fingerprint.
 */

export const IDEMPOTENCY_HEADER = 'idempotency-key';
/** Response header on a replayed (stored) response. */
export const IDEMPOTENT_REPLAYED_HEADER = 'Idempotent-Replayed';

/** How long a key (and its stored response) is honoured. */
export const IDEMPOTENCY_TTL_MS = 24 * 60 * 60 * 1000;
/**
 * A reservation whose request never finished (the instance crashed) is taken
 * over after this long, so a key cannot be wedged for a whole day.
 */
export const IDEMPOTENCY_STALE_PENDING_MS = 60 * 1000;
/** Responses larger than this are not stored (the key is released instead). */
export const IDEMPOTENCY_MAX_RESPONSE_BYTES = 1024 * 1024;

/** Keys are opaque, printable and short: UUIDs, ULIDs, `<client>-<n>`… */
const KEY = /^[A-Za-z0-9._:-]{8,128}$/;

export function parseIdempotencyKey(raw: unknown): { key: string } | { error: string } | null {
  const value = Array.isArray(raw) ? raw[0] : raw;
  if (value === undefined || value === null || value === '') return null;
  if (typeof value !== 'string' || !KEY.test(value)) {
    return { error: 'Idempotency-Key must be 8–128 characters of A–Z, a–z, 0–9, ".", "_", ":" or "-"' };
  }
  return { key: value };
}

/** JSON with object keys sorted at every level, so `{a,b}` and `{b,a}` hash alike. */
export function canonicalJson(value: unknown): string {
  return JSON.stringify(sortKeys(value)) ?? 'null';
}

function sortKeys(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(sortKeys);
  if (value && typeof value === 'object' && !(value instanceof Date) && !Buffer.isBuffer(value)) {
    const out: Record<string, unknown> = {};
    for (const key of Object.keys(value as Record<string, unknown>).sort()) {
      out[key] = sortKeys((value as Record<string, unknown>)[key]);
    }
    return out;
  }
  return value;
}

export interface FingerprintInput {
  method: string;
  /** Path without the query string. */
  path: string;
  query: Record<string, unknown>;
  body: unknown;
  /** Uploaded files (multipart): their bytes are hashed, not the multipart framing. */
  files?: Array<{ fieldname: string; originalname: string; size: number; buffer?: Buffer }>;
}

/** sha256 over everything that makes two requests "the same request". */
export function requestFingerprint(input: FingerprintInput): string {
  const files = (input.files ?? []).map((f) => ({
    field: f.fieldname,
    name: f.originalname,
    size: f.size,
    sha256: f.buffer ? createHash('sha256').update(f.buffer).digest('hex') : null,
  }));
  return createHash('sha256')
    .update(canonicalJson([input.method.toUpperCase(), input.path, input.query ?? {}, input.body ?? null, files]))
    .digest('hex');
}
