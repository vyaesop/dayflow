# Agile API (workflows, item types, sprints, releases, reports)

All routes are under `/v1`, need a bearer token, and follow the usual board
visibility rules. "Owners" = board owners and account admins. Errors that the
UI should act on are **422** (or **409**) with a machine-readable `code`.

Code: `apps/api/src/modules/agile/` (pure rules in `workflow.ts`,
`item-types.ts`, `rank.ts`, `reports.ts`; write-path hooks in
`agile-hooks.service.ts`; endpoints in `agile.controller.ts`).

## Board settings

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/boards/:id/agile` | `{sprintsEnabled, sprintColumnId, estimateColumnId, itemTypeColumnId, statusColumnId, itemTypes, defaultItemTypeId, reportStatusColumnId, doneLabelIds, workflows:[{columnId, workflow}]}` |
| PATCH | `/boards/:id/agile` | Owners. `{sprintsEnabled?, estimateColumnId?, statusColumnId?, itemTypes?, defaultItemTypeId?}`. Turning sprints on adopts/creates a `sprint` column ("Sprint"); defining item types adopts/creates an `item_type` column ("Type"). |
| GET | `/boards/:id/agile/items` | Per top-level item: `{itemId, name, serial, groupId, rank, typeId, sprintId, estimate, statusLabelId, done, fixVersionIds, missingRequiredColumnIds}` |

- **Estimate** (story points) = a Number column (`estimateColumnId`).
- **Report status column** = `statusColumnId`, else the first item-level status column. Its done labels are the workflow's `doneLabelIds`, else labels with `isDone`.

### New column types
- `sprint` — value `{sprintId}`; empty = backlog. Must be a sprint of the board that is not closed (else 400 / 422 `sprint_closed`). Top-level items only.
- `item_type` — value `{typeId}`; must be one of the board's `itemTypes`.

Both are written with the normal `PUT /items/:id/columns/:columnId` and batch `set_cell`.

## Item types

`itemTypes: [{id, name, icon, color, requiredColumnIds}]` (id = slug, ≤30 types,
colours from the label palette). Rules:
- Setting an item's type (cell write or `values` on create) requires its `requiredColumnIds` to be filled → 422 `item_type_required_columns` `{itemId, typeId, missingColumnIds}`.
- Clearing a required cell of the item's type → same 422.
- Items that already miss a required cell when a rule is added are **grandfathered**: not blocked, listed in `missingRequiredColumnIds` of `/agile/items`.
- New items get `defaultItemTypeId` (not validated, so inline "add item" keeps working).

`POST /boards/:id/items` now accepts optional `values: {columnId: value}` (item-level columns, same shapes as cell writes), written in the creating transaction with full validation.

## Status workflows

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/columns/:id/workflow` | `{columnId, labels, workflow | null}` |
| PUT | `/columns/:id/workflow` | Owners. Body below. |
| DELETE | `/columns/:id/workflow` | Owners. |
| GET | `/items/:id/transitions?columnId=` | Per status column: `{columnId, title, hasWorkflow, currentLabelId, allowedLabelIds, blocked:[{labelId, failures}], canClear}` for the caller (empty for read-only users). |
| GET | `/items/:id/status-history?columnId=` | Newest first: `{id, columnId, fromLabelId, toLabelId, at, actor, source}` (`source`: write/create/move/backfill). |

```json
{
  "enabled": true,
  "initialLabelIds": ["todo"],
  "doneLabelIds": ["done"],
  "allowClear": false,
  "transitions": [
    { "from": "todo", "to": ["in_progress"], "conditions": { "requiredColumnIds": ["<storyPointsColumnId>"] } },
    { "from": "in_progress", "to": ["in_review"], "conditions": { "onlyAssignees": true, "assigneeColumnId": "<peopleColumnId>" } },
    { "from": "in_review", "to": ["done"], "conditions": { "onlyBoardOwners": true } },
    { "from": "*", "to": ["todo"] }
  ]
}
```

