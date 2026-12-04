# Item relations and computed columns

Backend: `apps/api/src/modules/relations/`. All paths are under `/v1` and need a bearer token.

## Item links

Table `item_links` (`kind`, `source_item_id`, `target_item_id`, `column_id`, `account_id`). Directional
links are stored once and read from both ends:

| type seen from this item | stored as | other end sees |
|---|---|---|
| `blocks` | `blocks` this → other | `is_blocked_by` |
| `is_blocked_by` | `blocks` other → this | `blocks` |
| `relates_to` | `relates_to` (either orientation, unique as a pair) | `relates_to` |
| `duplicates` / `is_duplicated_by` | `duplicates` | the opposite |
| `clones` / `is_cloned_by` | `clones` | the opposite |
| `child` (other is my child) | `parent` this → other | `parent` |
| `parent` (other is my parent) | `parent` other → this | `child` |

Rules: same account, no self links, duplicates answer 409. `blocks` links may not form a cycle
(across boards, 400). Hierarchy: one parent per item (409), no cycles (400), at most **5 levels**
(root to deepest leaf, 400).
These refusals carry a `code`: `link_cycle` (400, blocks or hierarchy), `link_max_depth` (400, with
`maxDepth`), `link_has_parent` (409) and `link_duplicate` (409).

### Endpoints

- `GET /items/:id/links[?includeConnect=true]` →
  ```json
  { "itemId": "…", "childProgress": {"done": 1, "total": 2} | null,
    "links": [
      { "id": "linkId", "type": "is_blocked_by", "columnId": null, "createdAt": "…", "restricted": false,
        "item": { "id": "…", "name": "Design", "boardId": "…", "boardName": "Team", 
                  "status": {"label": "Done", "color": "green", "isDone": true} | null } },
      { "id": "linkId", "type": "relates_to", "columnId": null, "createdAt": "…", "restricted": true }
    ] }
  ```
  `status` is the first status column (by position) of the linked item's level on its board.
  Links to items on boards the caller cannot see come back `restricted: true` with neither name nor id.
  Archived/trashed linked items are omitted. Connect links (type `connects_to` / `connected_from`) only
  with `includeConnect`.
- `POST /items/:id/links` `{ "type": "blocks", "itemId": "…" }` → the list above. Needs edit rights on
  this item and visibility of the other (404 otherwise).
- `DELETE /item-links/:linkId` → `{ok:true}`. Anyone who can edit either end. Connect links are edited
  through their column (400).

Items with children carry `childProgress: {done,total}` in board payloads, `GET /items/:id` and the
paged items endpoint (children counted by their status label's `isDone`; restricted children are counted,
never named).

Events: `item.link_added` / `item.link_removed` `{linkId, kind, sourceItemId, targetItemId, columnId}`
on the source item's board and, if different, the target's. For the agile module,
`LinksService.blockersOf(exec, itemIds)` returns dependent → blocker ids; workflows accept the transition
condition `{ "notBlocked": true }`, which fails with `{kind:'blocked', blockerIds}` while a blocker's status
is not done.

## Column types

| type | writable | stored in | settings |
|---|---|---|---|
| `dependency` | `PUT` cell | `blocks` links (same board) | `{mode:'none'|'flexible'|'strict', dateColumnId}` |
| `connect_boards` | `PUT` cell | `connect` links | `{boardIds: uuid[≤10], pairedColumnId?, allowMultiple?, twoWay?}` |
| `mirror` | read-only | computed | `{connectColumnId, targets: {boardId: columnId}, aggregation?, resultKind (server)}` |
| `formula` | read-only | computed | `{formula, resultType (server)}` — see formulas.md |
| `time_tracking` | timer/entry endpoints | `time_entries` | `{}` |
| `progress` | read-only | computed | `{columns: [{columnId, weight>0}]}` (status columns, same level) |

