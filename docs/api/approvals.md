# Approvals API (approval columns)

An `approval` column runs an ordered approval chain on each item: budget
sign-offs, permit reviews, procurement gates. It is a generic column type
(registered in `modules/columns/types/approval.ts`); the actions, reminders
and My Work list live in `modules/approvals`.

The cell is **never written as a plain cell** (`PUT /items/:id/columns/:col`,
batch `set_cell`, automation `set_column`/`clear_column` and imports answer
400). It changes only through the action endpoints below, which enforce who
may act.

## Settings

```json
{
  "steps": [
    { "id": "step-1", "name": "Manager", "rule": "any", "dueInDays": 2,
      "approvers": { "peopleColumnIds": ["<peopleColumnId>"] } },
    { "id": "step-2", "name": "Finance", "rule": "all",
      "approvers": { "userIds": ["<userId>"], "teamIds": ["<teamId>"], "boardRoles": ["owner"] } }
  ],
  "onReject": "stop",
  "lockColumnIds": ["<budgetColumnId>"],
  "requireRejectComment": true,
  "allowSelfApproval": false
}
```

| Key | Meaning |
| --- | --- |
| `steps` | 0–20 ordered steps. `id` (unique, auto `step-N`), `name` (required), `approvers` (at least one source), `rule`, optional `dueInDays` (1–365). |
| `approvers` | Any mix of `userIds` (active members), `teamIds` (account teams), `peopleColumnIds` (People columns of the same scope — the item's assignees, people *and* teams, at the time the step starts) and `boardRoles` (`owner`, `member`: the board's members and member teams with that role). |
| `rule` | `any` — one approval completes the step. `all` — every approver slot must approve; **a team is one slot** that any member satisfies, and one person may satisfy their own slot and their teams' slots with one decision. |
| `onReject` | `stop` (default) — the request stays `rejected` until resubmitted. `restart` — the round closes as rejected and a new round starts at step 1 immediately (same submitter). |
| `lockColumnIds` | Columns (same scope, not approval columns) that refuse edits while the request is pending. |
| `requireRejectComment` | Reject needs a non-empty `comment`. |
| `allowSelfApproval` | Default false: the submitter is left out of every step's user slots and cannot approve or reject their own request (separation of duties). |

Settings are validated against the account and board when the column is
created or updated (`ColumnTypeDefinition.prepareSettings`): unknown users,
teams or columns answer 400. Duplicated boards remap people/locked column ids.

## Value

```json
{
  "state": "pending",
  "step": 1,
  "round": 2,
  "stepStartedAt": "2026-11-15T10:00:00.000Z",
  "dueAt": "2026-11-17T10:00:00.000Z",
  "awaitingUserIds": ["<bob>"],
  "awaitingTeamIds": [],
  "remindersSent": 1,
  "rounds": [
    { "round": 1, "submittedBy": "<dan>", "submittedAt": "…", "outcome": "rejected", "closedAt": "…",
      "decisions": [{ "step": 1, "userId": "<bob>", "decision": "rejected", "at": "…", "comment": "Needs a quote", "slots": ["<bob>"] }] },
    { "round": 2, "submittedBy": "<dan>", "submittedAt": "…", "outcome": null, "closedAt": null,
      "decisions": [{ "step": 0, "userId": "<ann>", "decision": "approved", "at": "…", "slots": ["<ann>"] }],
      "reassignments": [{ "step": 0, "by": "<owner>", "at": "…", "userIds": ["<cat>"], "teamIds": [] }] }
  ]
}
```

- `state`: `not_started` (also an empty cell) · `pending` · `approved` · `rejected`.
- `step`: 0-based index of the current step while pending; the rejecting step once rejected.
- `awaiting*`: approver slots of the current step that have not approved yet (resolved when the step starts; reassign replaces them).
- `rounds`: every round (newest last, at most 50 kept). A resubmission or a "back to step 1" rejection starts a new round; a withdrawn round has outcome `withdrawn`.

A step whose approvers resolve to nobody when the request is submitted is
refused (`approval_no_approvers`); if a later step resolves to nobody when it
is reached (e.g. the People column was cleared), it waits for a board owner to
reassign it.

## Actions

All `POST /v1/items/:itemId/approvals/:columnId/<action>`, answer
`{itemId, columnId, value, version, viewer}`.

