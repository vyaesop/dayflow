# Solution packs

A **solution pack** is an organisation's setup as data: workspaces and
folders, boards with their columns, groups, saved views and dashboards,
status workflows and agile settings, automations, teams and their board
roles, a settings fragment and optional sample items. Dayflow ships no
customer-specific code. Each organisation's setup is a versioned pack that
can be built in the app, exported, reviewed, installed elsewhere and
upgraded.

Code: `apps/api/src/modules/packs/` (`pack-schema.ts` is the format,
`pack-installer.service.ts` and `pack-exporter.service.ts` do the work).
Built-in packs: `apps/api/packs/*.json`.

## Endpoints

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/v1/packs` | any member | Gallery of the built-in packs: manifest, required features, content counts, board names |
| GET | `/v1/packs/:packId` | any member | A built-in pack document |
| POST | `/v1/packs/validate` | any member | Checks a pack document against the format. Does not touch the database. Returns `{ ok, summary }` or `{ ok: false, message, path }` |
| POST | `/v1/packs/preview` | admin | Dry run of an install (same body as install) |
| POST | `/v1/packs/install` | admin | Installs or upgrades a pack in one transaction |
| GET | `/v1/packs/installed` | admin | Installed packs: version, installer, board/workspace ids, `upgradeAvailable` for built-in packs |
| POST | `/v1/packs/export` | admin | Builds a pack from workspaces and boards |

Every route except the gallery reads answers **403 `admin_only`** for
non-admins. API tokens need the `admin` scope for these routes and
`account:read` for the gallery reads.

### Install body

```json
{
  "packId": "dayflow.government-pmo",      // a built-in pack, or:
  "pack": { …a pack document… },
  "dryRun": false,
  "targetWorkspaceId": "…",              // for boards without a pack workspace (default: the first workspace)
  "onConflict": "fail",                  // or "rename": "Name" → "Name (2)" for existing workspace names
  "includeSampleItems": true,
  "applySettings": true                  // apply the pack's settings fragment (first install only)
}
```

The steps are:

1. **Validate.** The pack is checked against the format and every key
   reference. A failure answers 400 `invalid_pack` with
   `{ message, path }`, where `path` points into the pack JSON, for example
   `boards.3.columns.2.settings`.
2. **Plan.** The result is `{ mode: install|upgrade, installedVersion,
   requiredFeatures, missingFeatures, conflicts, reusedTeams, create: {
   workspaces, folders, teams, boards, columns, groups, views, automations,
   workflows, items, settings }, skipped }`.
3. **Refuse** when a required feature is switched off in the organisation
   (403 `pack_features_disabled` with `features`). Also refuse when a pack
   workspace name already exists and `onConflict` is `fail` (409
   `pack_conflicts`). An already-installed version that is the same or newer
   answers 409 `pack_already_installed`. Teams are matched by name and
   reused, so a name match is not a conflict.
4. **Install** in one transaction through the same validators the write
   services use: column settings normalisation, relation checks (connect
   targets, mirror kinds, formula compile and cycles), view-config
   validation, automation-config validation, workflow normalisation and
   settings validation. The install records the same domain events
   (`board.created`, `account.team_created`, `account.workspace_changed`,
   `automation.changed`, `views.changed`, …), activity rows and audit
   entries (`pack.installed`, `pack.upgraded`, and
   `account.settings_updated` with `via.pack`). It also records the
   `installed_packs` row and an `account.pack_installed` event. Any error
   rolls everything back, and the error answers 400 `invalid_pack` with the
   pack path of the step that failed.

A **dry run** (`dryRun: true` or `/preview`) runs step 4 in full and then
rolls it back. It catches every error a real install would hit, including
database-level checks. The response is the plan plus `dryRun: true,
installed: false`. When features are missing or a conflict blocks the
install, the dry run returns the plan without rehearsing it.

The installing admin owns every created board, owns every created workspace,
and is the **creator, and therefore the authority, of every automation**.

### Export body

```json
{
  "workspaceIds": ["…"],              // whole workspaces: their folders and live boards
  "boardIds": ["…"],                  // and/or single boards (installed into the target workspace)
  "includeItems": false,
  "includeSettings": false,           // terminology, locale, feature flags (never branding)
  "manifest": { "id": "acme.pmo", "name": "Acme PMO", "version": "1.0.0", "description": "", "author": "", "locales": ["en"] }
}
```

The response is a pack document. Keys are derived from names
(`"Risk register"` → `risk_register`, deduplicated with `_2`, `_3`, …), so
exporting an installed pack again produces the same document. The
integration test checks the round trip export → install into a fresh
account → export again. `manifest.requiredFeatures` is filled in from the
contents. A reference that leaves the selection answers 400
`export_unresolved_references` with a list of the problems. Examples are a
connect column to a board you did not select, or a move-to-board
automation that targets such a board.

## Format (version 1)

```jsonc
{
  "format": "dayflow.pack",
  "formatVersion": 1,
  "manifest": {
    "id": "dayflow.government-pmo",       // [a-z0-9][a-z0-9_.-]+, stable across versions
    "name": "Government programme / PMO",
    "version": "1.0.0",                   // semver; upgrades need a higher version
    "description": "…", "author": "…",
    "minPlatformVersion": "0.1.0",        // refused on an older platform
    "requiredFeatures": ["automations"],  // plus what the contents imply (below)
    "locales": ["en", "es", "zh"],
    "kind": "solution",                   // or "template": a one-board pack in the board template gallery
    "icon": "briefcase", "accentColor": "teal", "sortOrder": 10
  },
  "settings": {                           // optional organisation settings fragment (docs/api/settings.md)
    "terminology": { "en": { "board": { "singular": "Register", "plural": "Registers" } } },
    "locale": { "calendar": "both", "currency": "ETB", "timezone": "Africa/Addis_Ababa" },
    "features": { "time_tracking": false }
  },
  "teams": [{ "key": "pmo", "name": "Programme office", "description": "…", "color": "teal" }],
  "workspaces": [{
    "key": "programme_office", "name": "Programme office", "kind": "open",   // or "closed"
    "folders": [{ "key": "delivery", "name": "Delivery", "color": "blue", "parent": null }]
  }],
  "boards": [{
    "key": "projects", "name": "Projects", "description": "…",
    "workspace": "programme_office", "folder": "delivery",
    "type": "main", "permissionMode": "edit_content", "assignedColumn": "manager",
    "columns": [
      { "key": "status", "type": "status", "title": "Status", "scope": "items", "width": 160,
        "settings": { "labels": [{ "id": "in_progress", "label": "In progress", "color": "amber", "isDone": false }] } },
      { "key": "programme", "type": "connect_boards", "title": "Programme", "settings": { "boardIds": ["programmes"] } },
      { "key": "health", "type": "mirror", "title": "Programme health",
        "settings": { "connectColumnId": "programme", "targets": { "programmes": "programmes.health" } } },
      { "key": "remaining", "type": "formula", "title": "Remaining", "settings": { "formula": "{budget} - {spent}" } }
    ],
    "groups": [{ "key": "delivery", "title": "Delivery", "color": "blue" }],
    "views": [{ "key": "board", "type": "kanban", "name": "Status board", "isDefault": false,
                "config": { "laneColumnId": "status", "filters": { "conjunction": "and", "rules": [] } } }],
    "agile": { "statusColumn": "status", "workflows": [{ "column": "status", "initialLabelIds": ["not_started"],
               "transitions": [{ "from": "not_started", "to": ["in_progress"], "conditions": { "requiredColumns": ["manager"] } }] }] },
    "automations": [{ "key": "to_closing", "name": "…",
                      "trigger": { "type": "status_changed", "config": { "columnId": "status", "toLabelId": "completed" } },
                      "conditions": null, "actions": [{ "type": "move_to_group", "groupId": "closing" }] }],
    "teamRoles": [{ "team": "pmo", "role": "owner" }],
    "items": [{ "name": "Example", "group": "delivery", "cells": { "status": { "labelId": "in_progress" } },
                "subitems": [{ "name": "Step", "cells": {} }] }]
  }]
}
```

### Keys and references

- Every workspace, folder, team, board, column, group, view and automation
  has a **key** (`[A-Za-z0-9][A-Za-z0-9_.:-]*`, at most 80 characters). Keys
  are unique per kind. Column, group, view and automation keys only need to
  be unique within their board. Keys never start with `@`, which is reserved
  for formula pseudo-references such as `{@name}`.
- References use keys, never database ids:
  - inside a board, a column is referenced by its key (`"status"`);
  - a column on **another** board is referenced qualified, as
    `<boardKey>.<columnKey>` (`"programmes.health"`);
  - boards are referenced by board key, and groups by the group key of the
    board in question.
- **Column settings are remapped by the column type's registry definition**
  (`transfer.remapSettings`, see `docs/architecture/column-types.md`). The
  pack code does not list column types. Any registered type, including types
  added later, is carried as `type` plus `settings`. Its references are
  remapped and checked when its definition declares a `remapSettings`. Today
  that covers connect (`boardIds`), mirror (`connectColumnId`, `targets`),
  formula (`{key}` references), progress (`columns[].columnId`) and
  dependency (`dateColumnId`). Settings are then normalised and validated
  like any column save.
- Status, dropdown and item-type **label ids are pack-local strings**,
  carried verbatim. They are not database ids, so workflows, automations,
  view filters and sample cells that use them need no remapping.
- Views: `filters.rules[].field`, `sort[].field`, `conditionalColors`,
  `hiddenColumnIds`, `columnOrder`, `laneColumnId` and `dateColumnId` take
  column keys. Group filters take group keys. `name`, `group`, `created_at`,
  `updated_at` and `serial` are built-in fields. **Dashboards** are views of
  type `dashboard`.
- Automations follow the shape in `docs/api/automations.md`, with keys for
  `columnId`, `groupId`, `peopleColumnIds`, `values` keys, condition fields,
  `{column:<key>}` placeholders in messages, and `move_to_board` targets (a
  board key plus that board's group key).
- Agile: `estimateColumn`, `statusColumn`, `sprintColumn`, `itemTypeColumn`,
  `itemTypes[].requiredColumns`, `workflows[].column` and
  `transitions[].conditions.requiredColumns` take column keys.

### Implied features

The install refuses a pack when a feature in `manifest.requiredFeatures` is
switched off. It also refuses when the contents need one:

| Contents | Feature |
|---|---|
| automations | `automations` |
| an `agile` section, or `sprint` / `item_type` columns | `agile` |
| `formula` columns | `formulas` |
| `time_tracking` columns | `time_tracking` |

## What a pack carries, and what it does not

Carried:

- Structure: workspaces (open/closed, description), folders (one level of
  nesting), boards (type, description, permission mode, assigned column),
  groups, columns (type, title, scope, width, settings), saved views and
  dashboards.
- Behaviour: status workflows, agile settings (item types, sprints on/off,
  estimate column), automation rules with their enabled state and time zone.
- Organisation: named, empty teams and their board roles, and a settings
  fragment (terminology, locale: calendar, currency, time zone, week
  start, formats; feature flags).
- Optionally, sample items and subitems with portable cell values.

Not carried, by design:

- **People.** Users, board members, team members, workspace members,
  people cells, notify `userIds`, person-assigned `userId` and column
  permissions all name users or teams by id. The installing admin owns what
  the pack creates. Teams arrive empty.
- **Data that references rows outside the pack.** Files, sprints, releases,
  item links (connect/dependency cells), time entries, updates and
  activity. The export leaves out any cell whose value holds an id.
  Computed cells (mirror, formula, progress) are recomputed.
- **Two-way connect pairings.** A connect column is installed one-way.
- **Branding** (logo, colours, display name) belongs to the organisation and
  is never in a pack.
- **Board positions in the sidebar.** Exported boards are ordered by
  workspace, then by name.

## Upgrades

Installing a pack whose id is already installed, with a **higher**
`version`, upgrades the install. The `installed_packs.mapping` (key → id)
from earlier installs tells existing entities from new ones. An upgrade
**only adds**:

- new workspaces, folders and teams;
- new boards, with everything above, sample items included;
- new columns, groups, views and automations on boards the pack created
  earlier and that are still live;
- board roles for teams that are new in this version.

An upgrade **does not**:

- rename, re-configure, move or delete anything that already exists. Titles,
  column settings, status labels, view configs, automations, workflows and
  agile settings stay as the organisation has them, whatever the new
  version says;
- recreate an entity the organisation deleted, archived or trashed. The
  plan lists it under `skipped`;
- add sample items to existing boards, change items or cells, or re-apply
  the settings fragment;
- downgrade. A lower or equal version answers 409.

To change existing structure, edit it in the app. To start over, delete the
pack's workspace and install the pack into a fresh account or under a new
pack id.

## Built-in packs

`apps/api/packs/*.json` are validated when first used. The unit tests also
validate every file, so a broken pack fails CI.

- `template-*.json`: the board templates (Blank, Task management, Content
  calendar, Client projects, Event management, Requests & approvals,
  Scrum, Kanban). They are packs of `kind: template` with one board.
  `POST /v1/boards { template: "<key>" }` still works. The key is the
  manifest id without the `dayflow.template.` prefix.
- `government-pmo.json`: **Government programme / PMO**, a generic example
  for public-sector programme offices. It has Programmes → Projects (connect
  plus mirrored programme health, budget, spent, remaining formula, progress,
  a controlled status workflow) → Deliverables (connect, due dates,
  dependencies, evidence files). It also has Milestones and stage gates, a
  Risk register (likelihood × impact score formula, kanban, open-risks view),
  a Stakeholder log, three teams with board roles, and six automations.

To add a built-in pack, drop a JSON file in `apps/api/packs/`. The Docker
image copies the directory, and Vercel ships it through `includeFiles`.
`DAYFLOW_PACKS_DIR` overrides the location.

## Storage

The `installed_packs` table (migration `0015_solution_packs`) holds one row
per (account, pack id): `version`, `manifest`, `mapping`
(`{ workspaces, folders, teams, boards, columns, groups, views,
automations }`, each `{ key: id }`, with board-scoped kinds keyed
`<boardKey>.<key>`), `installed_by_user_id` and `installed_at`, and
`upgraded_by_user_id` and `upgraded_at`. Row-level security is enabled on the
table. It has the `tenant_isolation` and `owner_maintenance` policies, as in
0014.