- `from` is a label id or `"*"` (any, incl. no status); `to` is label ids or `["*"]`.
- A move is allowed when any matching rule's conditions all pass. Writing the current label is a no-op. From no status, `initialLabelIds` are always open (empty = any label). Clearing needs `allowClear`.
- New items (and subitems, for subitem-scope columns) start at the first initial label.
- Labels deleted from the column are pruned from the workflow automatically.
- Conditions: `requiredColumnIds`, `onlyAssignees` (+ `assigneeColumnId`), `onlyBoardOwners`, `notBlocked`, and
  `approvedColumnIds` — approval columns whose request must be `approved` first ("requires approval approved",
  failure `{"kind":"approval_required","columnIds":[…]}`; applies to automations too). See [approvals.md](approvals.md).

**Violations** → 422:
```json
{ "code": "workflow_transition_not_allowed" | "workflow_condition_failed",
  "itemId": "…", "columnId": "…", "fromLabelId": "todo", "toLabelId": "done",
  "failures": [{"kind":"required_columns","columnIds":["…"]} | {"kind":"only_assignees"} | {"kind":"only_board_owners"}],
  "allowedLabelIds": ["…"], "blocked": [{"labelId":"…","failures":[…]}], "canClear": false }
```

**Enforced on every status write path:** single cell writes, batch `set_cell`
(whole batch rolls back), item creation with `values`, activity undo (goes
through cell writes), move to board, sprint completion. **Move to board**:
arriving statuses must be valid entry labels of the target workflow; otherwise
422 with the allowed labels — resend with `statusLabels: {targetStatusColumnId: labelId}`.
There is no import path in the codebase yet.

**For automations / importers:** write through
`ItemWritesService.writeCellsInTx(tx, actor, boardId, writes, { mode: 'automation' })`
(validation, workflow, history, sprint scope, events), or call
`WorkflowService.assertTransition(tx, actor, {item, column, fromLabelId, toLabelId, mode: 'automation'})`
before writing `column_values` yourself and then `AgileHooksService.onCellWritten(...)`.
`automation` mode skips assignee/owner conditions; transitions and required columns still apply.

