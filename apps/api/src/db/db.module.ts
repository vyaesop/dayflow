import { Global, Inject, Logger, Module, OnApplicationShutdown, OnModuleInit } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { ConfigService } from '@nestjs/config';
import { drizzle as drizzleNode, NodePgDatabase } from 'drizzle-orm/node-postgres';
import { drizzle as drizzleNeon } from 'drizzle-orm/neon-serverless';
import { neonConfig, Pool as NeonPool } from '@neondatabase/serverless';
import { Pool } from 'pg';
import ws from 'ws';
import * as schema from './schema';
import type { Env } from '../config/env';
import { RlsBypassInterceptor } from './rls-bypass';
import { installRlsScoping } from './rls-pool';
import { runWithoutTenant } from './tenant-scope';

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
        // Row-level security: every query carries the request's tenant scope.
        if (config.get('DB_RLS', { infer: true }) === 'enforce') installRlsScoping(pool as Pool);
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
    { provide: APP_INTERCEPTOR, useClass: RlsBypassInterceptor },
  ],
  exports: [DRIZZLE, DB_POOL],
})
export class DbModule implements OnModuleInit, OnApplicationShutdown {
  private readonly logger = new Logger('Db');

  constructor(
    @Inject(DB_POOL) private readonly pool: DbPool,
    private readonly config: ConfigService<Env, true>,
  ) {}

  /**
   * `DB_RLS=enforce` is only meaningful when the app's role is subject to the
   * policies: refuse to start as a superuser, a BYPASSRLS role, or the role
   * that owns the tables (which has an explicit allow-all policy for
   * migrations and `DB_RLS=off`).
   */
  async onModuleInit(): Promise<void> {
    if (this.config.get('DB_RLS', { infer: true }) !== 'enforce') return;
    const res = await runWithoutTenant('db.rls-check', () =>
      (this.pool as Pool).query(`
        select current_user as role, r.rolsuper as super, r.rolbypassrls as bypass,
               pg_has_role(current_user, t.tableowner, 'MEMBER') as owner,
               t.rowsecurity as rls
        from pg_roles r, pg_tables t
        where r.rolname = current_user and t.schemaname = 'public' and t.tablename = 'boards'`),
    );
    const row = res.rows[0] as { role: string; super: boolean; bypass: boolean; owner: boolean; rls: boolean } | undefined;
    const problem = !row
      ? 'cannot inspect the database role'
      : row.super || row.bypass
        ? `role "${row.role}" bypasses row-level security (superuser or BYPASSRLS)`
        : row.owner
          ? `role "${row.role}" owns the tables (connect as the app role, see DEPLOY.md)`
          : !row.rls
            ? 'row-level security is not enabled on the tables (run migrations)'
            : null;
    if (problem) throw new Error(`DB_RLS=enforce: ${problem}`);
    this.logger.log(`Row-level security enforced (role "${row!.role}")`);
  }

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
