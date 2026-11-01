import { Global, Module, OnApplicationShutdown } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { drizzle as drizzleNode, NodePgDatabase } from 'drizzle-orm/node-postgres';
import { drizzle as drizzleNeon } from 'drizzle-orm/neon-serverless';
import { neonConfig, Pool as NeonPool } from '@neondatabase/serverless';
import { Pool } from 'pg';
import ws from 'ws';
import * as schema from './schema';
import type { Env } from '../config/env';

export const DRIZZLE = Symbol('DRIZZLE');

export type Database = NodePgDatabase<typeof schema>;
/** The handle a `db.transaction(async (tx) => …)` callback receives. */
export type Tx = Parameters<Parameters<Database['transaction']>[0]>[0];
/** Anything queries can run on: the pool or an open transaction. */
export type Executor = Database | Tx;

export function isNeonUrl(url: string): boolean {
  return /neon\.tech/i.test(url);
}

/** The URL the app's pool connects to: DB_LIVE_URL when set (non-empty), else DATABASE_URL. */
export function primaryDatabaseUrl(config: ConfigService<Env, true>): string {
  const liveUrl: string | undefined = config.get('DB_LIVE_URL', { infer: true });
  // An empty DB_LIVE_URL counts as unset, so it can be overridden away in a shell.
  return liveUrl?.trim() ? liveUrl : config.getOrThrow('DATABASE_URL', { infer: true });
}

/**
 * A URL that supports session state (LISTEN), or null when only a pooled
 * endpoint is known. LISTEN registrations live on one server connection, so
 * they do not survive a transaction-mode pooler such as Neon's `-pooler` host.
 */
export function listenDatabaseUrl(config: ConfigService<Env, true>): string | null {
  const direct = config.get('DIRECT_DATABASE_URL', { infer: true });
  if (direct?.trim()) return direct;
  const url = primaryDatabaseUrl(config);
  return isNeonUrl(url) ? null : url;
}

@Global()
@Module({
  providers: [
    {
      provide: DRIZZLE,
      inject: [ConfigService],
      useFactory: (config: ConfigService<Env, true>): Database => {
        const url = primaryDatabaseUrl(config);
        if (isNeonUrl(url)) {
          neonConfig.webSocketConstructor = ws;
          const pool = new NeonPool({ connectionString: url });
          // The neon-serverless drizzle instance is API-compatible with node-postgres for our usage.
          return drizzleNeon(pool, { schema }) as unknown as Database;
        }
        const pool = new Pool({ connectionString: url, max: 10 });
        return drizzleNode(pool, { schema });
      },
    },
  ],
  exports: [DRIZZLE],
})
export class DbModule implements OnApplicationShutdown {
  onApplicationShutdown(): void {
    // Pools are closed with the process; explicit teardown is handled by Nest's shutdown hooks upstream.
  }
}
