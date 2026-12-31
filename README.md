# Dayflow

A work-management app in the spirit of monday.com — boards, groups, typed columns,
workspaces, and multi-account teams. Flutter client, NestJS + Postgres API.

> Dayflow is an independent product with its own name, mark, and palette. It borrows
> the *interaction model* of board-based work management, not any competitor's branding.

## Layout

```
dayflow/
├─ apps/
│  ├─ api/          NestJS 11 + Drizzle ORM + Postgres
│  └─ mobile/       Flutter client (iOS · Android · web · desktop)
├─ packages/
│  └─ contracts/    Shared TypeScript request/response types
└─ docker-compose.yml   Local Postgres
```

## Prerequisites

- Node 20+
- Flutter 3.38+ (Dart 3.12+)
- No database install needed — `db:local` runs a project-local Postgres

## Running it

**1. Database**

```bash
npm install
npm run db:local              # embedded Postgres on :5433, data in .pgdata
npm run db:migrate            # apply schema (separate terminal)
```

`db:local` keeps running; leave it in its own terminal. If you would rather use
Docker or a hosted Postgres, `docker compose up -d` starts one on :5432 — point
`DATABASE_URL` in `apps/api/.env` at whichever you choose.

To run against a hosted database (e.g. Neon), set `DB_LIVE_URL` in
`apps/api/.env` to the pooled connection string — the API, migrations, and
seeds all prefer it over `DATABASE_URL` when it is set.

**2. API**

```bash
npm run api:dev               # http://localhost:4000, Swagger at /docs
```

In development the OTP endpoints echo the verification code back as `devCode`
(and log it), so you can complete signup without a configured mail provider.
Set `RESEND_API_KEY` in `apps/api/.env` to send real email; `devCode` is
suppressed when `NODE_ENV=production`, and production refuses to boot without a
mail key so email can never silently no-op. Set `PUBLIC_BASE_URL` to the API's
public https origin so invite emails link to the hosted landing page
(`/invite/<token>`) instead of a raw deep link.

**3. Client**

```bash
cd apps/mobile
flutter run                                  # picks a connected device
flutter run -d chrome --web-port=5173        # or the browser
```

The client resolves the API origin per platform — `10.0.2.2` on the Android
emulator, `localhost` elsewhere. Override it explicitly:

```bash
flutter run --dart-define=API_BASE_URL=https://api.example.com
```

## What works today

**Auth & accounts**
- Email OTP sign-up and log in (6-digit code, 30s resend cooldown, rate limited)
- Telegram log in (OpenID Connect): the first time, the user proves an email
  address with a code, which links the two; afterwards Telegram alone is enough
- Password log in, argon2id hashed, with a fallback to one-time codes
- JWT access tokens (15 min) + rotating refresh tokens (30 days) with
  reuse detection — a replayed refresh token revokes the family
- Multiple accounts per email, account picker at login, in-app account switcher
- Session restore on cold start; single-flight refresh on 401
- Identity & security (API, see `docs/api/security.md`): per-account SSO (OIDC
  and SAML 2.0) with DNS-verified domains, JIT provisioning and enforcement;
  SCIM 2.0 provisioning; TOTP 2FA with recovery codes and a require-2FA
  policy; session list/revoke; password policy (history, optional HIBP);
  IP allowlists; an append-only, exportable security audit log

**Onboarding**
- Three persona questions (`I'm here for…`, `I want to manage…`, `I mainly work on…`)
- Account + workspace + starter board seeded from the answers
- Notification ask, confetti finish, setup checklist that tracks real progress

**Home**
- Greeting, setup-progress ring, favorites, recently visited, workspaces
- Board favoriting (optimistic, reconciled against the server)
- Visit tracking feeding "recently visited"

**Boards**
- Editable table view: create/rename/duplicate/archive/delete items, inline "add item"
- 21 column types — status, people, date, timeline, text, long text, number
  (unit, decimals, summary mode), checkbox, dropdown, tags, link, email, phone,
  location, files, rating, vote, plus the read-only Item ID, Creation log,
  Last updated and Auto number — every value validated server-side per type
