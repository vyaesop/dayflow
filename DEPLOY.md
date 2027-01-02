# Deploying Dayflow

The API ships two ways from the same code:

| | **Serverless** (Vercel, today) | **Long-running** (Docker: Fly.io, Compose, any VM) |
|---|---|---|
| Entry point | `apps/api/api/index.js` → `dist/serverless.js` | `apps/api/dist/main.js` (+ `apps/api/dist/worker.js`) |
| WebSockets (`/v1/realtime`) | **No** — functions cannot hold an upgraded socket; clients fall back to 25s polling with a banner | Yes |
| Background worker, `@Cron` jobs | **No** — no process outlives a request; housekeeping needs platform crons | Yes — `worker` process + in-process schedules |
| Postgres `LISTEN/NOTIFY` | **No** — nothing stays connected to listen | Yes, over a **direct, non-pooled** connection (see below) |
| Rate limiting | Per-instance memory → effectively unenforced | Per-instance memory; correct with one API instance, needs shared storage beyond that |
| File storage | Must be `STORAGE_DRIVER=s3` (`/tmp` is per-instance and ephemeral) | `s3` recommended; `local` works with one instance + a persistent volume |
| Graceful shutdown | Platform-managed | Readiness drain → in-flight requests finish → DB pool closes (see below) |
| Cold starts | Yes (Nest boot per new instance) | No |
| Ops cost | Lowest | One always-on machine for the API and one for the worker |

**Recommendation:** run production on the long-running target. Serverless
stays supported as a degraded mode (no realtime, no worker), and its config
(`apps/api/vercel.json`) is unchanged.

---

## Database URLs: pooled vs direct

Neon (and any PgBouncer setup) gives two connection strings:

- **Pooled** (`…-pooler.<region>.aws.neon.tech`) — transaction-mode pooling.
  Great for many short queries; **cannot** hold session state: no `LISTEN`,
  no session advisory locks, no long-running `pg_dump` transaction.
- **Direct** (same host without `-pooler`) — a real Postgres session.

| Variable | Use | Value on a long-running host |
|---|---|---|
| `DATABASE_URL` | API + worker queries | pooled URL (or a plain Postgres URL) |
| `DIRECT_DATABASE_URL` | migrations, backups, the worker's `LISTEN/NOTIFY` connection | **direct** URL |
| `DB_LIVE_URL` | hosted override that wins over `DATABASE_URL` everywhere (dev convenience) | leave **unset** in containers |

Precedence (identical in `scripts/migrate.ts` and `scripts/backup.mjs`):
`DIRECT_DATABASE_URL` → `DB_LIVE_URL` → `DATABASE_URL`; blank values count as
unset, and neither script falls back to localhost.

> Local development and tests must never touch the hosted database: run
> anything database-related with `DB_LIVE_URL=` (empty) and `DATABASE_URL`
> pointing at `npm run db:local` or the integration harness.

## Database roles and row-level security (`DB_RLS`)

Postgres row-level security (RLS) is a backstop under the application's own
tenant checks: with `DB_RLS=enforce`, a query that forgot its `account_id`
filter still only sees the signed-in account's rows
([docs/security/tenant-isolation.md](docs/security/tenant-isolation.md)).
It needs two roles:

| Role | Used by | Properties |
|---|---|---|
| **owner** (e.g. `neondb_owner`) | migrations, backups (`DIRECT_DATABASE_URL`), the `LISTEN` connection | owns the tables; has an explicit allow-all `owner_maintenance` policy |
| **`dayflow_app`** | API + worker queries (`DATABASE_URL`) | `LOGIN`, not superuser, `NOBYPASSRLS`, owns nothing; data privileges only |

`DB_RLS` (default `off`) must match `DATABASE_URL`: `off` with the owner,
`enforce` with `dayflow_app`. With `enforce` the API refuses to start if its
role is a superuser, has `BYPASSRLS`, or owns the tables. The policies are
installed by migration `0014_row_level_security` either way — as the owner
they are a no-op, so the migration is safe to deploy before the switch.

### Rollout

