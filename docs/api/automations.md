# Automations API

Board automations in the monday style: **When** _trigger_, **if** _conditions_, **then** _actions_.
All paths are under `/v1` and need `Authorization: Bearer <access token>`.

- Anyone who can see a board can **list** its rules and read run logs.
- Board **editors** (account admins/members who are not board viewers) create, edit, enable/disable, delete and dry-run rules.
- Actions run **as the rule's creator** (`createdBy`). Before every run the engine re-checks that the creator is still an active member who can edit the board; if not, the rule is disabled (`disabledReason: "creator_lost_access"`). Re-enabling such a rule makes the person who enables it the new `createdBy`.
- Rules are revalidated whenever a column, status label or group they use is deleted, and before every run. A rule that no longer fits the board is disabled with `disabledReason: "invalid_config"` and a human-readable `disabledMessage`; it cannot be re-enabled until it is edited into a valid shape.

## Endpoints

| Method & path | Who | What |
| --- | --- | --- |
| `GET /automations/recipes` | any user | Recipe catalog (fill-in-the-blank sentences) |
| `GET /boards/:boardId/automations` | board viewers+ | Rules of the board, oldest first |
| `POST /boards/:boardId/automations` | editors | Create a rule (full config or `{recipe}`) → 201 |
| `POST /boards/:boardId/automations/test` | viewers+ | Dry-run an **unsaved** rule: `{ rule, itemId }` → 200 |
| `GET /boards/:boardId/automation-runs?limit=&before=` | viewers+ | Recent runs of all rules on the board |
| `GET /automations/:id` | viewers+ | One rule |
| `PATCH /automations/:id` | editors | Partial update (`name`, `trigger`, `conditions`, `actions`, `timezone`, `enabled`); the result is revalidated as a whole |
| `POST /automations/:id/enable` / `/disable` | editors | Toggle → 200 with the rule |
| `DELETE /automations/:id` | editors | → `{ ok: true }` |
| `GET /automations/:id/runs?limit=50&before=<iso>` | viewers+ | Run log, newest first (`limit` ≤ 200; page with `before` = last `startedAt`) |
| `POST /automations/:id/test` | viewers+ | Dry-run the saved rule against `{ itemId }` → 200 |

## The rule object

```json
{
  "id": "5d0c…",
  "boardId": "9a1e…",
  "name": "When Status changes to Done, notify and move item to Done",
  "trigger": { "type": "status_changed", "config": { "columnId": "c-status", "toLabelId": "done" } },
  "conditions": { "conjunction": "and", "rules": [{ "id": "c1", "field": "c-owner", "operator": "is_not_empty" }] },
  "actions": [
    { "type": "notify", "recipients": { "peopleColumnIds": ["c-owner"] }, "message": "“{item.name}” is done" },
    { "type": "move_to_group", "groupId": "g-done" }
  ],
  "timezone": "UTC",
  "recipeKey": "status_change_notify_and_move",
  "enabled": true,
  "disabledReason": null,
  "disabledMessage": null,
  "createdBy": { "userId": "u-1", "fullName": "Alice Doe" },
  "createdAt": "2026-11-01T10:00:00.000Z",
  "updatedAt": "2026-11-01T10:00:00.000Z",
  "lastRunAt": "2026-11-01T10:05:00.000Z",
  "lastRunStatus": "succeeded",
  "runCount": 4,
  "successCount": 3,
  "failureCount": 0,
  "nextRunAt": null
}
```

`nextRunAt` is set for enabled recurring rules. `runCount` counts every finished run (including skipped/stopped).

### Create / update body

```json
{
  "name": "optional — defaults to a generated sentence",
  "trigger": { "type": "…", "config": { } },
  "conditions": { "conjunction": "and" | "or", "rules": [ /* saved-view filter rules */ ] },
  "actions": [ /* 1–10 actions, run in order */ ],
  "timezone": "Europe/Paris",
  "enabled": true
}
```

or from a recipe:

```json
{ "recipe": { "key": "status_change_notify", "params": { "status": "c-status", "label": "done", "people": ["u-2"] } }, "name": "optional" }
```

Unknown keys are rejected. `timezone` is an IANA zone (default `UTC`; accounts have no timezone setting yet, so the UI should send the device zone) and is used by date-arrives and recurring triggers and by "today" dates.

### Triggers

