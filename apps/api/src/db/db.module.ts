import { Global, Inject, Logger, Module, OnApplicationShutdown } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { drizzle as drizzleNode, NodePgDatabase } from 'drizzle-orm/node-postgres';
import { drizzle as drizzleNeon } from 'drizzle-orm/neon-serverless';
import { neonConfig, Pool as NeonPool } from '@neondatabase/serverless';
import { Pool } from 'pg';
import ws from 'ws';
import * as schema from './schema';
import type { Env } from '../config/env';

export const DRIZZLE = Symbol('DRIZZLE');
/** The connection pool behind DRIZZLE — for pool metrics and shutdown. */
export const DB_POOL = Symbol('DB_POOL');

export type Database = NodePgDatabase<typeof schema>;
export type DbPool = Pool | NeonPool;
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
      provide: DB_POOL,
      inject: [ConfigService],
      useFactory: (config: ConfigService<Env, true>): DbPool => {
        const url = primaryDatabaseUrl(config);
        let pool: DbPool;
        if (isNeonUrl(url)) {
          neonConfig.webSocketConstructor = ws;
          pool = new NeonPool({ connectionString: url });
        } else {
          pool = new Pool({ connectionString: url, max: 10 });
        }
        // An idle client dropped by the server (failover, idle timeout) emits
        // 'error' on the pool; unhandled, that would crash the process.
        const logger = new Logger('Db');
        (pool as Pool).on('error', (err: Error) => logger.warn(`Idle database client error: ${err.message}`));
        return pool;
      },
    },
    {
      provide: DRIZZLE,
      inject: [DB_POOL],
      useFactory: (pool: DbPool): Database => {
        if (pool instanceof NeonPool) {
          // The neon-serverless drizzle instance is API-compatible with node-postgres for our usage.
          return drizzleNeon(pool, { schema }) as unknown as Database;
        }
        return drizzleNode(pool, { schema });
      },
    },
  ],
  exports: [DRIZZLE, DB_POOL],
})
export class DbModule implements OnApplicationShutdown {
  private readonly logger = new Logger('Db');

  constructor(@Inject(DB_POOL) private readonly pool: DbPool) {}

  /**
   * Runs after Nest has closed the HTTP server (in-flight requests drained),
   * so no query can be cut off; ending the pool lets the process exit without
   * waiting for idle connections to time out, and tells Postgres the
   * sessions are gone instead of leaving them to be reaped.
   */
  async onApplicationShutdown(): Promise<void> {
    try {
      await this.pool.end();
      this.logger.log('Database pool closed');
    } catch (err) {
      this.logger.warn(`Database pool did not close cleanly: ${String(err)}`);
    }
  }
}