1. **Deploy with `DB_RLS=off`** (the default). The migration adds
   `account_id` to child tables (backfilled; kept by triggers) and installs
   the policies; nothing changes for the running app.
2. **Create the app role** once, as the owner (Neon: *Roles → New role*, or SQL):

   ```sql
   CREATE ROLE dayflow_app LOGIN PASSWORD '<strong secret>' NOSUPERUSER NOBYPASSRLS NOCREATEDB NOCREATEROLE;
   ```

3. **Grant data access**: run migrations once more with `DB_APP_ROLE=dayflow_app`
   (`DIRECT_DATABASE_URL=… DB_APP_ROLE=dayflow_app npm run db:migrate -w @dayflow/api`;
   on Fly/Compose add `DB_APP_ROLE` to the migrate step's env and keep it
   there, so every later migration re-grants). This grants
   `SELECT/INSERT/UPDATE/DELETE` on all tables, sequence usage, and default
   privileges for tables created later.
4. **Stage it**: point a staging API + worker at the app role
   (`DATABASE_URL=postgres://dayflow_app:…@…-pooler…/neondb`) with
   `DB_RLS=enforce`; run the integration suite (it always runs enforced) and
   click through sign-in, invitations, SSO, SCIM and webhooks.
5. **Flip production**: set `DATABASE_URL` (app role) and `DB_RLS=enforce`
   on the API and the worker together and roll out. Keep
   `DIRECT_DATABASE_URL` on the owner role.
6. **Watch** `db_rls_bypass_total{reason}` (every bypass entry by name) and
   errors mentioning `row-level security` or `outside a tenant scope`.

**Rollback:** set `DB_RLS=off` and `DATABASE_URL` back to the owner URL;
no schema change is needed. Cost: each query outside a transaction becomes
`BEGIN; set_config…` + query + `COMMIT` on the same connection (+2 round
trips); transactions add none.

---

## The container image

`apps/api/Dockerfile` (build from the repo root — npm workspaces need the root lockfile):

```bash
docker build -f apps/api/Dockerfile -t dayflow-api .
```

- Multi-stage: `npm ci` + `tsc` in the build stage; the runtime stage installs
  production dependencies only (`npm ci --omit=dev`) and copies `dist/`,
  `dist-scripts/migrate.js` (a compiled `scripts/migrate.ts`, so migrating
  needs no dev tools) and the `drizzle/` migrations.
- Runs as the unprivileged `node` user. `HEALTHCHECK` hits `/healthz`.
- One image, three commands:
  - `node apps/api/dist/main.js` — API (default)
  - `node apps/api/dist/worker.js` — background worker
  - `node apps/api/dist-scripts/migrate.js` — migrations (one-shot)

### Docker Compose (single host)

`docker-compose.prod.yml` runs `postgres`, a one-shot `migrate`, `api` and `worker`:

```bash
cp apps/api/.env.example .env.prod      # fill in JWT_SECRET, RESEND_API_KEY, S3_*, …
POSTGRES_PASSWORD=… docker compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

`api` and `worker` start only after `migrate` exits successfully. Put a TLS
proxy (Caddy, Traefik, a cloud LB) in front of port 4000.

### Fly.io

`fly.toml` is the reference platform config. Fly over Render because: the API
and worker are **process groups of one image in one file**; `release_command`
runs migrations once per deploy on the new image *before* any machine is
replaced (a failing migration aborts the rollout); `kill_signal`/`kill_timeout`
line up with the graceful-shutdown settings; and machines can be placed in the
Neon project's region. (Render's `render.yaml` would also work — web service +
background worker + `preDeployCommand` — but needs two service definitions
building the same image, and its managed Postgres would replace Neon.)

```bash
fly launch --no-deploy --copy-config
fly secrets set JWT_SECRET=$(openssl rand -base64 48) APP_ENCRYPTION_KEY=$(openssl rand -base64 32) RESEND_API_KEY=… \
  DATABASE_URL='postgresql://…-pooler…/neondb?sslmode=require' \
  DIRECT_DATABASE_URL='postgresql://…/neondb?sslmode=require' \
  S3_BUCKET=dayflow-files S3_ENDPOINT=https://<account>.r2.cloudflarestorage.com \
  S3_ACCESS_KEY_ID=… S3_SECRET_ACCESS_KEY=… METRICS_TOKEN=$(openssl rand -hex 24) \
  CORS_ORIGINS=https://app.example.com PUBLIC_BASE_URL=https://api.example.com