- Subitems (one level) with their own column set, nested under the parent row
  with a "N subitems · M done" roll-up; parents carry their subitems through
  duplicate, move, archive and restore
- Saved views per board: named Table / Kanban / Calendar / Dashboard views that
  store filters, multi-column sort, hidden and reordered columns and
  conditional colours; one default view; a shared TS/Dart filter engine keeps
  the CSV export and the app in agreement
- Advanced filter builder ("Where column · condition · value", And/Or, date
  presets, dynamic "Me"), sort sheet, column visibility/reorder sheet and
  conditional colouring (cell or row) on top of Quick Find and quick filters
- Column summary footers per group: sums/averages, rating averages, status
  batteries, checkbox counts, people counts, date ranges
- Groups: add, rename, recolor, collapse, reorder, delete (never the last one)
- Batch actions: select many items and set status, assign, move, duplicate,
  archive or delete them in one transactional request
- Archive (indefinite) and Trash (purged after 30 days) for boards and items,
  with an Archive & trash screen to restore or delete permanently
- Move an item to another board with a column-mapping preview (same-named
  columns keep their values, the rest is listed as lost); duplicate a board
  (structure / items / items + updates; set-based, and boards over 2,000 items
  are copied by a background job — `202 {jobId, boardId}`, progress at
  `GET /v1/boards/duplications/:jobId`, a notification when done); save a
  board as an account template
- Drag items to reorder within a group, or move them between groups; fractional
  positions so a reorder writes one row instead of renumbering the list
- Kanban view with drag-and-drop between status lanes
- Board creation from six built-in templates plus the account's own
- Optimistic editing throughout: the UI updates first and rolls back if the
  server rejects the change

**Solution packs (see `docs/api/solution-packs.md`)**
- An organisation's setup as versioned data: workspaces, boards, columns, views and
  dashboards, workflows, automations, teams and a settings fragment, with pack-local
  keys instead of ids. Admins preview (dry run), install (one transaction) and
  upgrade packs, and export workspaces/boards as a pack for the next organisation
  (Settings → Solution packs). The board templates and a generic
  "Government programme / PMO" pack ship as JSON in `apps/api/packs/`.

**Agile (API only so far — see `docs/api/agile.md`)**
- Status workflows (allowed transitions, assignee/owner/required-column
  conditions, initial/done labels) enforced on every status write
- Item types with required columns; Scrum and Kanban templates
- Sprints with a ranked backlog, capacity and carry-over; releases with
  release notes; status history with burndown/burnup, velocity, cumulative
  flow, cycle/lead time and created-vs-resolved reports

**Items**
- Item card with Columns / Updates / Files / Subitems tabs
- Updates: rich text (bold, italic, strike, code, links, lists), threaded
  replies (one level), emoji reactions, bookmarks, inline image and file
  attachments, edit and delete; `@` mention autocomplete notifies account
  members or "Everyone on this board", replies notify the parent author
- Board discussion: an update thread on the board itself
- Board activity log with filters, keyset pagination and a 7-day undo for
  value changes, renames, moves and archives
- Files: upload attachments (15MB cap; local disk or S3/R2 via
  `STORAGE_DRIVER`), image previews, delete; served via unguessable-id URLs so
  image widgets can load them without a bearer token (with S3 the URL
  redirects to a short-lived presigned download)
- Activity log under the Columns tab; every mutation writes an entry

**Motion**
- Motion tokens lifted from monday.com's Vibe design system
  (`--motion-productive-*` 70–150ms, `--motion-expressive-*` 250–400ms, and the
  four Vibe easing curves including the signature overshoot
  `cubic-bezier(0, 0, 0.2, 1.4)`) — see `lib/core/theme/motion.dart`
