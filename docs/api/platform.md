# Developer platform: API tokens, webhooks, import / export

Backend reference for the Flutter UI (Settings → Developers, board menu →
Import / Export, board menu → Integrations / Webhooks). All paths are under
`/v1`. Code: `apps/api/src/modules/platform`. Versioning policy:
[versioning.md](versioning.md). The machine-readable public surface is
`GET /v1/openapi.json` (served in every environment, no auth; Swagger UI at
`/docs` stays dev-only).

---

## 1. API tokens

| Kind | Prefix | Who creates | Acts as |
| --- | --- | --- | --- |
| Personal access token | `dfp_` | any member | its creator, with their current role |
| Account token | `dfa_` | account admins | the creating admin; stops working if they stop being an admin |

Use: `Authorization: Bearer dfp_…`. A token never grants more than its user
can do; scopes only narrow it. A revoked/expired token, or one whose user is
deactivated or removed from the account, answers `401` on the next request.

### Scopes

| Scope | Grants |
| --- | --- |
| `boards:read` | workspaces, boards, items (incl. paged `GET /boards/:id/items`), views, activity, files list and file versions, search, Excel export; agile (settings, backlog, workflows, sprints, releases, status history, reports); item links, computed values, time entries, formula functions/validation; approvals |
| `boards:write` | all board/group/column/item/cell writes, file upload and new versions/locks, imports; agile writes (workflows, sprints, releases, ranking, fix versions); item links; timers and time entries; approval actions (submit, approve, reject, …) (implies `boards:read`) |
| `updates:write` | post/edit/delete updates, reactions, bookmarks |
| `webhooks:write` | everything under `/webhooks` |
| `account:read` | `GET /me`, `GET /members`, `GET /teams`, `GET /teams/:id` |
| `automations:read` | `GET` automation rules of a board, a rule, its runs, the recipe catalog |
| `automations:write` | create, change, enable/disable, test and delete automation rules (implies `automations:read`) |
| `teams:write` | create/rename/delete teams, add/remove members, change team owners — within the user's own rights (team owners manage their teams; create/delete need an admin) |
| `admin` | everything (account tokens only); member/invitation writes need it |

Endpoints without a declared scope are **closed to tokens** (`403
{code:'token_not_allowed'}`): auth, sessions, token management,
notifications, home, archive and admin (security policy, SSO, SCIM, audit
log). A missing scope answers `403 {code:'insufficient_scope', requiredScope}`.
Feature flags still apply to tokens (`403 feature_disabled` when e.g.
`automations` or `agile` is off). Realtime (WebSocket) needs a session, not a
token.

Automation rules have their own scopes because a rule keeps acting (as its
creator) after the token that created it is revoked; reading boards does not
imply reading or changing their automations. Team writes are separate from
`account:read` because team membership grants board access.