| `type` | `config` | Fires when |
| --- | --- | --- |
| `item_created` | `{}` | A top-level item is created (also by duplication; not on restore or move-in) |
| `subitem_created` | `{}` | A subitem is created. Actions then act on the subitem and may use subitem columns |
| `column_changed` | `{ columnId, value? }` | The cell changes. Without `value`: any real change. With `value` (a cell value in the column's shape): when the cell changes **to** it — status compares the label, people/tags/dropdown match when the cell now contains every given id, `null` means "is cleared" |
| `status_changed` | `{ columnId, fromLabelId?, toLabelId? }` | A status column changes (from X, to Y, or both) |
| `item_moved_to_group` | `{ groupId? }` | An item moves to that group (any group if omitted) |
| `person_assigned` | `{ columnId, userId? }` | Someone (or that user) is newly added to a people column |
| `update_posted` | `{}` | An update/comment (or reply) is posted on an item |
| `date_arrives` | `{ columnId, offsetDays, time? }` | A date column's date + `offsetDays` (−365…365; −1 = "1 day before") at `time` (`HH:MM`, default: the cell's time, else 09:00) in the rule's time zone |
| `recurring` | `{ frequency: "daily"\|"weekly"\|"monthly"\|"quarterly", time, weekdays?, dayOfMonth?, dayOfQuarter?, lastDay?, calendar? }` | On a schedule. `weekdays` 0 = Sunday…6, required for weekly; `dayOfMonth` 1–31 (short months use their last day) or `lastDay: true`, required for monthly; `dayOfQuarter` 1–92 or `lastDay: true` for quarterly. `calendar` (monthly/quarterly, see below) picks whose months/quarters. No item: the first item action must follow a `create_item`, which becomes "the item" |
| `file_version_added` | `{ columnId? }` | A new version of a file on the item is uploaded or restored (optionally only in one Files column) — see file-versions.md |
| `item_archived` | `{}` | An item is archived. Only `notify`, `create_item` and `delete_item` may follow |
| `approval_approved` | `{ columnId }` (approval) | The approval's last step was approved ([approvals.md](approvals.md)) |
| `approval_rejected` | `{ columnId }` (approval) | A round was rejected (also with "back to step 1", which immediately starts the next round) |
| `approval_step_reached` | `{ columnId, step? }` (approval) | A step started (`step` is 0-based; omitted = any step, including step 1 on submit) |

**Ethiopian calendar schedules.** `calendar` is `gregorian` (default),
`ethiopian` or `efy`:

| Config | Runs |
| --- | --- |
| `{frequency:"monthly", calendar:"ethiopian", dayOfMonth:1}` | On day 1 of every Ethiopian month — Pagume (the 5/6-day 13th month) is a month too |
| `{frequency:"monthly", calendar:"ethiopian", dayOfMonth:30}` | Day 30 of Meskerem…Nehase; Pagume 5 (6 in a leap year) |
| `{frequency:"monthly", calendar:"ethiopian", lastDay:true}` | Last day of every EC month (Pagume 5/6 included) |
| `{frequency:"quarterly", calendar:"efy", lastDay:true}` | Last day of every EFY quarter: Meskerem 30, Tahsas 30, Megabit 30, Sene 30 (fiscal year end, 7 July) |
| `{frequency:"quarterly", calendar:"efy", dayOfQuarter:1}` | Hamle 1 (fiscal new year, 8 July), Tikimt 1, Tir 1, Miyazia 1 |
| `{frequency:"quarterly", calendar:"ethiopian", …}` | EC calendar quarters (Q4 = Sene–Pagume) |
| `{frequency:"quarterly", …}` | Gregorian quarters (Jan/Apr/Jul/Oct) |

Validation: EC months have 30 days, so `dayOfMonth` 31 with `ethiopian` is
rejected (use `lastDay`); `efy` is for quarterly schedules only (EFY months
are EC months); `calendar`/`lastDay` on daily/weekly schedules are
rejected. Gregorian stays implicit in the stored config. The day is the
rule's local day in its `timezone`. Rule names default to the sentence
("On day 1 of every Ethiopian month at 09:00, create an item in To do"),
and `GET` rule payloads carry `schedule` — the schedule in words — for
recurring rules.

DST: a time that does not exist (spring-forward gap) runs right after the jump (02:30 → 03:30); a repeated time (fall-back) runs at its first occurrence. A missed recurring slot (worker down) runs once late, never as a backlog.

### Conditions