`dependency`, `connect_boards` and `mirror` are item-level only. Computed values are never stored: they
are evaluated when items are read (`RelationsService.computeForItems`, a constant number of batched
queries per board load) and merged into `item.values[columnId]` in `GET /boards/:id`, `GET /items/:id`,
`GET /boards/:id/items` (paged) and the CSV export. The response of `PUT /items/:id/columns/:columnId`
adds `computed: {columnId: value}` for the item. Cross-board `POST /items/query` results carry the
same values as `computed: {columnId: value}` (link-backed and computed columns only; stored cells are not
included) and `childProgress` for items with children; one batch per page across all its boards.
Column view permissions apply: hidden columns are not passed to the computation
(a formula referencing one shows `#REF!`, progress ignores it), and a mirror never reads a target column
the reader may not view on its own board.

### Value shapes (read)

- **dependency** `{ itemIds, items: [{id,name}], conflicts: [blockerId…] }` — blockers on the same
  board; `conflicts` (flexible/strict) lists blockers that end after this item starts. Write
  `{ itemIds: [blockerIds] }` (same board, top level, live; cycles 400).
- **connect_boards** `{ itemIds, items: [{id,name,boardId}], restrictedCount }` — `items` only those
  the reader can see. Write `{ itemIds }`: new ids must be live top-level items on `boardIds` visible to
  the writer; links the writer cannot see are kept. Realtime `cell.changed` carries `{itemIds}` only.
- **mirror** one of
  - `{kind:'number', aggregation:'sum'|'avg'|'min'|'max'|'count', number, count, display}` (number, rating, vote count, checkbox 1/0)
  - `{kind:'status', aggregation:'list', labels:[{label,color,isDone}], display}`
  - `{kind:'status', aggregation:'battery', battery:[{label,color,isDone,count}], done, total, display}`
  - `{kind:'date', aggregation:'earliest'|'latest'|'range', from, to, display}` (date and timeline)
  - `{kind:'people', aggregation:'union', userIds, display}`
  - `{kind:'text', aggregation:'join'|'count', text, count, display}` (text, long text, email, phone, link, location, dropdown, tags)
  Defaults: sum / list / range / union / join. Restricted items contribute nothing. All targets of one
  mirror must share a kind.
- **formula** `{type:'number'|'text'|'boolean'|'date', value, display}` or
  `{type:'error', error:{code,message}, display: code}`; `null` when blank.
- **time_tracking** `{ totalSeconds, completedSeconds, running:[{userId,startedAt}], entryCount, asOf }`
  — `totalSeconds` includes running timers up to `asOf` (server clock); clients tick from `startedAt`.
- **progress** `{ percent }` — Σ weight of chosen status columns whose label `isDone` / Σ weights, ×100,
  one decimal. `null` without configured columns.

### Filters and sort (view-query.ts; SQL compiler)

| type | kind | operators | value compared | sort |
|---|---|---|---|---|
| formula | by `resultType`: number→`number`, date→`date`, boolean→`checkbox`, text/any→`text` | per kind | `value` (dates: first 10 chars); text kind uses `display`; errors count as empty | same value |
| mirror | by `resultKind`: number→`number`, date→`date`, people→`people`, status/text→`text` | per kind | `number` / `from` / `userIds` / `display` | same |
| connect_boards, dependency | `relation` | `contains`, `not_contains`, `is_empty`, `is_not_empty` | linked items' names (case-insensitive substring); restricted links make the cell non-empty but never match | first name, lower-cased |
| time_tracking | `number` | number ops | `totalSeconds` | same |
| progress | `number` | number ops | `percent` | same |

`modules/query/view-sql.ts` does not compile these (their values are not stored): a view that filters or
sorts on one returns `{ok:false}` and the paged endpoint evaluates it in memory with `applyView` over the
computed board (`evaluation: 'memory'`). Exports show names joined with `; ` (`N restricted`), the
`display` of formula/mirror, `NN%`, and `H:MM:SS`.

