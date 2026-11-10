import { BadRequestException } from '@nestjs/common';
import { createHash } from 'node:crypto';

/**
 * Opaque keyset cursors.
 *
 * A cursor is base64url(JSON) of where the previous page stopped plus a
 * fingerprint of the query that produced it. Clients must treat it as opaque;
 * the fingerprint lets the server reject a cursor replayed against a different
 * filter or sort (which would silently skip or repeat rows) with a 400
 * instead.
 *
 * Keyset rather than offset: a page costs the same however deep it is, and
 * rows inserted or deleted ahead of the cursor do not shift what comes next.
 */

const VERSION = 1;

export interface Cursor<T> {
  /** Fingerprint of the query (see `fingerprint`). */
  h: string;
  /** Where to resume; shape owned by the endpoint. */
  at: T;
}

/** Stable short hash of a JSON-able query description (key order does not matter). */
export function fingerprint(query: unknown): string {
  return createHash('sha256').update(canonicalJson(query)).digest('base64url').slice(0, 16);
}

export function encodeCursor<T>(query: unknown, at: T): string {
  const body = JSON.stringify({ v: VERSION, h: fingerprint(query), at });
  return Buffer.from(body, 'utf8').toString('base64url');
}

/**
 * Decodes a cursor produced by `encodeCursor` for the same `query`. Throws a
 * 400 for anything malformed, from another version, or from another query.
 * `validate` checks the endpoint-specific `at` shape.
 */
export function decodeCursor<T>(raw: string, query: unknown, validate: (at: unknown) => at is T): T {
  let parsed: unknown;
  try {
    if (!/^[A-Za-z0-9_-]+$/.test(raw)) throw new Error('not base64url');
    parsed = JSON.parse(Buffer.from(raw, 'base64url').toString('utf8'));
  } catch {
    throw new BadRequestException('Malformed cursor');
  }
  const body = parsed as { v?: unknown; h?: unknown; at?: unknown } | null;
  if (!body || typeof body !== 'object' || body.v !== VERSION || typeof body.h !== 'string') {
    throw new BadRequestException('Malformed cursor');
  }
  if (body.h !== fingerprint(query)) {
    throw new BadRequestException('Cursor does not belong to this query; start again without a cursor');
  }
  if (!validate(body.at)) throw new BadRequestException('Malformed cursor');
  return body.at;
}

/** JSON with object keys sorted recursively, so equal queries hash equally. */
export function canonicalJson(value: unknown): string {
  if (value === undefined) return 'null';
  if (value === null || typeof value !== 'object') return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map((v) => canonicalJson(v)).join(',')}]`;
  const entries = Object.entries(value as Record<string, unknown>)
    .filter(([, v]) => v !== undefined)
    .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
  return `{${entries.map(([k, v]) => `${JSON.stringify(k)}:${canonicalJson(v)}`).join(',')}}`;
}

/** A key tuple element as carried in a cursor. */
export function isKeyValue(v: unknown): v is string | number | null {
  return v === null || typeof v === 'string' || (typeof v === 'number' && Number.isFinite(v));
}