## Sprints & backlog

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/boards/:id/sprints?includeClosed=true` | Sprints with `itemCount, points, unestimatedCount, doneCount, donePoints, capacityPoints, overCapacityBy, committed` |
| POST | `/boards/:id/sprints` | `{name?, goal?, startDate?, endDate?, capacityPoints?}` → planned. 422 `sprints_not_enabled` if off. |
| GET/PATCH/DELETE | `/sprints/:id` | Edit (not closed); delete planned only (items → backlog). |
| POST | `/sprints/:id/items` · `/sprints/:id/items/remove` | `{itemIds}` |
| POST | `/sprints/:id/start` | `{startDate?, endDate?}` (end date required). One active per board → 409 `sprint_already_active {activeSprintId}`. Snapshots committed scope. |
| POST | `/sprints/:id/complete` | `{moveOpenItemsTo: 'backlog' | 'new_sprint' | <plannedSprintId>}` → `{sprint, committed:{points,count}, completed:{points,count}, movedItemIds, movedTo}`. Caches the report; done items stay in the closed sprint. |
| GET | `/boards/:id/backlog` | `{sprints:[open sprints, active first, with ranked items + totals], backlog:{count, points, unestimatedCount, items}}` |
| POST | `/boards/:id/backlog/rank` | `{itemIds, afterItemId? (null = top), beforeItemId?}` — board-wide fractional rank, independent of group position. |

Sprint changes are announced as `board.updated` with `patch.agile` (`sprint.*`, `rank`, `settings`, `workflow`, `release.*`, `fixVersions`); refetch on it.

## Releases (versions)

| Method | Path | Notes |
| --- | --- | --- |
| GET/POST | `/boards/:id/releases` | `{name, description?, startDate?, releaseDate?}`; duplicate name → 409 `release_name_taken`. List includes `itemCount, doneCount`. |
| PATCH/DELETE | `/releases/:id` | |
| POST | `/releases/:id/items` · `/releases/:id/items/remove` | `{itemIds}` |
| PUT | `/items/:id/fix-versions` | `{releaseIds}` (replaces) |
| GET | `/releases/:id/notes` | `{release, totals, groups:[{typeId, name, icon, color, items:[{itemId, name, serial, typeId, status, done}]}], markdown}` (type order, untyped as "Other") |
| POST | `/releases/:id/release` | `{releaseDate?, unresolved?: 'move'|'remove'|'keep', moveToReleaseId?}`; with unresolved items and no choice → 422 `release_has_unresolved_items {unresolvedItems, options}` |
| POST | `/releases/:id/unrelease` | |

## Reports (JSON series)

Days are UTC `YYYY-MM-DD`; ranges default to the last 30 days, max 366.
`unit` = `points` (default) or `count`. `columnId` overrides the report status column.

| Path | Response |
| --- | --- |
| `GET /sprints/:id/burndown?unit=` | `{sprint, capacityPoints, cached, unit, startDate, endDate, committed, scopeAtEnd, completedAtEnd, remainingAtEnd, added, removed, completedItemIds, incompleteItemIds, days:[{date, scope, completed, remaining, ideal}], scopeChanges:[{at, itemId, kind: added|removed|estimate, delta}]}` — burnup = `scope` + `completed`; future days have nulls. Items reopened after done count as remaining again. |
| `GET /boards/:id/reports/velocity?unit=&limit=10` | `{unit, sprints:[{sprintId, name, startedAt, completedAt, committed, completed}], averageCompleted, averageCommitted}` (closed sprints, oldest first) |
| `GET /boards/:id/reports/cumulative-flow?from=&to=&columnId=` | `{columnId, from, to, labels:[{id,label,color}] (+ "none"), days:[{date, counts:{labelId: n}}]}` (SQL) |
| `GET /boards/:id/reports/cycle-time?from=&to=` | `{initialLabelIds, doneLabelIds, cycle, lead, items}`; `cycle`/`lead` = `{count, min, max, mean, p50, p75, p85, p95, histogram:[{days, count}]}` in days. Cycle = first move out of an initial label → last entry into done; lead = creation → last done. |
| `GET /boards/:id/reports/created-vs-resolved?from=&to=[&groupBy=month\|quarter]` | `{doneLabelIds, totals, days:[{date, created, resolved, cumulativeCreated, cumulativeResolved}]}` (SQL; each move into done from not-done counts). With `groupBy` also `{calendar, groupBy, periods:[{key, label, from, to, created, resolved}]}`: Ethiopian months (Pagume included) / EFY quarters when the organisation calendar is `ethiopian` or `both`, else Gregorian months / quarters — see [ethiopian-calendar.md](ethiopian-calendar.md). |
| (velocity, Ethiopian-calendar orgs) | each sprint also carries `period` — the fiscal period (`year` = EFY, `quarter`, EC `month`, `key` `EFY2017-Q1`, `label`) of its completion day in the org time zone |
| `POST /boards/:id/agile/backfill-history` | Owners. Imports older status changes from `activity_log` → `{inserted}` (idempotent). |

### Why a status-history table
`domain_events.cell.changed` carries before/after, but the outbox is purged
after 30 days, while reports need months. `item_status_history` is written in
the same transaction as every status write (create, cell write, batch, move).
History that predates it is backfilled from `activity_log` (migration SQL +
the endpoint above); items with no history are treated as having held their
current label since creation.

## Templates
`scrum` and `kanban` in `GET /templates`: Status (To do → In progress → In
review → Done, review can send back, Done can reopen, anything → To do;
Scrum requires Story points before In progress), Type (Epic, Story, Task,
Bug [requires Priority], Subtask), Story points (estimate), Sprint (Scrum
only, sprints on), Assignee, Priority. Duplicating a board copies its agile
config; saving as a template exports it.