fly deploy
fly scale count api=1 worker=1
```

Keep **one** `api` machine until realtime fan-out and rate limiting have a
shared backend (Postgres `LISTEN/NOTIFY` for realtime is being added; the
throttler is still in-memory).

---

## Migrations

Schema changes ship as SQL files in `apps/api/drizzle/`, generated locally:

```bash
cd apps/api
DB_LIVE_URL= DATABASE_URL=postgres://dayflow:dayflow@127.0.0.1:5433/dayflow npx drizzle-kit generate
```

Deploying a release that contains migrations:

1. **Back up** (see below) — `npm run db:backup -w @dayflow/api` with
   `DIRECT_DATABASE_URL` set — or note the current time for Neon point-in-time restore.
2. **Migrate** with the direct URL, before new code serves traffic:
   - Fly: automatic (`release_command`).
   - Compose: automatic (`migrate` service).
   - By hand: `DIRECT_DATABASE_URL=… npm run db:migrate -w @dayflow/api`.
3. **Roll out** the new image. During a rolling deploy old and new code share
   the migrated schema, so migrations must be backwards compatible
   (expand → deploy → contract): add columns nullable or with defaults, drop
   columns only in a later release once no running code reads them.
4. Watch `/readyz`, error rate in Sentry and `http_server_request_duration_seconds`.

Never run `drizzle-kit push` against production — it bypasses the migration history.

---

## Object storage (S3 / Cloudflare R2)

`STORAGE_DRIVER=s3` stores attachments and avatars in a private bucket.

- **Uploads** through `POST /v1/files` (multipart) go API → bucket; the body is
  held in memory up to the 15MB limit and never touches local disk.
- **Downloads** keep the stable app URL `/v1/files/:id/content`, which answers
  `302` to a presigned GET valid for `S3_PRESIGN_TTL_SEC` (default 5 min). The
  serving policy is baked into the signature as response-header overrides:
  allowlisted raster images render `inline` with their own type; everything
  else is `application/octet-stream` + `Content-Disposition: attachment`. The
  redirect carries `X-Content-Type-Options: nosniff` and `Cache-Control: no-store`.
  S3/R2 cannot add `nosniff` to the object response itself; the forced
  `octet-stream`/`attachment` pair already prevents rendering, and content is
  served from the bucket's origin, not the API's. To add `nosniff` there too,
  use an R2 custom domain with a Response Header Transform Rule (or a
  CloudFront response-headers policy).
- **Direct uploads** (`S3_DIRECT_UPLOADS=true`): `POST /v1/files/uploads`
  `{fileName, mimeType, sizeBytes, itemId?|updateId?, columnId?}` checks
  permissions and returns `{url, method: "PUT", headers, uploadToken, fileId}`.
  The client PUTs the bytes with exactly those headers (the content type is
  signed), then calls `POST /v1/files/uploads/finalize {uploadToken}`. Finalize
  HEADs the object and rejects (and deletes) anything whose size or type
  differs from the declaration or exceeds 15MB, re-checks permissions, then
  moves it from `pending/` to its final key and records it. Finalize is
  idempotent.

Bucket setup:

1. Create a **private** bucket (no public access). For R2:
   `S3_ENDPOINT=https://<account-id>.r2.cloudflarestorage.com`, `S3_REGION=auto`,
   and an R2 API token scoped to the bucket (Object Read & Write). For AWS:
   leave `S3_ENDPOINT` empty, set `S3_REGION`, and grant
   `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject` on `arn:aws:s3:::<bucket>/*`.
2. Add a lifecycle rule expiring objects under `<S3_KEY_PREFIX>/pending/` after
   1 day — direct uploads that are never finalized land there.