- Entrance staggers on Home, item cards, updates, files and feeds
- Status pills pop on change and shimmer when the new label counts as done
  (echoing Vibe's label celebration); likes burst; group collapse sweeps with
  AnimatedSize; filter chips and calendar days transition on the standard curve

**Collaboration**
- Invite teammates by email with an admin/member/viewer role; re-inviting an
  address replaces the outstanding invitation rather than piling up rows
- Accept invitations, change roles, remove members; an account always keeps at
  least one admin
- Role enforcement across the API: viewers and guests can read but not write
- People cells offer account members, so assignment works across the team
- Real-time board sync over WebSocket (`/v1/realtime`): items, cells, groups and
  columns update live for everyone viewing a board — including your own other
  devices and tabs; only the app instance that made a change (its
  `X-Client-Id`) is skipped, since it already applied it optimistically.
  Events carry a gapless per-board `seq`, so a reconnecting client resumes
  where it left off (or refetches when too far behind), and fan-out works
  across API instances via Postgres LISTEN/NOTIFY
- Presence: avatars of whoever else has the board open, live
- Optimistic concurrency: renames and cell writes carry the item `version`;
  losing a race answers 409 and the app reloads the item with a short
  "Someone else changed this — reloaded" notice

**Views & filtering**
- Table (editable), Kanban (drag between status lanes), and a month Calendar
  over the board's date column, with a view switcher on the board
- Quick Find bar filters items by name as you type; quick-filter sheet narrows
  by person and status label (reordering pauses while a filter is active)

**My Work, search, notifications, feed**
- My Work aggregates items assigned to you across every board, bucketed into
  overdue / today / this week / later / no date, with "Hide done items" and a
  visible-boards filter as in the design (built on the cross-board query below)
- Full-text search (`GET /v1/search/full`) over items (names and text cells),
  boards, updates, files and people: Postgres FTS with prefix matching on the
  word being typed, accent folding, trigram fuzzy matching for typos, ranked
  and highlighted, filtered by board / workspace / board type, archived items
  on request. `GET /v1/search` keeps its original shape

**Query layer (large boards)**
- Saved-view filters and sorts compile to SQL (`modules/query/view-sql.ts`)
  with the exact semantics of the in-memory engine — a differential
  integration test checks hundreds of random configs against `applyView`
- `GET /v1/boards/:id/items` (or `POST …/items/query`): items through a view or
  inline filters/sort, one group or all, keyset cursors, per-group totals.
  `GET /v1/boards/:id?items=none|auto` returns structure without items; the
  app pages boards above 1,000 items group by group and lets the server filter
- `POST /v1/items/query`: items across every visible board by name, assignee,
  done status, date range, board or workspace, keyset-paged
- Indexes: jsonb GIN on cell values, `(column_id, date)`, a live-items paging
  index, tsvector GINs and trigram GINs. `node -r ts-node/register/transpile-only
  scripts/query-bench.ts` (in `apps/api`) seeds a 50k-item board in a throwaway
  Postgres and prints EXPLAIN timings
- Notification center with All / Unread / I was mentioned / Assigned tabs and
  in-feed search; per-user email/push preference toggles
- Company-wide Update Feed with board filter and bookmarks-only view
- Board CSV export (copies to clipboard in-app, or `GET /v1/boards/:id/export.csv`)

**Offline & unreliable networks (see `docs/architecture/offline.md`)**
- Every authenticated write accepts an `Idempotency-Key`: a retry within 24 h
  replays the stored response instead of writing twice; the same key with a
  different request answers 422 (table `idempotency_keys`, under RLS, purged
  hourly per account)
- The app caches what the user opened (home, My Work, boards and their loaded
  pages, items with updates, notifications, org settings) on the device —
  sembast on a file (Android) or IndexedDB (web) — and shows it at once,
  refreshing in the background; "Offline — showing saved data, last synced
  HH:MM" when there is no connection
- Offline writes (cell edits, item create/rename/move, updates, approval
  actions, files up to 5 MB) queue in an outbox with idempotency keys and
  `expectedVersion`, replay in order with backoff when the link returns, and
  show as pending rows; conflicts and workflow/permission/approval-lock
  rejections become failed changes with the server's reason, to retry or
  discard in the Pending changes sheet
- Device data is per account and user: switching accounts drops the other
  account's cache, logging out wipes everything
- Installable web app (manifest, icons, service worker for the app shell,
  update and install prompts; build with `node tool/pwa_postbuild.mjs` after
  `flutter build web`) and an Android release setup (minSdk 24, HTTPS-only
  release network config, adaptive icon and splash)

**Profile & settings**
- Profile photo upload, name and personal-status editing, change password
  (revokes other sessions), notification preferences, send feedback

**Desktop, tablet & web**
- Window size classes in `lib/ui/layout/breakpoints.dart`: compact `< 600`,
  medium `600–1024`, expanded `≥ 1024` (`DfWindowSize.of(context)`), plus
  `DfAdaptiveBuilder`, `DfMaxWidth` and `DfSidePanelLayout` in
  `lib/ui/layout/adaptive.dart`
- One adaptive shell around every signed-in route (`AdaptiveAppShell`, a
  go_router `ShellRoute` — paths unchanged): phones keep the bottom tabs,
  tablets get a navigation rail, desktop gets a collapsible sidebar (Home, My
  Work, Notifications, Search, Feed, favorites, workspaces and their boards)
  and a top bar
- Board grid on expanded windows: sticky header and item-name column,
  horizontal + vertical scrolling, resizable columns persisted with
  `PATCH /v1/columns/:id {width}`, virtualized rows (thousands of items), hover
  states, right-click item menus, mouse-drag reordering (also across groups),
  and the item card in a right-side panel (`/items/:id` deep links still open
  the full card)
- Keyboard: `/` or Ctrl/Cmd+K search, `?` shortcut list, Esc closes panels and
  dialogs; in the grid arrows move the focused cell, Enter edits, Shift+Enter
  opens the item, Ctrl/Cmd+Enter adds an item below

**Languages**
- English, Spanish, Simplified Chinese and Amharic via `flutter gen-l10n` (ARB
  files in `apps/mobile/lib/l10n/`, ICU plurals/placeholders, `intl` date and
  number formatting through `DfFormat`). Amharic is a machine-assisted first
  pass awaiting native-speaker review — see `docs/l10n/amharic.md`; Ge'ez text
  renders with the bundled Noto Sans Ethiopic (SIL OFL 1.1)
- Core nouns (workspace, board, group, item, subitem, update) always come from
  the organisation's terminology: `context.term` in widgets, `l10n.term` in
  context-less helpers; `test/terminology_leak_test.dart` fails on a
  hard-coded noun
- The profile's `language` picks the locale (falling back to the device
  locale); pick it under Settings → Language, More, or the globe on Welcome

