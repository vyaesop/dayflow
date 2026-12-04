# Offline and unreliable networks

Dayflow's first customer works on 2G/3G with frequent outages and occasional
internet shutdowns; field staff use Android phones, desk staff the web app.
This document describes what keeps working without a connection, how queued
writes are replayed safely, and the limits.

## Server: idempotent writes (`Idempotency-Key`)

Every authenticated `POST`/`PUT`/`PATCH`/`DELETE` accepts an
`Idempotency-Key` header (8–128 chars of `A–Z a–z 0–9 . _ : -`; anything else
is `400 invalid_idempotency_key`). Implemented once, globally, by
`IdempotencyInterceptor` (`apps/api/src/modules/idempotency/`), so item
create, cell writes, renames/moves, updates (comments), approval actions,
batch actions and everything else are covered. Multipart uploads
(`POST /v1/files`, `POST /v1/files/:id/versions`) add the interceptor after
their `FileInterceptor`, so the fingerprint covers the uploaded bytes rather
than the multipart framing.

| Situation | Answer |
|---|---|
| First request with a key | Runs; on success the status and body are stored |
| Same user, same key, same request within 24 h | The stored response, plus `Idempotent-Replayed: true`; the write does **not** run again |
| Same key, different request (method, path, query, body or file bytes) | `422 idempotency_key_reused` |
| Same key while the first request is still running | `409 idempotency_in_progress` (retry shortly) |
| The first request failed (4xx/5xx) | Nothing is stored; the same key may be retried and runs again |

Details:

- Keys are scoped to **account + user** (table `idempotency_keys`, unique
  `(account_id, user_id, key)`): two users — or two tenants — can never see
  each other's stored responses.
- The fingerprint is sha256 over method, path, sorted query and canonical
  JSON body (object keys sorted), plus field name, file name, size and
  sha256 of each uploaded file.
- A reservation whose request never finished (crashed instance) is taken over
  after 60 s. Responses over 1 MB are not stored (the key is released).
- Row-level security: `idempotency_keys` has `ENABLE`/`FORCE ROW LEVEL
  SECURITY` and the standard `tenant_isolation` policy (migration
  `0018_idempotency_keys`).
- Cleanup: the recurring job `idempotency.purge` (hourly, job queue) finds
  accounts with expired keys (the one cross-tenant scan, named bypass
  `idempotency.purge-scan`) and deletes each account's keys under
  `runAsAccount(accountId)`.
- Tests: `apps/api/test/integration/idempotency.int.ts` (replays for item
  create, cell write, update, batch, approval submit and multipart upload;
  422 on reuse; failures not stored; per-user scope; concurrent duplicates;
  purge job; RLS isolation as `dayflow_app`).

## Client: what is cached

The device keeps a read-through cache of what the user has opened
(`lib/core/offline/response_cache.dart`), in **sembast** — a pure-Dart
document store: a file in the app's support directory on Android, IndexedDB
on the web. Cached reads (`isCacheablePath`):

- `/me`, `/account/settings` (org settings, branding, terminology),
  `/home/overview`, `/workspaces`, `/my-work`, `/notifications`, `/members`,
  `/teams`, `/updates/feed`
- boards: `/boards/:id` (structure, and items for small boards), views,
  members, discussion, budget summary, and **each loaded page** of a paged
  board (`POST /boards/:id/items/query`, keyed by its body)
- items: `/items/:id` (columns, updates, activity), files, approvals

Not cached: search, activity logs, archive/trash, admin, packs, exports.

**Stale-while-revalidate** (`ApiClient._read`): a cached read waits up to
1.2 s for the network; if the network is slower (or the app knows it is
offline) the cached copy is shown at once and the network answer, when it
arrives, is stored and announced on `ResponseCache.updates`; Home, My Work,
Notifications, org settings and open boards re-read and refresh in place. A
re-read within 5 s of a network answer is served from the cache (no request
loop on slow links); any write clears that, so reads after a change always go
to the network. A `403`/`404` answer wins over the cache; network errors and
5xx fall back to it.

