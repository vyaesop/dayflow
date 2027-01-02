import type { ConfigService } from '@nestjs/config';
import { describe, expect, it } from 'vitest';
import { parseClientId } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { listenDatabaseUrl, primaryDatabaseUrl } from '../../db/db.module';

function config(values: Partial<Record<keyof Env, string>>): ConfigService<Env, true> {
  return {
    get: (key: keyof Env) => values[key],
    getOrThrow: (key: keyof Env) => {
      if (values[key] === undefined) throw new Error(`missing ${key}`);
      return values[key];
    },
  } as unknown as ConfigService<Env, true>;
}

const LOCAL = 'postgres://dayflow:dayflow@127.0.0.1:5433/dayflow';
const NEON_POOLED = 'postgresql://u:p@ep-x-pooler.us-east-1.aws.neon.tech/db?sslmode=require';
const NEON_DIRECT = 'postgresql://u:p@ep-x.us-east-1.aws.neon.tech/db?sslmode=require';

describe('database URLs for LISTEN/NOTIFY', () => {
  it('prefers DIRECT_DATABASE_URL', () => {
    expect(listenDatabaseUrl(config({ DATABASE_URL: LOCAL, DB_LIVE_URL: NEON_POOLED, DIRECT_DATABASE_URL: NEON_DIRECT }))).toBe(NEON_DIRECT);
  });

  it('uses the plain URL of a non-Neon database', () => {
    expect(listenDatabaseUrl(config({ DATABASE_URL: LOCAL }))).toBe(LOCAL);
    expect(listenDatabaseUrl(config({ DATABASE_URL: LOCAL, DB_LIVE_URL: '', DIRECT_DATABASE_URL: ' ' }))).toBe(LOCAL);
  });

  it('gives up on a Neon URL without a direct one (fall back to in-process)', () => {
    expect(listenDatabaseUrl(config({ DATABASE_URL: LOCAL, DB_LIVE_URL: NEON_POOLED }))).toBeNull();
  });

  it('treats an empty DB_LIVE_URL as unset', () => {
    expect(primaryDatabaseUrl(config({ DATABASE_URL: LOCAL, DB_LIVE_URL: '  ' }))).toBe(LOCAL);
    expect(primaryDatabaseUrl(config({ DATABASE_URL: LOCAL, DB_LIVE_URL: NEON_POOLED }))).toBe(NEON_POOLED);
  });
});

describe('parseClientId', () => {
  it('accepts short printable ids and rejects anything else', () => {
    expect(parseClientId('a1b2c3d4.e5f6:7-8_9')).toBe('a1b2c3d4.e5f6:7-8_9');
    expect(parseClientId(['first', 'second'])).toBe('first');
    expect(parseClientId('')).toBeUndefined();
    expect(parseClientId('has space')).toBeUndefined();
    expect(parseClientId('x'.repeat(101))).toBeUndefined();
    expect(parseClientId(undefined)).toBeUndefined();
    expect(parseClientId(42)).toBeUndefined();
  });
});