To add a string: add the key to `lib/l10n/app_en.arb` (with an `@key` entry
declaring any placeholders), add the same key to `app_es.arb`,
`app_zh.arb` and `app_am.arb`, run `flutter gen-l10n` (also runs on `flutter run`/`build`),
then use `context.l10n.yourKey`. `test/l10n_test.dart` fails if the files'
keys or placeholders drift apart.

## Verification

```bash
npm run typecheck && npm run lint && npm run api:test    # API — unit tests
npm run test:int -w @dayflow/api                         # API — integration (embedded Postgres, S3 emulator)
cd apps/mobile && flutter analyze && flutter test        # client
```

`npm run test:int` boots a throwaway embedded Postgres on a free port, applies
the migrations and runs the real API as a child process (never touching
`DB_LIVE_URL`). Besides the HTTP flows it covers the event backbone: outbox
rows written atomically with (and only with) their change, job retries and
dead-lettering, the mention email job, realtime delivery to the same user's
second connection but not the originating one, resume with `sinceSeq`,
presence, 409 on a stale `expectedVersion`, and the drain endpoint's auth.
It also runs the view-compiler differential test; set `DIFF_SEED` /
`DIFF_CONFIGS` to reproduce a failure or run more configs.

The realtime gateway also has a manual smoke check against a running API. It
needs two access tokens for the same account:

```bash
npm run realtime:check -w @dayflow/api -- <tokenA> <tokenB> <boardId> <groupId>
```

It asserts that an unauthenticated connection is closed, that a teammate and
the actor's second tab receive `item.created` and `cell.changed` (with `seq`),
and that the connection which made the change receives nothing.

`apps/mobile/test/api_e2e_test.dart` drives the real client stack (Dio, token
store, repositories, models) against a live API across 33 tests: signup by OTP,
board creation from a template, item and cell writes with validation failures,
group and column CRUD, status-label editing, item moves, updates, My Work,
search, board archiving, invitations with their admin guards, refresh-token
rotation with reuse detection, re-login and logout.
It skips itself when no server is listening, so the default run needs nothing
extra. To run only the offline tests:

```bash
flutter test --exclude-tags e2e
```

Note that `POST /v1/auth/otp/request` is rate limited to 5/minute per IP; running
the e2e suite more than twice inside a minute exhausts that budget and the
affected tests report themselves as skipped.

## Not built yet

Timeline/Gantt views and the client UI for item links, dependency, connect
boards, mirror, formula, time tracking and progress columns (the API is done:
see `docs/api/relations.md` and `docs/api/formulas.md`). See `MONDAY_FEATURE_GAP.md` for the full comparison and the
remaining backlog.

Also outstanding:

- **Push delivery.** Notification prefs exist and email delivery works
  (mentions, assignments, replies respect the email toggle), but
  `device_tokens` is unused and nothing is delivered via FCM/APNs — that needs
  a Firebase project.
- **Realtime on serverless.** Fan-out crosses API instances via Postgres
  LISTEN/NOTIFY (see *Events & jobs*), but serverless functions cannot hold a
  WebSocket, so on Vercel clients fall back to polling (25s) with a visible
  notice. Realtime needs a long-running host (and, behind a pooled Neon URL,
  `DIRECT_DATABASE_URL` for LISTEN).
- **Production file storage.** Done: `STORAGE_DRIVER=s3` stores attachments in
  S3/R2 with presigned downloads and optional direct uploads; local disk stays
  the default. See `DEPLOY.md` for deployment (Docker, Fly.io), observability,
  backups and restore.
- **List view.** The mobile table already renders as a list; a distinct
  condensed list view was skipped (a `list` view type is accepted and renders
  as the table).
- **Telegram bot.** "Continue with Telegram" is built (see `DEPLOY.md`,
  *Telegram login*); the button stays hidden until `TELEGRAM_CLIENT_ID` and
  `TELEGRAM_CLIENT_SECRET` are set.
- **Crash reporting.** Wired (API: `SENTRY_DSN`; client:
  `--dart-define=SENTRY_DSN=…`), but needs a Sentry project/DSN to turn on.
- **Release packaging.** Android release signing reads
  `android/key.properties` (see `apps/mobile/android/RELEASE_SIGNING.md`) and
  falls back to the debug key with a warning; a real keystore is still needed
  before a store submission (icons and splash are generated from the Dayflow
  mark by `flutter test tool/generate_icons.dart`).
- **Background sync.** Queued offline writes sync while the app is open, on
  resume and when connectivity returns; there is no background worker yet.
- **WASM web build.** Blocked by `flutter_secure_storage_web` 1.x (dart:html);
  the web build uses CanvasKit/JS.
- **Coach-marks tour, workdocs, audio notes, document scan.** Not started
  (several are deferred to v1.1 in the plan).
- **Server-generated text.** API error messages and server-provided content
  (template names, notification emails) are still English only.
- **Automations UI.** The engine and API are done (see *Automations* below
  and `docs/api/automations.md`); the Flutter screens are not built yet.

Recently closed out (all verified by the e2e suite or manual probes): invite
deep links (`dayflow:///invite/<token>` registered on both platforms, hosted
landing page at `GET /invite/<token>`, hashed tokens at rest, pending-invite
hand-off through signup), the full board-type model end to end (see below),
the widget Dashboard view, notification emails, the support center, product
feedback persistence, the 30-day account-deletion grace flow, a `/healthz`
endpoint, request logging + global error shaping, OTP lockouts that survive
code re-issue, transactional refresh rotation, WS auth via first frame, and
scheduled cleanup jobs for expired tokens/OTPs/invitations.