| Action | Body | Who | From → to |
| --- | --- | --- | --- |
| `submit` | — | Anyone who may edit the item and the column | `not_started` → `pending` step 0, round +1 |
| `resubmit` | — | Same | `rejected` → `pending` step 0, round +1 |
| `approve` | `{comment?}` | An awaited approver of the current step (directly or as a member of an awaited team); not the submitter unless self-approval is allowed. Viewers/guests who are approvers may decide. | next step, or `approved` after the last |
| `reject` | `{comment?}` (required when `requireRejectComment`) | Same | `rejected`, or a new round at step 0 with `onReject: "restart"` |
| `withdraw` | — | The submitter or a board owner | `pending` → `not_started` (round outcome `withdrawn`) |
| `reassign` | `{userIds?, teamIds?}` | Board owners (and account admins) | Replaces the current step's awaited approvers |

`GET /v1/items/:itemId/approvals/:columnId` returns the value plus
`viewer: {canSubmit, canResubmit, canApprove, canWithdraw, canReassign}` —
clients show only those buttons.

**Errors** (`{code, message}`):

| Status | `code` |
| --- | --- |
| 403 | `approval_not_an_approver`, `approval_self_approval`, `approval_forbidden` (withdraw/reassign by someone else) |
| 409 | `approval_invalid_state` (e.g. approve when not pending, submit twice) |
| 422 | `approval_not_configured` (no steps), `approval_no_approvers`, `approval_comment_required` |
| 404 | not an approval column of the item, or hidden from the caller by column permissions |

Each action runs in one transaction that locks the item row (version bump,
so concurrent decisions serialize), stores the cell, and writes:

- an item activity entry `approval_action` (`{columnId, columnTitle, action, state, step, stepName, round, outcome, comment?}`) — never undoable;
- a security audit entry `approval.submitted|resubmitted|approved|rejected|withdrawn|reassigned` (target = the item, metadata = board, column, step, round, state, comment);
- domain events `cell.changed` (realtime, webhooks), `item.updated` and `approval.changed` (`{itemId, columnId, action, state, step, round, previousState, previousStep, stepReached, outcome, decision?}`);
- notifications (type `approval`, in-app + email via the notifier): `kind: "requested"` to every awaited approver when a step starts or is reassigned (team members included), `kind: "approved" | "rejected"` to the submitter when a round ends.

## Locks

While a request is pending, writes to its `lockColumnIds` answer **409**
`{"code": "approval_locked", "columnId", "approvalColumnId"}` — on every cell
write path (single cells, batch `set_cell`, automations, undo, dependency
shifts), checked inside the write's transaction after the item row lock.

## Reminders

When a step with `dueInDays` starts, a job `approvals.reminder` is queued for
its due time (dedupe key per item, column, round, step and reminder number).
It runs under the item's account (`runAsAccount`) and, if the same round is
still pending at the same step, notifies the awaited approvers
(`kind: "reminder"`), stamps `remindersSent` on the cell in the same
transaction (so a retried or duplicated job never notifies twice) and queues
the next reminder a day later — at most 5 per step.

## Filters, sorting, My Work

The column filters as a **choice** whose ids are the state (`not_started`,
`pending`, `approved`, `rejected`), `step:N` while pending (0-based) and the
awaited approver ids. `me` expands to the viewer and their teams, so
"pending on me" is `{"operator": "is_any_of", "value": ["me"]}`. An empty cell
is `not_started` (never "empty"). Sorting: not started, pending by step,
approved, rejected. All of it compiles to SQL on the jsonb GIN index and is
covered by the SQL ≡ in-memory differential tests.

`GET /v1/my-work` adds `awaitingApproval: [{itemId, itemName, isSubitem,
boardId, boardName, columnId, columnTitle, step, stepName, stepCount, round,
submittedBy, submittedAt, dueAt, overdue}]` — pending requests whose current
step awaits the caller (directly or via a team), due first.

Formulas read the state as text; mirrors show the display text
(`Pending · Finance (2/3)`); CSV/Excel export the display text. Duplicated
items and boards start not started; move to board does not carry approvals.

## Automations and workflows

- Triggers `approval_approved`, `approval_rejected`, `approval_step_reached` (`{columnId, step?}`) and the action `submit_for_approval` (`{columnId}`) — see [automations.md](automations.md).
- Status workflow condition `approvedColumnIds` — "requires approval approved" — see [agile.md](agile.md#status-workflows).