Exactly the saved-view filter shape from `boards/view-query.ts` — `{ conjunction, rules: [{ id, field, operator, value? }] }` where `field` is a column id, `name` or `group` — so a condition means what the same filter means in a view. Conditions are evaluated against the item when the rule runs (`me` in people values = the rule's creator). Date presets (`today`, `this_month`, `this_efy_quarter`, …) resolve with `resolveDateRange` exactly as in saved views, using the organisation's calendar (`ethiopian`/`both` → EC months, quarters and years; Pagume is its own month) and week start, with "today" taken in the rule's `timezone`. Dry runs use the same options. Item-less (recurring) rules cannot have conditions.

### Actions

| `type` | Fields | Notes |
| --- | --- | --- |
| `notify` | `recipients: { userIds?, peopleColumnIds?, itemCreator?, triggerUser? }`, `message` | In-app notification (type `automation`) + email. At least one recipient source. Recipients are filtered to active account members |
| `set_column` | `columnId`, `value` **or** `dynamic`, `mode?` | `value` = cell value in the column's shape (`{labelId}`, `{userIds}`, `{date}`, `{checked:true}`, `{number}`, `{text}`, …). `dynamic`: `{kind:"today", offsetDays}` (date columns), `{kind:"trigger_user"}` or `{kind:"item_creator"}` (people columns). `mode: "add"` adds people instead of replacing |
| `clear_column` | `columnId` | |
| `assign_creator` | `columnId` (people) | Adds the item's creator |
| `move_to_group` | `groupId` | No-op when already there |
| `move_to_board` | `boardId`, `groupId` | Uses the normal move-to-board (column mapping as in the UI). Must be last |
| `duplicate_item` | — | |
| `create_item` | `groupId`, `name` (template), `values?` `{columnId: value}` | On this board |
| `create_subitem` | `name` (template), `values?` (subitem columns) | |
| `archive_item` | — | Must be last |
| `delete_item` | — | Moves to trash. Must be last |
| `create_update` | `body` (template, markdown-lite) | Posted as the rule's creator |
| `submit_for_approval` | `columnId` (approval) | Submits as the rule's creator (resubmits a rejected request); skipped when already pending or approved. The creator needs edit rights on the item |

**Templates** (`message`, `name`, `body`): `{item.name}`, `{item.id}` (`#serial`), `{group.name}`, `{board.name}`, `{column:<columnId>}` (cell as text — status label, people names, dates…), `{user.name}` (who triggered; empty for schedules), `{update.text}` (for `update_posted`). Unknown placeholders are left as typed. Recipe default messages contain `{column:<status>}`-style markers meaning "the column chosen for that field"; the API replaces them with the chosen column id when building from a recipe (in defaults and in text the client sends).

## Recipes

`GET /automations/recipes` →

```json
[
  {
    "key": "status_change_notify",
    "category": "notifications",
    "sentence": "When {status} changes to {label}, notify {people}",
    "fields": [
      { "key": "status", "type": "column", "columnTypes": ["status"], "placeholder": "status" },
      { "key": "label", "type": "status_label", "dependsOn": "status", "placeholder": "something" },
      { "key": "people", "type": "users", "placeholder": "someone" },
      { "key": "message", "type": "text", "placeholder": "message", "optional": true, "default": "“{item.name}” changed to {column:<status>} on {board.name}" }
    ]
  }
]
```

Render `sentence`, replacing each `{field}` with a picker for that field (fields not in the sentence — e.g. `message` — are optional extras). Field types: `column` (filtered by `columnTypes`), `status_label` (labels of the column picked for `dependsOn`), `group`, `board_group` (`{boardId, groupId}` on another board), `users` (array of user ids), `text`, `days` (integer), `time` (`HH:MM`), `frequency` (`daily|weekly|monthly|quarterly`), `weekdays` (array of 0–6), `day_of_month`. Submit `{ recipe: { key, params: { <field key>: value } } }` to `POST /boards/:id/automations`.

Current keys (27): `status_change_notify`, `status_change_move_group`, `status_change_notify_and_move`, `status_change_archive`, `status_change_move_board`, `status_from_to_notify`, `status_change_create_item`, `status_change_duplicate`, `item_created_assign_creator`, `item_created_notify`, `item_created_set_status`, `item_created_set_date`, `person_assigned_notify`, `date_arrives_notify`, `date_before_notify`, `date_passed_not_done_notify`, `date_arrives_set_status`, `recurring_create_item` (also takes `calendar`, `lastDay`, `dayOfQuarter` params), `recurring_ec_month_create_item` ("On day {dayOfMonth} of every Ethiopian month at {time}, create an item in {group} named {name}"), `efy_quarter_end_notify` ("On the last day of every EFY quarter at {time}, notify {people}"), `moved_to_group_set_status`, `moved_to_group_notify`, `subitem_created_notify`, `update_posted_notify`, `column_change_notify`, `checkbox_checked_set_status`, `item_archived_notify`.

## Run log

`GET /automations/:id/runs` →

```json
[
  {
    "id": "r-1",
    "automationId": "5d0c…",
    "boardId": "9a1e…",
    "status": "succeeded",
    "reason": null,
    "error": null,
    "itemId": "i-1",
    "eventId": 1234,
    "triggerKey": "event:1234",
    "depth": 0,
    "actions": [
      { "index": 0, "type": "notify", "ok": true, "notified": ["u-2"] },
      { "index": 1, "type": "move_to_group", "ok": true, "itemId": "i-1", "groupId": "g-done" }
    ],
    "startedAt": "2026-11-01T10:05:00.000Z",
    "finishedAt": "2026-11-01T10:05:00.300Z"
  }
]
```

| `status` | `reason` | Meaning |
| --- | --- | --- |
| `running` | — | In progress (or resuming after a crash) |
| `succeeded` | — | Every action ran |
| `failed` | `action_failed` / `error` | An action was refused (`error` says which and why); later actions did not run |
| `skipped` | `condition` | The trigger fired but the conditions did not hold |
| `skipped` | `item_gone` | The item was deleted/archived before the rule ran |
| `stopped` | `loop` | Part of an automation chain 3 deep (see below) |
| `stopped` | `rate_limited` | The board exceeded its per-minute budget |
| `stopped` | `creator_lost_access` / `invalid_config` | The rule was disabled by this run |
| `stopped` | `board_inactive` | The board is archived or trashed |

The log keeps the newest 200 runs per rule (older ones are removed once they are a day old). `triggerKey` is `event:<id>`, `date:<itemId>:<fireAt>` or `schedule:<slot>`.

## Dry run

`POST /automations/:id/test` with `{ "itemId": "…" }` (or `POST /boards/:id/automations/test` with `{ "rule": {…create body…}, "itemId": "…" }`) — nothing is written:

```json
{
  "itemId": "i-1",
  "conditionsMet": false,
  "conditions": [{ "id": "c1", "field": "c-status", "operator": "is_any_of", "matched": false }],
  "actions": [
    { "index": 0, "type": "notify", "summary": "notify", "preview": { "recipients": ["u-2"], "message": "“Ship it” is done" } },
    { "index": 1, "type": "set_column", "summary": "set Due to today +1 days", "preview": { "value": { "date": "2026-11-02" } } }
  ],
  "fireAt": null,
  "warnings": ["The rule is disabled: …"]
}
```

The caller plays "the person who triggered". `fireAt` is the computed fire time for date-arrives rules.

## Errors

| Status | Body | When |
| --- | --- | --- |
| 400 | `{ code: "invalid_automation", message, path }` | Config does not parse or does not fit the board. `path` points at the field, e.g. `trigger.toLabelId`, `actions.1.groupId`, `conditions` |
| 400 | `{ code: "automation_creator_lost_access", message }` | Enabling a rule whose authority cannot edit the board |
| 403 | standard | Not a board editor |
| 404 | standard | Rule/board/item not found or not visible |

## Realtime

Rule changes are board events, pushed to board subscribers like every other frame:

```json
{ "type": "automation.changed", "boardId": "…", "seq": 42, "eventId": 991, "actorUserId": "u-1",
  "automationId": "5d0c…", "change": "created|updated|deleted|enabled|disabled", "enabled": true, "disabledReason": null }
```

System disables (lost access, deleted column) have `actorUserId: null`. Refetch `GET /boards/:id/automations` on this frame.

Changes **made by** an automation arrive as the normal frames (`cell.changed`, `item.moved`, `item.created`, …) with `actorUserId` = the rule's creator and an extra `via: { automationId, depth }` field. Activity-log entries written by an automation carry the same `via` in their `payload`, so the UI can label them "by automation <name>" (look the name up in the board's rule list).

## Loop protection and limits

- Every write an automation makes carries `via.depth` (1 = caused directly by a person or schedule). A rule reacting to an event of depth ≥ 3 does not act and logs `stopped / loop`: person → A → B → A → **B stops**.
- At most `AUTOMATIONS_MAX_RUNS_PER_MINUTE` (default 120) runs start per board per minute; extra ones log `stopped / rate_limited`.
- Runs are idempotent per (rule, occurrence): retried or duplicated jobs never repeat a run, and a run interrupted by a crash resumes after its last completed action (a notify and its progress marker commit together).
