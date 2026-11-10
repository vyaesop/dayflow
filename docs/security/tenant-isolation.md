# Tenant isolation

Dayflow is multi-tenant: every account (organisation) shares one Postgres
database. This document records how accounts are kept apart, how that is
tested, and why Postgres row-level security (RLS) is **not** enabled yet.

## How isolation works today

- The access token carries `acc` (the account id); `JwtAuthGuard` turns it
  into `auth.accountId`. Switching accounts issues a new token.
- Every query that touches tenant data filters on `account_id`, directly
  (`boards.account_id = auth.accountId`, `teams.account_id`, …) or through a
  join to `boards`. Board-scoped reads and writes resolve the board first
  through `BoardAccessService` / `BoardContextService`, which apply tenancy,
  board visibility (`visibleTo`), workspace closure, board roles (incl. teams),
  permission modes and column permissions in one place.
- Anything outside the caller's account answers **404**, never 403, so ids of
  other tenants cannot be probed.
- Realtime subscriptions go through the same `visibleBoard` check; fan-out
  additionally compares `accountId`.

Deliberate exceptions (unauthenticated by design, keyed by unguessable
secrets): `GET /v1/files/:id/content` (122-bit random file id, so image
widgets can load without a bearer token), `GET /invite/:token` and the job
drain endpoint (`CRON_SECRET`).

## The automated sweep (`test/integration/tenant-isolation.int.ts`)

Runs in `npm run test:int -w @dayflow/api` on every CI run:

1. Signs up two independent accounts, A and B. B gets a closed workspace, a
   folder, main and private boards, columns, items, subitems, cell values,
   updates, a board discussion, a view, a file, a team (on a board, assigned in
   a People cell), an invitation, notifications, activity and an archived
   item — every name carrying a random marker.
2. Enumerates **every GET route from the live OpenAPI document**
   (`/docs-json`), so routes added later are swept without editing the test.
3. Calls each route with A's token and every one of B's ids in every path
   parameter (and in id-like query parameters, the marker in `q`). Each answer
   must be 400/401/403/404, or a 2xx whose body contains neither the marker
   nor any of B's ids. 5xx fails too.
4. Checks A-owned routes that take a second id (`move-preview?boardId=`,
   `export.csv?viewId=`, `move-to-board`) with B's ids.
5. Tries ~25 writes against B's resources (rename board, add item, set cell,
   add self as owner/team member, change permissions, delete column/group/
   team/workspace/file, undo activity, change a member's role) and verifies
   with SQL that nothing changed.
6. Tries to subscribe to B's board over the realtime WebSocket.

Only the two capability-URL routes above are excluded, each with its reason
in the test's `EXCLUDED` table. A new exclusion needs a security review.

## Decision: no Postgres RLS for now

RLS (an `app.account_id` setting per request, policies on every tenant table,
a non-owner application role and a bypass role for migrations/jobs) was
evaluated and **deferred**. It is the right long-term defence in depth for a
platform hosting many government organisations, but in this codebase it
cannot be added safely as a switch:

1. **Every request would need its own transaction.** `SET LOCAL` only lives
   inside a transaction, and a plain `SET` on a pooled connection leaks to
   the next request — and on Neon's pooled (PgBouncer transaction-mode)
   endpoint session settings do not survive between statements at all. All
   services use the injected pool-wide `db` and fire independent queries in
   parallel (`Promise.all` in `getBoard`, `getItem`, search…); routing them
   through one request transaction (AsyncLocalStorage + a proxied Drizzle
   instance) serialises them on one connection and holds a pool connection
   for the whole request, including slow S3 uploads and mail.
2. **Nested transactions.** Writes use `EventsService.transaction()` (outbox +
   after-commit hook via `CommitScope`). Inside a request transaction these
   become savepoints, and the after-commit announcement would fire before the
   outer commit — realtime would publish uncommitted changes. That machinery
   would have to be redesigned.
3. **Legitimately cross-tenant paths.** Login and signup resolve users by
   email across accounts, account switching lists every membership, invite
   acceptance reads an invitation before membership exists, the job worker
   and maintenance purge work across accounts, and the realtime LISTEN
   connection loads events of every account. Each needs the bypass role or a
   carefully scoped `SECURITY DEFINER` function — a large, error-prone
   surface to retrofit, and a missed path fails as an outage, not a test.
4. **Cost.** Policies on `items`/`column_values` must reach the account via a
   join to `boards` (those tables have no `account_id`), adding a subquery to
   the hottest queries, or a schema change denormalising `account_id` onto
   ~10 tables with backfills.

A half-built RLS behind `DB_RLS=enforce` that only covers some paths would
give false assurance, so none was shipped.

### Recommended path when RLS is taken on

1. Denormalise `account_id` onto `items`, `column_values`, `groups`,
   `columns`, `updates`, `files`, `activity_log`, `domain_events`, `board_*`
   tables (backfill + NOT NULL), so policies are a plain equality.
2. Introduce a request-scoped executor (`AsyncLocalStorage`) that runs each
   authenticated request in one transaction with
   `select set_config('app.account_id', $1, true)`; make
   `EventsService.transaction()` use savepoints and defer its after-commit
   hook to the outer commit. Works identically on node-postgres and Neon
   (transaction-local settings survive transaction-mode pooling).
3. Create `dayflow_app` (no `BYPASSRLS`, not table owner) for the API and
   `dayflow_admin` (`BYPASSRLS`) for migrations, the job worker, maintenance
   and the LISTEN connection; auth flows that must cross accounts use narrow
   `SECURITY DEFINER` functions.
4. Policies `using (account_id = current_setting('app.account_id', true)::uuid)`
   on every tenant table; roll out with `DB_RLS=off|enforce`, first enforce in
   staging with this sweep test running against the `dayflow_app` role.

Until then, the sweep test is the guard: it must stay green and must never
gain an exclusion without review.