**Limits**: 20 MB of JSON in total (least recently used entries are evicted
down to 80%), 4 MB per entry.

**Offline start**: the last session's profile (no tokens) is kept so the app
opens signed in without a connection; the stored refresh token is used once
the API is reachable (a revoked session then signs out as usual).

## Client: the outbox

`lib/core/offline/outbox.dart`. Writes that field staff make offline go
through it: cell edits, item create / rename / move, updates (comments) and
their attachments, approval actions, and files on the item's Files tab.

- **Write-ahead.** Every write is persisted (with a fresh `Idempotency-Key`
  and, for item writes, `expectedVersion`) before it is sent, so it survives
  the app being killed. A resend after a lost answer uses the **same key**:
  the server replays instead of applying twice.
- **Send now or queue.** Online with an empty queue, the write is sent at
  once and a rejection is shown immediately (the UI rolls back as before).
  Offline, or behind earlier queued writes, it is queued and the UI keeps the
  optimistic change; rows with queued writes show a small cloud mark.
- **Order.** Strictly first in, first out; new writes never overtake queued
  ones.
- **Retries.** No answer or 5xx/408/429/`idempotency_in_progress`: exponential
  backoff (2 s doubling to 5 min, ±20% jitter); network failures resume as
  soon as connectivity returns. After 8 server errors the write is marked
  failed.
