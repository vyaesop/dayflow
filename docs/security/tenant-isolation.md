# Tenant isolation

Dayflow is multi-tenant: every account (organisation) shares one Postgres
database. This document records how accounts are kept apart, how that is
tested, and how Postgres row-level security (RLS) backs the application's
checks up at the database level.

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
widgets can load without a bearer token), `GET /invite/:token`, public form
pages `/f/:token` and `/v1/public/forms/:token` (256-bit rotatable token,
[forms.md](../api/forms.md)) and the job drain endpoint (`CRON_SECRET`).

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

## Row-level security (`DB_RLS=enforce`)

Application checks are the primary control; RLS is the backstop that makes a
single missed `account_id` filter harmless. It is switched by `DB_RLS`
(`off` by default, `enforce` in the integration suite and, after rollout,
production — see [DEPLOY.md](../../DEPLOY.md#database-roles-and-row-level-security-db_rls)).

### Policies (migration `0014_row_level_security`)

- Every tenant table has `ENABLE` + `FORCE ROW LEVEL SECURITY` and one
  policy, `tenant_isolation`:
  `USING / WITH CHECK (dayflow_rls_visible(account_id))`, where
  `dayflow_rls_visible(acc)` is an inlinable SQL function:
  `acc = current_setting('app.account_id')::uuid OR current_setting('app.rls_bypass') = 'on'`.
  `accounts` uses its `id`; `templates` additionally shows shared
  (`account_id is null`) rows read-only.
- Tables with their own `account_id`: `account_members`, `teams`,
  `invitations`, `workspaces`, `folders`, `boards`, `automation_rules`,
  `domain_events`, `feedback`, `notifications`, `api_tokens`, `webhooks`,
  `board_imports`, `board_exports`, `item_links`, `audit_log`,
  `account_security_policies`, `account_settings`, `sso_connections`, `sso_domains`,
  `sso_login_states`, `scim_tokens`, `scim_external_ids`, `installed_packs`
  (migration 0015), `idempotency_keys` (migration 0018), `board_forms` (migration 0019) (+ `accounts`,
  `templates`).
- Tables that got a denormalised `account_id` (backfilled, `NOT NULL`, set by
  a `BEFORE INSERT OR UPDATE OF <parent key>` trigger from the parent, so
  application inserts are unchanged and policies are a plain equality, with
  no join on the hot path): from the board — `items`, `groups`, `columns`,
  `board_views`, `board_members`, `board_team_members`, `board_favorites`,
  `recent_visits`, `board_agile_settings`, `status_workflows`, `sprints`,
  `item_ranks`, `releases`, `item_status_history`, `automation_runs`,
  `updates`, `activity_log`; from the item — `column_values`,
  `sprint_scope_changes`, `item_fix_versions`, `time_entries`; `files`
  (board, else item, else update); `workspace_members` (workspace),
  `team_members` (team), `update_reactions` / `update_bookmarks` (update),
  `webhook_deliveries` (webhook). The trigger's parent lookup is itself under
  RLS, so a row can only be attached to a parent in the caller's account.
  The column is deliberately not in the Drizzle schema: the database owns it.
  **Bulk exception (migration 0020):** board duplication copies items, cells
  and updates with `INSERT … SELECT` and supplies `account_id` itself after
  `set_config('dayflow.bulk_account_id', <account>, true)`; the board/item
  triggers skip the parent lookup for an INSERT whose `account_id` equals
  that transaction-local setting. `WITH CHECK` still pins the value to the
  current account, and the bulk path only references parents it created in
  the same transaction (`modules/boards/board-duplicate.service.ts`).
- `board_duplications` (migration 0020) has its own `account_id` and the
  standard policies; the `boards.duplicate` job runs in `runAsAccount`.
- Not tenant-scoped (no RLS): global identity and auth infrastructure —
  `users`, `user_profiles`, `otp_codes`, `otp_throttle`, `telegram_logins`, `refresh_tokens`,
  `user_sessions`, `user_mfa`, `mfa_recovery_codes`, `password_history`,
  `sso_handoff_codes`, `notification_prefs`, `device_tokens` — plus the
  `jobs` queue, ephemeral `board_presence` and `rate_limit_buckets`
  (opaque keys with hashed IPs for unauthenticated rate limits; no tenant data).
- The migration role (table owner) has an explicit `owner_maintenance`
  allow-all policy so migrations and `DB_RLS=off` deployments keep working;
  the API in `enforce` mode connects as `dayflow_app` (no ownership, no
  `BYPASSRLS`) and refuses to start otherwise.

### Tenant context (`src/db/tenant-scope.ts`, `src/db/rls-pool.ts`)

The app pool is wrapped so every query runs in a transaction that first sets
`app.account_id` / `app.rls_bypass` **transaction-locally** from an
`AsyncLocalStorage` scope:

- a plain `pool.query` becomes `BEGIN; set_config(…)` (one round trip),
  the statement, then `COMMIT`;
- a Drizzle transaction gets the settings appended to its own `BEGIN`
  (no extra round trip). Nested transactions are savepoints as before.

Why per checkout rather than one transaction per request: it is the only
option that is correct on node-postgres, a direct Neon connection *and* the
Neon pooler (PgBouncer transaction mode drops session state, so a session
`SET` could even leak to another client), and it changes nothing else:
parallel queries keep their own connections, no connection is held across
S3/mail calls, a failed statement does not abort the rest of the request,
and `EventsService.transaction()`'s outbox and after-commit hook are
untouched (the concerns that blocked the earlier per-request design).

Scopes:

- **HTTP**: `tenantScopeMiddleware` opens an empty scope (no tenant rows);
  `JwtAuthGuard` (sessions and API tokens) and `ScimAuthGuard` bind the
  authenticated account.
- **Background**: `runAsAccount(id, fn)`, `runWithoutTenant(reason, fn)`
  (global tables only) and `withRlsBypass(reason, fn)`.
- A query with **no scope at all** throws (`outside a tenant scope`), so a
  new entrypoint that forgot one fails loudly instead of silently reading
  nothing.

### Bypass paths (all named; counted in `db_rls_bypass_total{reason}`)

Route-level `@RlsBypass(reason)` (the handler does its own checks, as before):

| Reason | Routes | Why |
|---|---|---|
| `auth.otp`, `auth.signup`, `auth.login`, `auth.refresh`, `auth.logout` | `POST /v1/auth/otp/*`, `signup/complete`, `login/*`, `refresh`, `logout` | precede an account: resolve users and memberships across accounts, create accounts |
| `auth.telegram` | `/v1/auth/telegram/start`, `callback`, `exchange` | precede an account: resolve the user a Telegram identity is linked to |
| `auth.switch-account` | `POST /v1/auth/switch` | reads the caller's membership in the *target* account |
| `sso.login`, `sso.metadata` | `/v1/auth/sso/start`, `oidc/callback`, `saml/:accountId/acs`, `saml/:accountId/metadata`, `exchange` | domain-to-account discovery, IdP callbacks before a session exists |
| `invite.page`, `invite.accept` | `GET /invite/:token`, `POST /v1/invitations/accept` | the invitation belongs to an account the user is not (yet) in |
| `files.capability-url` | `GET /v1/files/:id/content` | unauthenticated capability URL (122-bit id) |
| `files.version-capability-url` | `GET /v1/files/:id/versions/:versionId/content` | unauthenticated capability URL (file id + 122-bit version id, both must match) |

Call-site `withRlsBypass(reason, …)`:

| Reason | Where | Why |
|---|---|---|
| `api-token.lookup` | `ApiTokensService.authenticate` | the token names its account |
| `scim.token-lookup` | `ScimAuthGuard` | the SCIM token names its account |
| `forms.public-token` | `FormsService.loadPublic` (`/f/<token>`, `/v1/public/forms/:token/**`, `/v1/forms/:token/submissions`) | the share token names its form and account; the rest of the request runs under `runAsAccount(form.accountId)` |
| `settings.public-branding` | `SettingsService.publicBranding` (`GET /v1/public/accounts/:slug/branding`) | slug → account lookup only; the settings read runs under `runAsAccount` |
| `jobs.worker` | `JobsService.drain` (inline worker, `worker.ts`, cron drain endpoint) | the queue spans accounts; event subscribers are narrowed back with `runAsAccount(event.accountId)` |
| `idempotency.purge-scan` | `IdempotencyService.purgeExpired` (hourly `idempotency.purge` job) | lists accounts with expired idempotency keys; the deletes run per account under `runAsAccount` |
| `realtime.fan-out`, `realtime.catch-up` | `EventStream` | loads NOTIFY'd events of every account; the gateway then fans out per account under `runAsAccount` |

Not a bypass but outside requests: WebSocket subscribe/unsubscribe/close run
under `runAsAccount(conn.auth.accountId)`; presence heartbeats under
`runWithoutTenant`. Migrations run as the owner. The LISTEN connection runs
no table queries.

Adding a bypass needs the same review as a sweep exclusion; prefer wrapping
the one query that needs it.

### Tests

- `test/integration/row-level-security.int.ts` proves the database, not the
  app, blocks access: as `dayflow_app` with A's context, deliberately
  unfiltered `select/update/delete` see none of B's rows, inserting B-tagged
  rows (or children under B's board) fails, no context sees nothing, and only
  the explicit bypass sees everything. It also checks that every table
  carrying `account_id` (except the listed auth tables) has RLS enabled,
  forced and a policy, so a new tenant table without a policy fails CI.
- The whole integration suite, including the cross-tenant sweep, runs with
  `DB_RLS=enforce` as `dayflow_app` (`INT_DB_RLS=off` runs it the old way).

### Overhead

Per query outside a transaction: one extra round trip for `BEGIN; set_config`
and, for writes, one for `COMMIT` (a plain `SELECT`'s `COMMIT` is queued on
the connection and not waited for). Transactions: none. Policies are a plain
equality on a column already in the row (no joins); inserts into child
tables pay one primary-key lookup in the `account_id` trigger.

Measured on a Windows dev machine against the embedded Postgres (localhost,
noisy: other suites were running in parallel), 150 sequential requests each
after warm-up, ms/request, `off` → `enforce`:

| Endpoint | first pair (COMMIT always awaited) | second pair (read COMMIT deferred) |
|---|---|---|
| `GET /v1/boards/:id` | 27.4 → 42.9 | 19.4 → 20.5 |
| `GET /v1/workspaces` | 9.2 → 15.9 | 8.8 → 6.5 |
| `POST /v1/boards/:id/items` | 39.6 → 57.3 | 24.1 → 22.3 |

Integration suite: 240.5 s enforced vs 303.3 s off (run-to-run noise is
larger than the RLS cost). On a hosted database the cost scales with the
round-trip time: expect roughly +1 RTT per read query and +2 per
non-transactional write.

### Not covered (yet)

- `users`/`user_profiles` are global: a missed membership filter could still
  expose another account's member names/emails. A membership-based policy
  is possible but changes behaviour for former members' authored content.
- Bypassed routes (sign-in, SSO, invitations) and generic job handlers
  (email, webhook delivery, imports/exports, maintenance) still rely on
  application checks alone.
- A bypass started inside an already open transaction does not widen it
  (settings are fixed at `BEGIN`); wrap the transaction instead.
