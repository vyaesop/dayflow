import { sql } from 'drizzle-orm';
import type { Database } from '../../db/db.module';

/**
 * Postgres token buckets for unauthenticated endpoints (no Redis), the same
 * arithmetic as the API-token limiter (platform/api-tokens/rate-limit.ts):
 * capacity `burst`, refilled continuously at `perHour / 3600` per second,
 * one token per request. Charged in one statement so concurrent requests
 * serialise on the row lock.
 */
export interface BucketPolicy {
  burst: number;
  perHour: number;
}

export interface BucketResult {
  allowed: boolean;
  /** Seconds until one request is allowed again (0 when allowed). */
  retryAfter: number;
}

function rowsOf(res: unknown): Array<Record<string, unknown>> {
  return ((res as { rows?: unknown[] }).rows ?? (res as unknown[])) as Array<Record<string, unknown>>;
}

export function verdict(available: number, policy: BucketPolicy): BucketResult {
  if (available >= 1) return { allowed: true, retryAfter: 0 };
  const perSecond = policy.perHour / 3600;
  return { allowed: false, retryAfter: Math.max(1, Math.ceil((1 - available) / perSecond)) };
}

/** Charges one request to the generic bucket `key` (table `rate_limit_buckets`). */
export async function takeBucketToken(db: Database, key: string, policy: BucketPolicy): Promise<BucketResult> {
  const perSecond = policy.perHour / 3600;
  const res = await db.execute(sql`
    with cur as (
      select tokens, refilled_at from rate_limit_buckets where key = ${key} for update
    ), calc as (
      select coalesce(
        (select least(${policy.burst}::float8, tokens + greatest(0, extract(epoch from (now() - refilled_at))) * ${perSecond}::float8) from cur),
        ${policy.burst}::float8
      ) as avail
    ), up as (
      insert into rate_limit_buckets (key, tokens, refilled_at)
      select ${key}, case when avail >= 1 then avail - 1 else avail end, now() from calc
      on conflict (key) do update set tokens = excluded.tokens, refilled_at = excluded.refilled_at
      returning 1
    )
    select (select avail from calc) as avail, (select count(*) from up) as written`);
  // Idle buckets are full again after burst/rate seconds; drop day-old ones now and then.
  if (Math.random() < 0.01) {
    await db.execute(sql`delete from rate_limit_buckets where refilled_at < now() - interval '1 day'`);
  }
  return verdict(Number(rowsOf(res)[0]?.avail ?? policy.burst), policy);
}

/** Charges one submission to the form's own bucket (columns on `board_forms`). */
export async function takeFormToken(db: Database, formId: string, policy: BucketPolicy): Promise<BucketResult> {
  const perSecond = policy.perHour / 3600;
  const res = await db.execute(sql`
    with cur as (
      select id, bucket_tokens, bucket_refilled_at from board_forms where id = ${formId} for update
    ), calc as (
      select id, least(${policy.burst}::float8,
        coalesce(bucket_tokens, ${policy.burst}::float8)
          + greatest(0, extract(epoch from (now() - coalesce(bucket_refilled_at, now())))) * ${perSecond}::float8) as avail
      from cur
    )
    update board_forms f
    set bucket_tokens = case when calc.avail >= 1 then calc.avail - 1 else calc.avail end, bucket_refilled_at = now()
    from calc where f.id = calc.id
    returning calc.avail as avail`);
  return verdict(Number(rowsOf(res)[0]?.avail ?? policy.burst), policy);
}