Summary footers (client): time tracking sums `totalSeconds`; progress averages `percent`; formula
number results sum like number columns; mirror numbers sum `number`.

## Dependency modes

- `none`: links only. `flexible`: conflicts shown (`conflicts`), nothing refused.
- `strict` (scheduling by `dateColumnId`, defaulting to the first timeline, else date column):
  - writing a dependent's date that starts before a blocker ends → 400 (starting the day the blocker ends is allowed);
  - when a blocker's span moves, every dependent downstream shifts by the blocker's end delta (keeping
    the gap, durations kept), never earlier than its latest blocker's end; diamonds shift once by the
    largest delta;
  - adding a blocker that ends after the dependent starts moves the dependent to start on that end, then cascades.
  Shifts are written in the same transaction through `ItemWritesService.writeCellsInTx` (activity log,
  version bump, `cell.changed` + events) with actor = the user who moved the blocker.

## Two-way connect

`{boardIds:[B], twoWay:true}` on create (or update without a pair) creates a connect column on board B
titled after this board, and pairs both (`pairedColumnId` on each). Or set `pairedColumnId` to an existing
connect column on a connected board that connects back. A link is stored once (column of the side that
wrote it); each side reads its own links plus the partner's in reverse, so writes from either side are
visible on both. Deleting a column unpairs its partner.

## Time tracking endpoints

- `GET /items/:id/columns/:columnId/time-entries` → `{entries:[{id,itemId,columnId,user:{userId,fullName},startedAt,endedAt,durationSeconds,note,source:'timer'|'manual',running}], value}`
- `POST …/timer/start` (409 when your timer runs) · `POST …/timer/stop` (409 when none) → `{entry, value}`;
  server timestamps (`now()`). One running timer per user per item and column.
- `POST …/time-entries` `{startedAt, endedAt | durationSeconds, note?}` — end after start, ≤31 days, not
  in the future.
- `PATCH /time-entries/:id` (same fields; a running entry may change `startedAt`/`note`) · `DELETE /time-entries/:id`
  — owner, board owners and admins (403 otherwise).
Each change bumps the item version and records `cell.changed` with the new value.

## Other endpoints

- `GET /boards/:id/computed?itemIds=a,b` → `{values:{itemId:{columnId:value}}, childProgress:{…}}` —
  call after an `item.computed_changed {itemIds}` event (recorded when a write may have changed formula,
  progress or mirror values, including mirrors on other boards).
- `GET /formulas/functions` — function list for editors.
- `POST /boards/:id/formulas/validate` `{formula, columnId?, scope?}` → `{ok, formula (canonical), display, resultType}` or 400.

## Move and duplicate

- **Move to board**: typed links stay (same-board `blocks` become cross-board, out of the Dependency
  column). Connect links follow the column mapping (same title and type) when the target column connects
  the linked item's board, else they are dropped. Time entries move to the mapped time tracking column or
  are dropped (the move preview lists both as dropped when unmapped). Computed columns are not mapped.
- **Duplicate item**: connect cells are copied; typed links, dependencies and time entries are not.
- **Duplicate board** (with items): column settings are remapped to the copy's ids (formula, mirror,
  progress, dependency; a self-connected board connects to the copy); pairings are not copied; links
  between copied items are copied, connect links to other boards one-way; time entries are not copied.
- **Save as template / create from template**: each template column keeps a template-local key (the
  source column id; pack templates use the pack key), and creating a board remaps formula references,
  mirror `connectColumnId` (and targets on the source board itself), progress `columns[].columnId` and
  dependency `dateColumnId` to the new column ids; a self-connected board connects to the new board,
  pairings are dropped. Mirror targets on other boards are kept as they are. References to columns the
  template does not carry (hidden from the author) stay unresolved and show `#REF!`. Templates saved
  before this change carry no keys and keep their settings verbatim. Solution-pack export/install
  remaps the same settings through pack keys (solution-packs.md).