### Endpoints (session only)

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/api-tokens/scopes` | `[{scope, description, accountTokensOnly}]` |
| GET | `/api-tokens` | own tokens; admins also account tokens; admins `?all=true` = every member's |
| POST | `/api-tokens` | `{name, scopes[], kind?: 'personal'\|'account', expiresInDays? \| expiresAt?, rateLimitPerMinute?, rateLimitBurst?}` → token summary **plus `token` (shown once)** |
| DELETE | `/api-tokens/:id` | revoke (owner, or any for admins) |

Token summary: `{id, name, kind, display: "dfp_…9fQ2", prefix, lastFour, scopes, userId, userName, expiresAt, revokedAt, lastUsedAt, lastUsedIp, rateLimit: {perMinute, burst}, createdAt, status: active|expired|revoked}`.

### Rate limits

Per token, token bucket stored on the token row in Postgres (no Redis):
capacity **60 requests** (`API_RATE_LIMIT_BURST`), refilled at **300 / minute**
(`API_RATE_LIMIT_PER_MINUTE`); every request costs 1. A token may be created
with lower limits. Token traffic is exempt from the per-IP limiter
(120/min) that applies to sessions. Every token response carries:

```
RateLimit-Limit: 60          # bucket capacity
RateLimit-Remaining: 57      # requests available now
RateLimit-Reset: 1           # seconds until the bucket is full
RateLimit-Policy: 300;w=60;burst=60
```

Over the limit: `429 {code:'rate_limited'}` with `Retry-After: <seconds>`.

---

## 2. Webhooks

Board-scoped (`boardId`, any editor who can see the board) or account-wide
(admins). `GET /webhooks/event-types` lists the events:

`item.created`, `subitem.created`, `item.renamed`, `item.moved`,
`item.archived`, `item.deleted`, `item.moved_to_board`, `cell.changed`,
`status.changed` (status cells; also sent as `cell.changed`),
`update.created`, `update.edited`, `update.deleted`, `group.created|updated|deleted`,
`column.created|updated|deleted`, `board.updated|archived|deleted|restored`,
`file.added`, `file.removed`, `file.version_added`, `file.version_restored` (see file-versions.md), `member.joined`, `member.removed` (account-wide only).
`["*"]` subscribes to all.

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/webhooks?boardId=` | own (admins: all) |
| POST | `/webhooks` | `{url, events[], boardId?, description?}` → webhook **plus `secret` (once)**; runs the URL challenge first (400 `challenge_failed` / `invalid_url`) |
| GET/PATCH/DELETE | `/webhooks/:id` | PATCH `{url?, events?, description?, enabled?}`; a new URL is re-challenged; `enabled:true` resets the failure counter |
| POST | `/webhooks/:id/rotate-secret` | `{secret}` (once) |
| POST | `/webhooks/:id/test` | sends `webhook.test` now, returns the delivery |
| GET | `/webhooks/:id/deliveries?limit&before&status` | log, newest first |
| GET | `/webhooks/:id/deliveries/:deliveryId` | incl. the exact `body` sent |
| POST | `/webhooks/:id/deliveries/:deliveryId/redeliver` | queues the same body again |

Webhook: `{id, url, description, boardId, scope: account|board, events, enabled, disabledReason: manual|failures|creator_inactive|null, disabledAt, consecutiveFailures, lastSuccessAt, lastFailureAt, createdByUserId, createdAt}`.
Delivery: `{id, eventType, status: pending|succeeded|failed|skipped, attempts, lastStatusCode, lastLatencyMs, lastResponse (≤2 KB), lastError, attemptLog: [{at, statusCode, latencyMs, error}] (last 10), isTest, redeliveryOf, createdAt, completedAt}`.

**URL challenge** (monday-style): on create / URL change the endpoint gets
`POST {"challenge":"<random>","type":"webhook.challenge"}` and must answer 2xx
with `{"challenge":"<same value>"}` within 10 s.

**Delivery**: `POST` with JSON body

```json
{ "id": "evt_123_item_created", "type": "item.created", "occurredAt": "…",
  "webhookId": "…", "accountId": "…", "boardId": "…", "itemId": "…",
  "actorUserId": "…", "data": { … } }
```

Headers: `Dayflow-Signature`, `Dayflow-Event`, `Dayflow-Delivery` (unique per
delivery), `Dayflow-Webhook-Id`, `User-Agent: Dayflow-Webhooks/1.0`. `id` is
stable across retries and redeliveries — dedupe on it. Any 2xx is success;
anything else (or a timeout, 10 s) is retried with exponential backoff
(30 s, 1 m, 2 m, … ±20%, 8 attempts). After **20 consecutive failed
attempts** the webhook is disabled and its creator gets a `webhook_disabled`
notification (in-app + email). Delivery is at-least-once and unordered.

**Visibility**: an event is only delivered if the webhook's creator can, with
their current role, see the board; cells in columns hidden from the creator
(column permissions) are never sent. If the creator leaves the account the
webhook is disabled (`creator_inactive`).

**SSRF**: https only in production; private, loopback, link-local, CGNAT,
multicast and reserved IPv4/IPv6 targets are refused — DNS is resolved at
delivery time and every address is checked, the connection is pinned to a
checked address, redirects are not followed.