- **Rejections.** `409 stale_version`, workflow (transition/required column),
  permission, approval-lock and validation errors mark the write **failed**
  with the server's message; later writes continue. In *Pending changes* the
  user can **Retry** (same request) or **Discard** (the board reloads the
  server's state). For a stale-version conflict, Retry is labelled **Keep
  mine** and resends without `expectedVersion` (last writer wins) under a new
  key.
- **Local ids.** An item or update created offline gets a `tmp-…` id; later
  writes may use it (edit the new item's cells, attach files to the new
  update). When the create syncs, queued writes are rewritten to the server's
  id; if it fails, writes that depend on it fail too (`dependency_failed`),
  and discarding it discards them.
- **Versions.** After a versioned write syncs, queued writes to the same item
  move their `expectedVersion` to the returned version, so a burst of offline
  edits to one item does not conflict with itself.
- **Refetches keep pending changes.** Board reloads re-apply queued creates,
  renames and cell values on top of the server state.
- **Uploads** up to 5 MB are queued with their bytes; larger files need a
  connection ("too large to upload offline"). The Files *column* editor stays
  online-only.

Not queued (need a connection, fail with the usual message): structure
changes (columns, groups, views), batch actions, board settings, admin.

## Connectivity, sync and realtime

`ConnectivityMonitor` combines the platform signal (`connectivity_plus`:
losing every interface means offline; regaining one triggers a probe) with
request outcomes (no answer → offline, any answer → online). While offline it
probes `GET /healthz` with backoff (5 s → 60 s). Coming back online flushes
the outbox and reconnects realtime, which re-subscribes open boards with
`sinceSeq` (the server replays missed events or asks for a refetch). The app
also flushes on resume.

UI (`lib/features/offline/sync_status.dart`): a banner above every
signed-in page — *Offline — showing saved data, last synced 14:05*, or
*N changes waiting to sync* / *N changes couldn't be saved* — a sync icon in
the desktop top bar, the per-row mark, and the *Pending changes* sheet.

**Background sync.** There is no background worker: WorkManager would run a
second Dart isolate against the same sembast file, which sembast does not
support across isolates. Queued writes are sent when the app is open, on
resume and when connectivity returns. Documented trade-off: a phone that
regains signal with the app closed syncs the next time it is opened.

## Tenant isolation on the device

Everything is stored under the scope `<accountId>:<userId>`.

- **Account switch**: cached responses of every other scope are deleted at
  once; the other account's queued writes stay dormant (never shown or sent)
  until the user switches back, so field work is not lost by switching.
- **Logout**: the cache, every queued write, the saved session and the last
  sync time are deleted.
- A network answer is only cached if the session that asked is still the
  active one.

## Installable web app

- `web/manifest.json`: name *Dayflow*, theme `#5B5BD6` / background
  `#F7F8FA` (the default theme's primary and background), any + maskable
  icons.
- `tool/pwa_postbuild.mjs` writes `build/web/sw.js` after `flutter build web`:
  it precaches the app shell (index, bootstrap, compiled app, assets, icons)
  under a cache named after a hash of those files, caches renderer files
  (CanvasKit) on first use, serves navigations network-first with the cached
  shell offline, and never touches `/v1/` (API data lives in IndexedDB).
  Serve `sw.js` with `Cache-Control: no-cache`.
- `web/index.html`: branded splash until the first frame, the "A new version
  of Dayflow is available — Reload" prompt (the new worker waits until the
  user accepts), and an install prompt on Chromium (`beforeinstallprompt`;
  "Not now" is remembered).
- Rarely used screens (archive, support, organisation settings, solution
  packs) are deferred imports, split out of the first download on the web.

Build:

```bash
cd apps/mobile
flutter build web --release --dart-define=API_BASE_URL=https://api.example.com
node tool/pwa_postbuild.mjs
```

Measured (Flutter 3.44, release, this repo on 2026-12-04):

| Artifact | Size |
|---|---|
| `main.dart.js` | 5.20 MB (1.47 MB gzip) |
| Deferred chunks (archive, support, org settings, packs) | 4 files, 2.7–24.8 KB each |
| `canvaskit/canvaskit.wasm` (first load, then cached) | 7.2 MB (2.9 MB gzip) |
| Service-worker precache (app shell) | 24 files, 5.95 MB |
| Android `app-release.apk` (universal) | 64.2 MB — use `--split-per-abi` or the bundle for store/side-load builds |
| Android `app-release.aab` | 61.3 MB (Play serves per-device splits) |

Lighthouse could not be run in the build environment (no npm registry
access for `npx lighthouse`). To measure: `npx lighthouse http://localhost:<port>/
--preset=perf` against `build/web` served with gzip. Lighthouse 12 no longer has
a PWA category; installability shows in Chrome DevTools → Application →
Manifest (manifest, icons incl. maskable, service worker controlling the page).

**WASM**: `flutter build web --wasm` does not compile yet:
`flutter_secure_storage_web` 1.x imports `dart:html`/`dart:js_util`. Moving to
`flutter_secure_storage` 10 (package:web) unblocks it; the JS/CanvasKit build
is used until then.

### Icons

`flutter test tool/generate_icons.dart` renders the Dayflow mark
(`DfLogoMark`) into `web/favicon.png`, `web/icons/Icon-{192,512}.png`, the
maskable variants, Android `mipmap-*/ic_launcher{,_foreground}.png` and
`drawable-*/splash_mark.png`. To change the artwork, change `DfLogoMark` and
rerun, or replace those PNGs keeping their sizes.

## Android

- `minSdk 24` (Android 7.0): reaches the older, low-cost and second-hand
  phones common in Ethiopia while keeping TLS 1.2+ and a modern network
  stack; below that the share of active devices is negligible and several
  plugins no longer test.
- Network security: release builds are HTTPS-only with system CAs
  (`res/xml/network_security_config.xml`, `usesCleartextTraffic=false`); the
  debug build overrides the file to allow cleartext to the emulator/loopback
  dev server only.
- App name *Dayflow*, adaptive launcher icon, splash with the mark on the app
  background (Android 12+ system splash uses the icon).
- Deep links unchanged: `dayflow:///invite/<token>` and the SSO hand-off
  `dayflow://sso/callback` use the same `dayflow` scheme filter.
- Release signing as before (`android/RELEASE_SIGNING.md`); no keystore is
  committed.
