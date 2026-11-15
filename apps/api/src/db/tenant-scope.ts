import { Logger } from '@nestjs/common';
import { AsyncLocalStorage } from 'node:async_hooks';

/**
 * The tenant scope database queries run under — the input to Postgres
 * row-level security (docs/security/tenant-isolation.md).
 *
 * With `DB_RLS=enforce` every query the app pool runs is wrapped in a
 * transaction that first sets two transaction-local settings from the scope
 * that is current *when the query is issued*:
 *
 * - `app.account_id` — the account whose rows are visible (empty: none);
 * - `app.rls_bypass` — `on` only inside {@link withRlsBypass}.
 *
 * A query issued with no scope at all is refused (an error, never a silent
 * empty result), so a new entrypoint that forgot to establish one fails
 * loudly in tests. With `DB_RLS=off` the scope is tracked but unused.
 *
 * Entry points:
 * - HTTP requests: `tenantScopeMiddleware` opens an empty scope; the auth
 *   guards bind the authenticated account ({@link bindRequestAccount}).
 * - Background work: {@link runAsAccount} (one account's data) or
 *   {@link withRlsBypass} (must cross or precede accounts — named, counted).
 * - Infrastructure that touches no tenant table: {@link runWithoutTenant}.
 */
export interface DbScope {
  /** The account whose rows are visible; null = no tenant rows. */
  accountId: string | null;
  /** Why RLS is bypassed (non-null only inside withRlsBypass). */
  bypass: string | null;
}

const storage = new AsyncLocalStorage<DbScope>();
const logger = new Logger('RlsBypass');
const bypassCounts = new Map<string, number>();

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** The scope current queries would run under (undefined outside every scope). */
export function currentDbScope(): DbScope | undefined {
  return storage.getStore();
}

/** Runs `fn` with only `accountId`'s rows visible. */
export function runAsAccount<T>(accountId: string, fn: () => T | PromiseLike<T>): Promise<T> {
  if (!UUID.test(accountId)) return Promise.reject(new Error(`runAsAccount: not an account id: ${accountId}`));
  return within({ accountId, bypass: null }, fn);
}

/**
 * Runs `fn` in `scope` and awaits its result *inside* the scope: Drizzle
 * query builders are lazy thenables that only hit the database when
 * awaited, so returning one un-awaited would run it outside the scope.
 */
function within<T>(scope: DbScope, fn: () => T | PromiseLike<T>): Promise<T> {
  return storage.run(scope, async () => await fn());
}

/**
 * Runs `fn` with no tenant rows visible — for infrastructure that only
 * touches global tables (users, sessions, jobs, presence). `reason` documents
 * the call site.
 */
export function runWithoutTenant<T>(reason: string, fn: () => T | PromiseLike<T>): Promise<T> {
  void reason;
  return within({ accountId: null, bypass: null }, fn);
}

/**
 * Runs `fn` with row-level security bypassed: every account's rows are
 * visible. The only way to cross or precede accounts — sign-in lookups,
 * token resolution, invitations, the job worker, realtime fan-out. Keep the
 * wrapped work as small as possible; `reason` (a stable dotted name, e.g.
 * `auth.login`) is counted in the `db_rls_bypass_total` metric and logged
 * at debug level, and every call site is listed in
 * docs/security/tenant-isolation.md.
 *
 * Takes effect for transactions *started* inside `fn`; it does not widen a
 * transaction that is already open.
 */
export function withRlsBypass<T>(reason: string, fn: () => T | PromiseLike<T>): Promise<T> {
  bypassCounts.set(reason, (bypassCounts.get(reason) ?? 0) + 1);
  logger.debug(`RLS bypass: ${reason}`);
  return within({ accountId: null, bypass: reason }, fn);
}

/**
 * HTTP requests: binds the authenticated account to the request's scope
 * (opened by `tenantScopeMiddleware`). Called by the auth guards.
 */
export function bindRequestAccount(accountId: string): void {
  const scope = storage.getStore();
  if (!scope) return;
  if (!UUID.test(accountId)) throw new Error('bindRequestAccount: not an account id');
  scope.accountId = accountId;
}

/** HTTP requests: marks the whole request as bypassing RLS (see `@RlsBypass`). */
export function bypassRequest(reason: string): void {
  const scope = storage.getStore();
  if (!scope) return;
  bypassCounts.set(reason, (bypassCounts.get(reason) ?? 0) + 1);
  logger.debug(`RLS bypass: ${reason}`);
  scope.bypass = reason;
}

/** Express middleware: every request starts with an empty (no tenant) scope. */
export function tenantScopeMiddleware(_req: unknown, _res: unknown, next: () => void): void {
  storage.run({ accountId: null, bypass: null }, next);
}

/** Bypass entries per reason since start (for metrics). */
export function rlsBypassCounts(): ReadonlyMap<string, number> {
  return bypassCounts;
}

/**
 * The statement that applies `scope` to the current transaction. The
 * account id is validated as a UUID, so it can be inlined (one round trip,
 * simple protocol, combinable with BEGIN).
 */
export function scopeSettingsSql(scope: DbScope): string {
  const account = scope.accountId && UUID.test(scope.accountId) ? scope.accountId : '';
  return `select set_config('app.account_id', '${account}', true), set_config('app.rls_bypass', '${scope.bypass ? 'on' : 'off'}', true)`;
}