### Verifying signatures (Node)

```js
import crypto from 'node:crypto';

function verify(secret, header, rawBody, toleranceSec = 300) {
  const parts = Object.fromEntries(header.split(',').map((p) => p.split('=')));
  const t = Number(parts.t);
  if (!t || Math.abs(Date.now() / 1000 - t) > toleranceSec) return false;
  const expected = crypto.createHmac('sha256', secret).update(`${t}.${rawBody}`).digest();
  return header.split(',').filter((p) => p.startsWith('v1=')).some((p) => {
    const given = Buffer.from(p.slice(3), 'hex');
    return given.length === expected.length && crypto.timingSafeEqual(given, expected);
  });
}
// verify(process.env.DAYFLOW_WEBHOOK_SECRET, req.headers['dayflow-signature'], rawBodyString)
```

Sign over the **raw** body bytes, not re-serialised JSON.

---

## 3. Import (CSV, Excel, Jira CSV, monday.com Excel)

Flow: upload → preview → confirm mapping → background job → poll.

1. `POST /imports` (multipart: `file`, optional `source`:
   `auto|csv|xlsx|jira|monday`). `.csv/.tsv/.txt/.xlsx`, **max 20 MB and
   50 000 rows** (`IMPORT_MAX_BYTES`, `IMPORT_MAX_ROWS`). Returns the import
   with `preview`:
   - `source`, `boardName` (monday exports), `headers`, `subitemHeaders`,
     `sampleRows` (20), `columns[]`: `{index, header, samples, suggestedType,
     distinctValues, distinctCount, emptyCount, dateParseRate?, peopleMatchRate?}`,
     `subitemColumns[]` (monday), `warnings`, and `suggestedMapping`.
2. `POST /imports/:id/start` with the mapping (start from
   `suggestedMapping`, add `target`):

```jsonc
{
  "target": { "newBoard": { "name": "Tasks", "workspaceId": "…?", "type": "main?" } }, // or { "boardId": "…" }
  "nameColumn": 0,
  "groupColumns": [4],            // last non-empty wins; empty → defaultGroup
  "defaultGroup": "Imported items",
  "parentColumn": 5,              // rows whose parent ref matches another row's key become subitems
  "keyColumn": null,              // what parent refs match (default: name column)
  "subitemFilter": null,          // { column, values } – only those rows become subitems (Jira: Sub-task)
  "dateOrder": "auto",            // auto | DMY | MDY for 03/04/2026
  "columns": [
    { "index": 1, "action": "create", "type": "status", "title": "Status" },
    { "index": 2, "action": "map", "columnId": "<existing column>" },
    { "index": 3, "action": "skip" },
    { "index": 6, "action": "create", "type": "tags", "title": "Labels", "mergeIndexes": [7] },
    { "index": 8, "action": "create", "type": "people", "title": "Owner",
      "valueMap": { "J. Smith": "jane@agency.gov", "n/a": "" } } // optional per column
  ],
  "subitemColumns": [ … ],        // monday exports only, indexes into subitemHeaders
  "subitemNameColumn": 0          // monday exports only
}
```

   Importable types: text, long_text, number, status, dropdown, tags, people,
   date, timeline, checkbox, email, phone, link, location, rating.

   `valueMap` (any column, optional, ≤ 1000 entries) rewrites source values
   before they are interpreted, matched case-insensitively: rename or merge
   status labels / dropdown and tag options (`"In prog": "Working on it"`),
   point names at members for people columns (`"J. Smith": "jane@agency.gov"`),
   or drop a value (`""`). List types (tags, dropdown, people) are remapped per
   entry.
3. `GET /imports/:id` (poll every ~1 s while `queued|running`):
   `{status: uploaded|queued|running|completed|failed, boardId, progress:
   {totalRows, processedRows, createdItems, createdSubitems, errorCount,
   percent}, errors: [{row, column?, message}] (first 500), failureReason}`.
   `?preview=true` includes the preview. The target board also receives
   `board.updated` realtime frames with `patch.import` per batch — refetch it.
   `GET /imports` lists your recent imports; `DELETE /imports/:id` discards an
   unstarted one.

