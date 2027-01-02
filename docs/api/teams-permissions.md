# Teams, permissions and workspaces — API for clients

All routes are under `/v1`, bearer-authenticated. Refused writes on things you
can see answer **403 `{statusCode, error, code, message}`**; things you cannot
see answer 404.

## 403 codes

| code | meaning |
| --- | --- |
| `account_read_only` | viewer/guest account role |
| `board_viewer` | your effective board role is viewer |
| `board_view_only` | board is in `view_only` mode (only owners edit; updates still allowed) |
| `board_structure_locked` | `edit_content` / `edit_assigned_rows`: columns, groups, views, board name/settings are owner-only |
| `board_assigned_rows_only` | `edit_assigned_rows`: item not assigned to you or your team, or creating items |
| `board_owner_required` | members, teams, type, permission mode, column permissions, moving boards |
| `column_edit_restricted` / `column_view_restricted` | column permissions |
| `workspace_closed` | adding boards/folders to a closed workspace you are not a member of |
| `workspace_owner_required` | workspace settings/membership |
| `team_manager_required` / `admin_required` | team management / team create & delete |

409 `workspace_not_empty` (with `boardCount`) on deleting a workspace without `moveBoardsTo`.

## Teams

- `GET /teams` → `[{id, name, description, color, avatarUrl, memberCount, myRole: 'owner'|'member'|null, canManage, createdAt}]` (guests: only their teams)
- `POST /teams {name, description?, color?, avatarUrl?, memberIds?}` — admins
- `GET /teams/:id` → summary + `members: [{userId, fullName, email, avatarUrl, role, accountRole, status, isYou}]`
- `PATCH /teams/:id {name?, description?, color?, avatarUrl?}` — team owners, admins. Colors: blue purple green pink amber red teal indigo grey. Avatar: upload with `POST /files` (no target) and send its `/v1/files/<id>/content` URL, or an https URL.
- `DELETE /teams/:id` — admins
- `POST /teams/:id/members {userIds, role?: 'owner'|'member'}`, `PATCH /teams/:id/members/:userId {role}`, `DELETE /teams/:id/members/:userId` (anyone may leave)

## Teams on boards

- `GET /boards/:id/members` → `{members, teams: [{teamId, name, color, avatarUrl, role, memberCount, isMine}], canManage}`
- `POST /boards/:id/teams {teamId, role?}`, `PATCH /boards/:id/teams/:teamId {role}`, `DELETE /boards/:id/teams/:teamId`
- Effective role = highest of your direct role and every team role (admins = owner; viewer/guest accounts clamp to viewer; guests get team access only on shareable boards). New team members on a board get a `board_invite` notification (`payload.teamId/teamName`).

## People cells with teams

Value: `{userIds: [...], teamIds?: [...]}` (`teamIds` only stored when non-empty; unknown keys rejected; team ids must be teams of the account). Send the full value: an editor that only writes `userIds` drops teams. Newly assigned team members are notified (`assigned`, once per person). "Assigned to me" (`me` in People filters, My Work, `POST /items/query` with your id or `me`) includes your teams. Filters may also name a team id directly.

## Team mentions

`@[Design](team:<teamId>)` in update markdown → doc node `{type:'mention', label, teamId}`. Every active member is notified once (deduped with direct and board mentions); the notification payload has `teamId` when reached only through the team.

## Board permission modes

`PATCH /boards/:id {permissionMode, assignedColumnId?}` (owners/admins). Modes: `edit_everything` (default), `edit_content`, `edit_assigned_rows` (uses `assignedColumnId`, a People column; null = any People column of the row's level; a subitem is editable when it or its parent is assigned), `view_only`. Updates (comments) are allowed in every mode for non-viewers. Owners and admins are never restricted.

`GET /boards/:id` adds: `permissionMode`, `assignedColumnId`, `folderId`, `teams`, and
`me: {userId, role, canEdit, canManage, canEditStructure, canCreateItems, canEditAllItems, canPostUpdates, teamIds}`.
When `canEditAllItems` is false, an item is editable if its assigned column holds your id or one of `teamIds`. `GET /items/:id` → `canEdit` per item. Each column carries `canEdit`.

## Column permissions

`PUT /columns/:id/permissions {permissions: {edit?: {userIds, teamIds} | null, view?: {userIds, teamIds} | null} | null}` (owners/admins). Columns expose `permissions`. Columns you cannot view are **omitted** from board/item payloads and their cells stripped everywhere (paged items, cross-board query, search, CSV, activity, realtime). Realtime `cell.changed` for a hidden column arrives with `value: null, previous: null, redacted: true` (seq stays gapless); clients should ignore unknown columns. Documents in a hidden Files column are hidden too: omitted from `GET /items/:id/files`, their version history answers 404, and `file.added` / `file.version_*` frames carry only ids (docs/api/file-versions.md). Permission changes emit `board.updated {columnPermissions}` → refetch.

## Workspaces and folders

- `GET /workspaces` → `[{id, name, description, kind: 'open'|'closed', myRole, isMember, canManage, canAddBoards, folders: [{id, name, color, parentFolderId, position}], boards: [{id, name, type, folderId, updatedAt, isFavorite}]}]`. A closed workspace you only reach through a board you were added to has `isMember: false`, no folders.
- `POST /workspaces {name, description?, kind?}` (you become owner), `GET|PATCH /workspaces/:id`, `DELETE /workspaces/:id?moveBoardsTo=<id>`
- `GET /workspaces/:id/members`, `POST /workspaces/:id/members {userIds, role?}`, `PATCH|DELETE /workspaces/:id/members/:userId`
- `POST /workspaces/:id/folders {name, color?, parentFolderId?}` (one nesting level), `PATCH /folders/:id {name?, color?, parentFolderId?, position?}`, `DELETE /folders/:id` (contents move up a level)
- `POST /boards/:id/move {workspaceId?, folderId?: id|null}` (board owners/admins); `POST /boards` accepts `folderId`.
- Closed workspace: its `main` boards are visible only to workspace members/owners (and admins); private/shareable boards inside follow their own membership.
