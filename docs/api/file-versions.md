# File version history

Every file is a **logical document with versions**. The `files` row keeps its
id forever — Files column cells (`{ fileIds }`), update attachments and item
attachments keep pointing at it — while each upload appends a version and
moves the file's *current version* pointer. Plans and reports that go through
many revisions keep one stable link and a full, append-only history.

Code: `apps/api/src/modules/files/file-versions.*`. Migration: `drizzle/0015_file_versions.sql`.

## Model

`file_versions` (one row per version):

| field | meaning |
| --- | --- |
| `versionNumber` | 1, 2, 3… per file; never reused (deleting v2 of 3 leaves 1, 3 and the next upload is 4) |
| `storageKey` | object key in the storage driver (local disk or S3). v1 keeps the file's original key `<account>/<fileId><ext>`; later versions use `<account>/<fileId>/v/<versionId><ext>` |
| `fileName`, `mimeType`, `sizeBytes` | as uploaded — a new version may rename the document |
| `checksumSha256` | hex SHA-256, computed by the API on multipart upload and from the stored object on direct-upload finalize (where a client-declared `sha256` must match). `null` only for files that existed before versioning |
| `uploadedByUserId` | who uploaded (or restored) this version |
| `changeNote` | optional, ≤ 1000 chars, editable |
| `restoredFromVersionNumber` | set when the version was created by a restore |

`files` gains `currentVersionId`, `currentVersionNumber`, and the check-out
lock (`lockedByUserId`, `lockedAt`, `lockExpiresAt`). Its `storageKey`,
`fileName`, `mimeType` and `sizeBytes` mirror the current version, so every
existing reader (search, update attachments, `GET /files/:id/content`) serves
the current version unchanged.

`FilePayload` (every file listing) adds `versionNumber`, `currentVersionId` and
`lock: { userId, userName, lockedAt, expiresAt } | null`. Once a file has more
than one version its `url` is `/v1/files/:id/content?v=<n>` so caches never
serve an older version under the same URL.

## Endpoints

All need a bearer token (API tokens: `boards:read` / `boards:write`) except the
content URL.

| Method | Path | |
| --- | --- | --- |
| GET | `/v1/files/:id/versions` | `{ file: FilePayload, versions: FileVersionPayload[] }`, newest first |
| POST | `/v1/files/:id/versions` | multipart `file` (+ `changeNote`): new current version. Same 15 MB limit as `POST /files`. 201 → the list above |
| POST | `/v1/files/:id/versions/uploads` | direct-to-bucket (S3 + `S3_DIRECT_UPLOADS=true` only; 404 otherwise): `{ fileName, mimeType, sizeBytes, changeNote?, sha256? }` → presigned PUT + `uploadToken` |
| POST | `/v1/files/:id/versions/uploads/finalize` | `{ uploadToken }`: verifies size, type and SHA-256 of what landed (rejected bytes are deleted), re-checks access and the lock, then appends. Idempotent per token |
| GET | `/v1/files/:id/versions/:versionId/content` | **unauthenticated** capability URL, like `/files/:id/content` (both ids must match). Same serving policy: allowlisted raster images inline, everything else `application/octet-stream` attachment, `nosniff`; S3 answers 302 to a short-lived presigned GET |
| POST | `/v1/files/:id/versions/:versionId/restore` | `{ changeNote? }`: copies that version into a **new** current version (history is never rewritten; the stored object is shared, not copied). 400 for the current version |
| PATCH | `/v1/files/:id/versions/:versionId` | `{ changeNote }` (blank → null): the version's uploader, a board owner or an admin |
| DELETE | `/v1/files/:id/versions/:versionId` | non-current versions only (400 for the current one): the version's uploader, a board owner or an admin. Audit-logged as `file.version_deleted`. The object is deleted unless a restored version still shares it |
| POST | `/v1/files/:id/lock` | check out (re-checking out extends your lock). 423 if someone else holds it |
| DELETE | `/v1/files/:id/lock` | release (holder); a board owner or admin may **break** someone else's lock — audit-logged as `file.lock_broken`. Idempotent |
| GET | `/v1/admin/storage-usage` | admins: `{ accountId, files, versions, storedBytes, versionBytes }` — `storedBytes` counts each stored object once, `versionBytes` sums every version |

`DELETE /v1/files/:id` deletes the document with all its versions and every
stored object.

`FileVersionPayload`: `id, fileId, versionNumber, fileName, mimeType, sizeBytes,
checksumSha256, uploadedByUserId, uploadedByName, changeNote,
restoredFromVersionNumber, isCurrent, url, createdAt`.

## Check-out lock

Optional. While a user has a file checked out, nobody else can upload a new
version or restore one (`423 { code: "file_locked", lockedByUserId,
lockExpiresAt }`); downloading, listing and deleting old versions still work.
Locks expire after `FILE_LOCK_TTL_MINUTES` (default 240) — expiry is evaluated
when the lock is read, so no job is involved and an expired lock simply reads
as `lock: null`.

## Permissions

Exactly the rules of the file itself (docs/api/teams-permissions.md):

- **Read** (list, lock state): the board must be visible to the caller. A file
  in a **Files column hidden from the caller** (column view permission) does
  not exist for them: its versions answer 404, `GET /items/:id/files` omits
  it, and realtime frames / webhooks for it are redacted to ids.
- **Write** (new version, restore, check out, edit own note): the same check
  as attaching the file — editor role, the board's permission mode
  (`edit_item` on the item, or `post_update` for update attachments, so
  assigned-rows boards only allow assigned rows), and column edit permission
  for Files-column documents.
- Delete a version / edit another's note / break a lock: the version's
  uploader (delete, note) or a board owner / account admin.
- Profile photos (no board) have no shared history: version endpoints answer
  400 for writes and only their uploader can read them.

Row-level security: `file_versions.account_id` is trigger-filled from the
parent file; the table has the `tenant_isolation` / `owner_maintenance`
policies. The version content URL is the named bypass route
`files.version-capability-url` (docs/security/tenant-isolation.md).

## Events and integrations

| Domain event | Payload |
| --- | --- |
| `file.version_added` | `{ fileId, versionId, versionNumber, itemId, updateId, columnId, fileName, sizeBytes, changeNote }` |
| `file.version_restored` | the same + `restoredFromVersionNumber` |

- **Realtime**: delivered to board subscribers like every board event
  (redacted to `{ fileId, itemId, columnId, redacted: true }` for viewers of a
  hidden Files column — `file.added` gets the same treatment).
- **Webhooks**: public types `file.version_added`, `file.version_restored`
  (docs/api/platform.md).
- **Automations**: trigger `file_version_added` `{ columnId? }` — "When a new
  file version is uploaded" (restores count, since they create a version).
- **Activity**: `file_version_added` / `file_version_restored` entries on the
  item, payload as above.
- **Audit log**: `file.version_deleted`, `file.lock_broken`.

## Migration notes

`0015_file_versions` creates the table, adds the columns, adds two
`activity_event` enum values, and **backfills every existing file as its
version 1** (same key, name, type, size and uploader; checksum `null` because
the bytes were never hashed). The backfill is idempotent and runs as the
migration owner under the 0014 RLS policies.