Value handling: status labels are created from the file's distinct values
(max 40; "Done/Closed/Resolved…" are marked done); dropdown/tags options
likewise (max 100); people match account members by email or full name
(`;`/`,` separated); dates accept ISO, `DD/MM/YYYY` / `MM/DD/YYYY`, Jira's
`12/Jan/26 10:30 AM`, `Mar 5, 2026`, `5 March 2026` and Excel serials.
Unmatched values become row errors; the item is still created. Cells are
written through the normal cell-write path, so agile **workflow transition
rules apply** — a status the workflow refuses is reported as a row error.
Subitems are one level deep; deeper rows are imported as items (row error).
Importing into an existing board maps groups by title and extends
status/dropdown labels when there is room.

**Jira preset** (auto-detected from `Summary`, `Issue key`, `Issue Type`):
Summary → name; Issue key → text "Jira key"; Issue Type, Status, Priority →
status columns; Assignee, Reporter → people; Created, Due date, Resolved →
dates; all `Labels`/`Components` columns → tags; last `Sprint` → group
("Backlog" when empty); Story Points / Story point estimate → number "Story
points"; Description → long text; Sub-tasks become subitems of their parent
(Parent / Parent id matched against Issue id or key); other children keep a
"Parent" text column.

**monday.com Excel export** (auto-detected): first row = board name; a
single-cell row followed by a `Name | …` header row = group; item rows; a
`Subitems | Name | …` row starts a subitem block whose rows have an empty
first cell; later groups' headers are aligned by column name; summary rows
are skipped. Dayflow's own Excel export uses the same layout, so it
round-trips.

---

## 4. Export

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/boards/:id/export.xlsx?viewId&includeUpdates=true` | direct download for boards ≤ 2 000 items (`EXPORT_SYNC_MAX_ITEMS`), else `413 {code:'export_too_large'}` |
| POST | `/boards/:id/exports` | `{viewId?, includeUpdates?}` → `{id, status: queued…}` |
| GET | `/exports?boardId=` / `/exports/:id` | `{status: queued|running|completed|failed, fileName, sizeBytes, itemCount, downloadUrl, expiresAt, failureReason}` |
| GET | `/exports/:id/download` | the file (302 to object storage with S3) — requester only, kept 7 days |

Sheet 1 is the board (monday layout, see above) with the view's filters,
sort, hidden columns and column order applied, and columns hidden from you
by column permissions removed. `includeUpdates` adds an "Updates" sheet
(Item, Author, Created at, Reply to, Update text). CSV stays at
`GET /boards/:id/export.csv`.

---

## Audit-worthy actions

Recorded as domain events (account-level, no realtime frame) for the audit
log: `account.api_token_created`, `account.api_token_revoked`,
`account.webhook_created`, `account.webhook_updated` (incl. secret rotation,
enable/disable), `account.webhook_deleted`, `account.webhook_disabled`
(automatic), `account.import_started`, `account.import_finished`,
`account.export_requested`.

## Configuration

`API_RATE_LIMIT_PER_MINUTE` (300), `API_RATE_LIMIT_BURST` (60),
`WEBHOOK_MAX_CONSECUTIVE_FAILURES` (20), `WEBHOOK_MAX_ATTEMPTS` (8),
`WEBHOOK_RETRY_BASE_MS` (30000), `WEBHOOK_TIMEOUT_MS` (10000),
`WEBHOOK_SECRET_KEY` (encrypts stored signing secrets; defaults to a key
derived from `JWT_SECRET` — rotating either invalidates existing secrets),
`WEBHOOK_ALLOW_PRIVATE_TARGETS` (dev/test only, ignored in production),
`IMPORT_MAX_BYTES` (20 MB), `IMPORT_MAX_ROWS` (50 000),
`EXPORT_SYNC_MAX_ITEMS` (2 000).