## Events & jobs

Every mutation writes **domain events** to the `domain_events` outbox in the
same transaction as the change itself, so an event exists exactly when its
change committed. Realtime fan-out, notification emails and anything built
later (automations, webhooks) consume those events; no write path calls the
WebSocket gateway or a mailer inline any more. Postgres is the only
infrastructure — no Redis.

**Recording an event** (inside the write's transaction):

```ts
await this.events.transaction(async (tx) => {
  const [row] = await tx.update(items).set({ … }).where(…).returning();
  await this.events.record(tx, auth, {
    type: 'item.updated', boardId, itemId,
    payload: { itemId, patch: { name: row.name, version: row.version } },
  });
});
```

- Types and payload shapes live in `apps/api/src/modules/events/event-types.ts`
  (`DomainEventPayloads`). Board-scoped events get a **gapless per-board
  `seq`** (`boards.event_seq`, bumped under the board row lock), which is what
  lets realtime clients resume; `account.*` events have no board and no seq.
- `actor` is the request's `AuthContext`: its `clientId` (from the
  `X-Client-Id` header) is stored as `origin_client_id`.
- `events.transaction()` is `db.transaction()` plus an in-process
  after-commit announcement (the fast path on a single instance).

**Subscribing** (from a module's `onModuleInit`):

```ts
this.events.subscribe('automations.evaluate', ['cell.changed', 'item.created'], async (event, ctx) => {
  if (isEventOf(event, 'cell.changed')) { /* event.payload.columnId, .value, .previous */ }
}, { maxAttempts: 8, when: (e) => e.boardId !== null });
```

Each matching subscriber gets its own job (`event:<name>`, payload
`{eventId}`) inserted in the same transaction as the event. Delivery is
**at-least-once and unordered**: a handler can run twice (a worker died after
the side effect) and may see seq N+1 before N, so make it idempotent — key
side effects on `event.id`, or check-then-act on a durable marker as the
notification email does with `notifications.email_sent_at`. `when` is a
cheap synchronous pre-filter; use `'*'` to receive every type. Subscribers
only see events recorded after they registered, and the subscriber name is
the queue name — renaming it orphans queued jobs.

**Jobs.** `JobsService` is a Postgres queue (`jobs` table): `enqueue(tx, queue,
payload, { runAt, dedupeKey, maxAttempts, backoffMs })`, `register(queue,
handler)` and `schedule(queue, { dailyAtUtc: 'HH:MM' } | { everyMs })` for
recurring work. Workers claim due rows with `FOR UPDATE SKIP LOCKED`, retry
failures with exponential backoff (base · 2^(attempt−1), ±20% jitter, capped
at an hour) and park a job as `dead` with its `last_error` once
`max_attempts` is spent. A crashed worker's job is reclaimed when its 5-minute
lock expires. Recurring occurrences are enqueued once across all instances
via their dedupe key; the old `@Cron` housekeeping (auth artifacts, trash,
account deletions) now runs this way, plus a daily purge of outbox events
older than 30 days and finished jobs.

Who runs jobs:

| Host | How |
| --- | --- |
| Long-running API (`npm run dev` / `start`) | In-process worker loop, woken by NOTIFY. `JOBS_WORKER=off` disables it. |
| Dedicated worker | `npm run worker` (`src/worker.ts`; `start:worker` after a build) — same handlers, no HTTP. |
| Vercel / serverless | Vercel Cron calls `GET /v1/internal/jobs/drain` once a day (`vercel.json`) with `Authorization: Bearer $CRON_SECRET`; each call drains for up to ~20s. Daily is the most Vercel Hobby allows (anything more frequent fails the deploy), so on Hobby notification emails, reminders and webhooks can wait up to a day. For timely delivery, on Vercel Pro set the schedule to `* * * * *`, or call the endpoint every minute from an external scheduler (`POST` works too), or run the API on a long-running host with the `worker` process (see `DEPLOY.md`). |

**Notification email** is a job (`notifications.email`, one per notification,
6 attempts): the in-app notification row and its job are written in the
request's transaction, the mail is sent afterwards with retries.

**Realtime.** The gateway consumes committed board events (LISTEN on
`dayflow_events`, payload = event id; the listener loads the row — NOTIFY
payloads are capped at 8000 bytes). LISTEN uses `DIRECT_DATABASE_URL` when
set, else the primary URL unless it is a Neon (pooled) endpoint; otherwise the
API logs a warning and fans out in-process only, which is correct for a single
instance. Protocol: `{action:'auth', token, clientId}` → `{type:'ready'}`;
`{action:'subscribe', boardId, sinceSeq?}` replays up to 500 missed events
(else `{type:'resync'}` — refetch the board), then `{type:'subscribed', seq}`
and `{type:'presence', viewers}`; live frames keep their original shapes plus
`seq`, `eventId` and `actorUserId`; presence changes arrive as
`presence.joined` / `presence.left`. Subscribing checks board visibility.
`GET /v1/boards/:id` returns the board's `seq`, so a client subscribes with
`sinceSeq` from its snapshot and never misses a change in between.

**Optimistic concurrency.** Items carry a `version`, bumped by every item or
cell write and returned by `PATCH /v1/items/:id` and `PUT
/v1/items/:id/columns/:columnId`. Both accept `expectedVersion`; a mismatch
answers 409 with `{code:'stale_version', item}` (the item as it is now).
Writes without it stay last-writer-wins.

## Automations

Per-board rules — "When X, if Y, then Z" — live in `modules/automations`
(tables `automation_rules`, `automation_runs`; API in
`docs/api/automations.md`). They are built entirely on the event backbone:

- **Dispatch.** The `automations.dispatch` subscriber matches each item,
  cell, move, archive and update event against the board's enabled rules
  and enqueues one `automations.run` job per (event, rule). Date-arrives
  rules get an `automations.date` job at their fire time (rescheduled when
  the date changes — stale jobs notice and do nothing); recurring rules
  chain `automations.recurring` jobs, with a 15-minute sweep as safety net.
- **Runs.** A run first claims `automation_runs (rule_id, trigger_key)`, so
  retries and duplicate jobs never act twice, and a crashed run resumes after
  its last finished action. It then re-checks the creator's authority and
  the rule's config against the board (disabling the rule when either broke),
  the per-board rate limit (`AUTOMATIONS_MAX_RUNS_PER_MINUTE`, default 120)
  and the conditions (the saved-view filter engine).
- **Actions** call the ordinary write services as the rule's creator with an
  `AuthContext` carrying `via: {automationId, depth}`. `EventsService.record`
  stamps `via` on the event payload and on the activity rows the same
  transaction wrote, so automation changes look like any other change plus a
  label. Events of depth ≥ 3 stop the chain (`stopped / loop`).
- **Maintenance.** The `automations.maintain` subscriber revalidates rules
  when columns, labels or groups are deleted, or board/account membership
  changes, and disables what no longer fits.

## Board types

Boards follow the monday.com model. `main` boards are visible to every account
member; `private` and `shareable` boards are visible only to their board
members (plus account admins, so boards stay reachable when owners leave);
guests only ever see boards they were explicitly added to, and may only be
added to `shareable` ones. Every board has members with a role — `owner`
(manages members, settings, and the board type; the creator is the first
owner, and a board always keeps at least one), `member` (edits), and `viewer`
(read-only on that board). Ownership is limited to account admins/members.
Endpoints: `GET/POST /boards/:id/members`, `PATCH/DELETE
/boards/:id/members/:userId`, and `PATCH /boards/:id` with `{type}`. In the
app: the privacy picker on New Board, the Board members sheet (⋮ menu), and
Change board type for owners; restricted boards show a lock/link badge in
lists. Being added to a board notifies you in-app and by email.
