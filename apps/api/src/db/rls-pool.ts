import { Logger } from '@nestjs/common';
import type { Pool, PoolClient, QueryResult } from 'pg';
import { currentDbScope, scopeSettingsSql, type DbScope } from './tenant-scope';

/**
 * `DB_RLS=enforce`: makes every query on `pool` carry the current tenant
 * scope as transaction-local settings (`set_config(…, true)`), which the
 * row-level security policies read.
 *
 * Why transaction-local settings on each checkout (and not one transaction
 * per request, or a session-level `SET`):
 * - Neon's pooled endpoint is PgBouncer in transaction mode: session state
 *   does not survive between transactions, and a session `SET` could leak
 *   to another client. A setting made inside the same transaction as the
 *   query is the only thing that is correct on node-postgres, a direct
 *   Neon connection and the Neon pooler alike.
 * - Scoping per checkout (not per request) keeps today's semantics exactly:
 *   parallel queries still run on parallel connections, no connection is
 *   held across S3/mail calls, a failed statement does not poison the rest
 *   of the request, and `EventsService.transaction()` (outbox, savepoints,
 *   after-commit hook) is untouched.
 *
 * Mechanics:
 * - `pool.query(...)` (Drizzle's non-transactional path): runs
 *   `BEGIN; set_config…` (one round trip), the statement, then `COMMIT`.
 * - `pool.connect()` (Drizzle's `db.transaction`): the scope is captured at
 *   checkout and appended to the transaction's own `BEGIN`, so a
 *   transaction costs no extra round trip. A checked-out client that runs
 *   anything before `BEGIN` has no settings and sees no tenant rows.
 * - No scope at all → the query is rejected (see tenant-scope.ts).
 */
export function installRlsScoping(pool: Pool): void {
  const originalConnect = pool.connect.bind(pool) as () => Promise<PoolClient>;

  const scoped = async (): Promise<{ client: PoolClient; scope: DbScope }> => {
    const scope = requireScope();
    return { client: await originalConnect(), scope };
  };

  const query = async (text: unknown, values?: unknown): Promise<QueryResult> => {
    const { client, scope } = await scoped();
    let broken: Error | undefined;
    try {
      await client.query(`begin; ${scopeSettingsSql(scope)}`);
      const result = await client.query(text as string, values as unknown[]);
      if (isPlainRead(text)) {
        // Nothing to make durable: queue COMMIT and hand the result back now
        // (saves a round trip). The client's own queue runs COMMIT before
        // whatever the next borrower sends; a failed COMMIT marks it broken.
        void client.query('commit').catch((e: Error) => logger.warn(`Deferred COMMIT failed: ${e.message}`));
      } else {
        await client.query('commit');
      }
      return result;
    } catch (err) {
      // Whatever failed, leave no open (or aborted) transaction behind; a
      // client that cannot even roll back is destroyed instead of reused.
      await client.query('rollback').catch((e: Error) => (broken = e));
      throw err;
    } finally {
      client.release(broken);
    }
  };

  const connect = async (): Promise<PoolClient> => {
    const { client, scope } = await scoped();
    const settings = scopeSettingsSql(scope);
    const clientQuery = client.query.bind(client) as (...args: unknown[]) => unknown;
    let first = true;
    // Only the first statement on this checkout is inspected: Drizzle opens
    // its transaction with `begin`, which gets the scope appended.
    (client as unknown as { query: (...args: unknown[]) => unknown }).query = (...args: unknown[]) => {
      if (first) {
        first = false;
        const rewritten = withScope(args[0], settings);
        if (rewritten !== null) {
          // Drizzle issues BEGIN outside its try/finally, so a failed BEGIN
          // would leak the client: destroy it here instead.
          return (clientQuery(rewritten, ...args.slice(1)) as Promise<unknown>).catch((err: Error) => {
            client.release(err);
            throw err;
          });
        }
      }
      return clientQuery(...args);
    };
    const release = client.release.bind(client);
    client.release = (err?: Error | boolean) => {
      (client as unknown as { query: unknown }).query = clientQuery;
      client.release = release;
      return release(err);
    };
    return client;
  };

  (pool as unknown as { query: unknown }).query = (text: unknown, values?: unknown, cb?: unknown) => {
    const callback = [values, cb].find((v) => typeof v === 'function') as ((err: Error | null, res?: QueryResult) => void) | undefined;
    const promise = query(text, typeof values === 'function' ? undefined : values);
    if (!callback) return promise;
    promise.then((res) => callback(null, res), (err: Error) => callback(err));
    return undefined;
  };
  (pool as unknown as { connect: unknown }).connect = (cb?: unknown) => {
    const promise = connect();
    if (typeof cb !== 'function') return promise;
    const callback = cb as (err: Error | null, client?: PoolClient, done?: (err?: Error) => void) => void;
    promise.then((client) => callback(null, client, (e?: Error) => client.release(e)), (err: Error) => callback(err));
    return undefined;
  };
}

const logger = new Logger('RlsPool');

/** A single SELECT with no locking clause and no data-modifying CTE (those start with WITH). */
function isPlainRead(config: unknown): boolean {
  const text = typeof config === 'string' ? config : (config as { text?: unknown } | null)?.text;
  return typeof text === 'string' && /^\s*select\b/i.test(text) && !/\bfor\s+(update|share|no\s+key|key)\b/i.test(text);
}

function requireScope(): DbScope {
  const scope = currentDbScope();
  if (!scope) {
    throw new Error(
      'Database query outside a tenant scope (DB_RLS=enforce): wrap the entrypoint in runAsAccount, runWithoutTenant or withRlsBypass',
    );
  }
  return scope;
}

/** `begin …` → `begin …; <settings>` (simple protocol, no parameters), or null for anything else. */
function withScope(config: unknown, settings: string): unknown {
  const text = typeof config === 'string' ? config : (config as { text?: unknown } | null)?.text;
  if (typeof text !== 'string' || !/^\s*begin\b/i.test(text) || text.includes(';')) return null;
  const combined = `${text}; ${settings}`;
  return typeof config === 'string' ? combined : { ...(config as object), text: combined };
}