3. For direct uploads from the web app, allow CORS `PUT` (and `GET` for
   downloads) from your `CORS_ORIGINS`, with allowed header `content-type`.
   Native apps need no CORS.

Moving existing local files to the bucket: storage keys are the same under
both drivers (`<accountId>/<fileId><ext>`), so copy the upload directory
under the key prefix, then switch the driver:

```bash
aws s3 sync ./.uploads s3://dayflow-files/prod/ --endpoint-url "$S3_ENDPOINT"
```

(Rows written on a Windows dev box before this change may hold `\`-separated
keys; those only matter if you migrate dev data.)

---

## Telegram login

1. In Telegram, open the **@BotFather** mini app, create or pick your bot, and
   open **Login Widget**. It shows a **Client ID** and **Client Secret**.
2. Under **Allowed URLs** add `<PUBLIC_BASE_URL>/v1/auth/telegram/callback`.
3. Set `TELEGRAM_CLIENT_ID` and `TELEGRAM_CLIENT_SECRET` on the API. The button
   appears once both are set (`GET /v1/auth/providers`).
4. Web app only: its origin must be in `CORS_ORIGINS`; the browser returns to
   `<origin>/#/telegram/callback`.

Keep the bot: Telegram identities are tied to it, so with a different bot people
may have to confirm their email again.

## Push notifications

Optional: without these values the apps work and simply do not send push.

1. Create a Firebase project and add an Android app (and an iOS app) with the
   bundle ids of `apps/mobile`.
2. API: in Project settings → Service accounts, generate a private key and set
   `FCM_SERVICE_ACCOUNT` to the JSON, raw or base64. Keep it secret.
3. App: build with `--dart-define=FIREBASE_API_KEY=…`, `FIREBASE_APP_ID=…`,
   `FIREBASE_SENDER_ID=…` and `FIREBASE_PROJECT_ID=…`. The app id differs per
   platform. These are not secret.
4. iOS: upload an APNs key to Firebase and add the Push Notifications capability
   in Xcode; both need a paid Apple developer account.

Push goes out through the job queue, so jobs must be running, and respects each
person's push setting. Phones only; there is no web push.

## SSO from the web app (`SSO_RETURN_URLS`)

The browser comes back to `<origin>/#/sso/callback`, so allow
`https://<origin>/#/sso/`. The phone apps' `dayflow://sso/callback` is always
allowed.

## Client addresses behind a proxy (`TRUST_PROXY`)

Rate limits, IP allowlists and the audit log use the client's address. Behind a
proxy the API must be told how many hops to skip, or every user appears to be
the proxy and shares one rate limit.

| Setup | `TRUST_PROXY` |
|---|---|
| Fly.io (`fly.toml` sets it; Fly appends the app's own IP to `X-Forwarded-For`) | `2` |
| Compose behind one TLS proxy (the default there) | `1` |
| No proxy, clients connect directly | `false` |

Too high a number lets clients forge their address. After the first deploy,
check that *Your address* under Admin → Security shows your real IP.

## Observability

- **Request ids** — every response carries `X-Request-Id` (a well-formed
  incoming one is kept, anything else replaced by a UUID); error bodies include
  `requestId`; every log line written during the request carries it.
- **Logs** — one JSON object per line in production (`LOG_FORMAT=json`):
  `{time, level, msg, context, requestId, stack?}`. Readable text in development.
- **Metrics** — `GET /metrics` (Prometheus text): `http_server_request_duration_seconds`
  by `method`, `route` (template, e.g. `/v1/boards/:id`), `status_code`;
  `db_pool_connections`, `db_pool_connections_idle`, `db_pool_requests_waiting`;
  standard `process_*`/`nodejs_*` metrics. Set `METRICS_TOKEN` in production:

  ```yaml
  scrape_configs:
    - job_name: dayflow-api
      scheme: https
      metrics_path: /metrics
      authorization: { type: Bearer, credentials: <METRICS_TOKEN> }
      static_configs: [{ targets: ['api.example.com'] }]
  ```
- **Errors** — `SENTRY_DSN` enables Sentry for 5xx errors. Events carry the route
  template, method, status, request id and user id only — the SDK runs with no
  default integrations, and a `beforeSend` scrubber strips bodies, cookies,
  query strings and non-allowlisted headers as a backstop. Probe failures
  (`/readyz` 503s) are never reported.
- **Probes** — `/healthz` is liveness (process up; no database call — a
  Postgres blip should not restart containers). `/readyz` is readiness
  (database answers within 5s, and the instance is not draining). Point load
  balancers at `/readyz`, container restarts at `/healthz`.

## Graceful shutdown

On `SIGTERM` (or `SIGINT`):

1. Realtime sockets close (clients reconnect elsewhere / fall back to polling).
2. `/readyz` starts returning `503`; the process waits `SHUTDOWN_DRAIN_DELAY_MS`
   (use ~5000 behind a load balancer) while still serving, so the LB stops routing here.
3. The HTTP server stops accepting connections and waits for in-flight requests.
4. The database pool closes; queued Sentry events are flushed.
5. If all of that takes longer than `SHUTDOWN_TIMEOUT_MS` (default 15s), the
   process logs it and exits non-zero rather than waiting for a SIGKILL.

Set the platform's kill timeout above drain delay + timeout (`fly.toml`
`kill_timeout = 35s`, Compose `stop_grace_period: 35s`).

---

## Backups & restore

### Logical backups (`scripts/backup.mjs`)

```bash
cd apps/api
DIRECT_DATABASE_URL='postgresql://user:pass@ep-xxx.region.aws.neon.tech/neondb?sslmode=require' \
  npm run db:backup                              # → backups/dayflow-<host>-<db>-<timestamp>.dump
npm run db:backup -- --out /secure/place/pre-0004.dump
npm run db:backup -- --dry-run                   # show target and command only
```

- Same URL precedence as `migrate.ts`; refuses to run without an explicit URL.
- Prefer the **direct** URL: `pg_dump` holds one long transaction, which a
  transaction pooler may cut off.
- Custom format (`-Fc`, compressed), without owners or grants, so it restores
  into any database. The password is passed via `PGPASSWORD`, never argv.
- Needs `pg_dump` with a major version ≥ the server's (`postgresql-client-17` for Neon on 17).
- `backups/` is git-ignored. Encrypt and ship dumps off the machine
  (e.g. `age`/`gpg` + a separate bucket); a backup sitting next to the database is not a backup.

### Restore runbook

1. **Stop writes.** Scale the worker to 0 and either scale the API to 0 or put
   it behind a maintenance response. Note the time.
2. **Restore into a fresh database**, never over the live one:

   ```bash
   createdb "$RESTORE_URL"              # or create a new Neon branch/database
   pg_restore --no-owner --no-acl --exit-on-error --jobs=4 \
     --dbname="$RESTORE_URL" backups/dayflow-….dump
   ```
3. **Verify** before switching: migrations table matches the deployed release
   (`select count(*) from drizzle.__drizzle_migrations`), row counts of
   `accounts`, `boards`, `items`, `files` look right, and the API boots against it
   with `/readyz` green.
4. **Switch** `DATABASE_URL` / `DIRECT_DATABASE_URL` to the restored database
   (`fly secrets set …` restarts machines), then scale the worker back up.
5. **Files** are not in the dump. With S3, enable bucket versioning (R2:
   object lifecycle + a periodic `rclone sync` to a second bucket) if you need
   to restore deleted attachments; database rows and objects share keys, so a
   restored row whose object is gone returns `404 File content is missing`.
6. Keep the old database until the restore has been confirmed for a few days.

### Neon point-in-time restore

Neon keeps a write-ahead-log history for each branch (the retention window
depends on the plan — check *Project settings → Storage → History retention*).
Within that window you can recover to any moment without a dump:

- **Inspect first:** create a branch *from a point in time* (Console →
  Branches → Create branch → "Past data", or
  `neonctl branches create --parent main@2026-11-01T10:15:00Z`) and point a
  staging API or `psql` at it to confirm it holds what you need.
- **Restore in place:** Console → Branches → `main` → *Restore* to a timestamp.
  Neon keeps the pre-restore state as a backup branch automatically, so the
  operation is reversible. Connection strings do not change; the API's pool
  reconnects on its own (in-flight queries fail once).

Logical dumps remain useful alongside PITR: they outlive the retention window,
survive the loss of the Neon project, and move data between providers.

---

## Mobile release notes

- **Crash reporting:** pass `--dart-define=SENTRY_DSN=https://<key>@<org>.ingest.sentry.io/<project>`
  (optional `SENTRY_ENVIRONMENT`, `SENTRY_RELEASE`). Uncaught framework,
  platform and zone errors are logged in debug builds and sent as Sentry
  envelopes over the existing HTTP client — no extra pub dependency, no user
  data, at most 30 events per session. The reporter sits behind
  `ErrorReporter` (`lib/core/errors/`), so Crashlytics or `sentry_flutter`
  can replace it in one place.
- **Android signing:** see `apps/mobile/android/RELEASE_SIGNING.md`. Without
  `android/key.properties`, release builds use the debug key and Gradle prints
  a warning banner.

## Environment reference (operations)

| Variable | Default | Purpose |
|---|---|---|
| `STORAGE_DRIVER` | `local` | `local` disk or `s3` bucket |
| `UPLOAD_DIR` | `<repo>/.uploads` (`/data/uploads` in the image) | Local driver root |
| `S3_BUCKET` | — | Bucket name (required for `s3`) |
| `S3_REGION` | `auto` | AWS region; `auto` for R2 |
| `S3_ENDPOINT` | — | Non-AWS endpoint (R2, MinIO) |
| `S3_ACCESS_KEY_ID` / `S3_SECRET_ACCESS_KEY` | — | Static credentials (both or neither; else the AWS default chain) |
| `S3_FORCE_PATH_STYLE` | `false` | Path-style URLs (MinIO, local emulators) |
| `S3_KEY_PREFIX` | — | Key namespace inside the bucket |
| `S3_PRESIGN_TTL_SEC` | `300` | Presigned URL lifetime (30–3600) |
| `S3_DIRECT_UPLOADS` | `false` | Enable presigned PUT uploads + finalize |
| `TRUST_PROXY` | unset | Proxy hops to skip when reading the client address (see above) |
| `TELEGRAM_CLIENT_ID` / `TELEGRAM_CLIENT_SECRET` | — | Telegram login (both or neither) |
| `FCM_SERVICE_ACCOUNT` | — | Push notifications (off when unset) |
| `BILLING_MODE` | `off` | `demo` turns on plans and limits with a checkout that takes no money (`docs/api/billing.md`) |
| `BILLING_CURRENCY` / `BILLING_PRICE_MONTH` / `BILLING_PRICE_YEAR` | `USD` / `900` / `9000` | Price per seat, in the minor unit |
| `SSO_RETURN_URLS` | — | Web URLs an SSO login may return to |
| `LOG_FORMAT` | `json` in production, else `text` | Log line format |
| `METRICS_TOKEN` | — | Bearer token required by `/metrics` |
| `SENTRY_DSN` / `SENTRY_ENVIRONMENT` | — / `NODE_ENV` | Server error reporting |
| `APP_VERSION` | — | Optional release name attached to Sentry events |
| `SHUTDOWN_DRAIN_DELAY_MS` | `0` | Readiness-fail period before closing the listener |
| `SHUTDOWN_TIMEOUT_MS` | `15000` | Hard deadline for graceful shutdown |

## Web app (PWA)

Build the client with `flutter build web --release --dart-define=API_BASE_URL=…`
then `node tool/pwa_postbuild.mjs` (in `apps/mobile`), and deploy `build/web`.
Serve `index.html` and `sw.js` with `Cache-Control: no-cache` so a deploy is
noticed (the app then offers "A new version is available — Reload"); other
files may be cached. See `docs/architecture/offline.md`.
