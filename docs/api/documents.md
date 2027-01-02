# Documents

A document is a title and a list of blocks. It belongs to the account, not to a
board.

## Who can do what

| `access` | Everyone else in the account (guests: nothing) |
|---|---|
| `private` (default) | Cannot see it |
| `view` | Can read it |
| `edit` | Members and admins can change it; viewers can read it |

The owner can always edit, share and delete. Account admins can do the same
with documents that are not private. Viewers and guests cannot create any.

## Endpoints

| | |
|---|---|
| `GET /v1/documents` | Documents you can open |
| `POST /v1/documents` | Create one |
| `GET /v1/documents/:id` | One document with its blocks |
| `PATCH /v1/documents/:id` | Change `title`, `blocks` (the whole list) or `access` |
| `DELETE /v1/documents/:id` | Delete it and its history |
| `GET /v1/documents/:id/versions` | Earlier versions, newest first |
| `GET /v1/documents/:id/versions/:versionId` | The content of one |
| `POST /v1/documents/:id/versions/:versionId/restore` | Make it current; the present text goes into the history |

## Blocks

`{id, type, text, checked?, boardId?}`, where `type` is `paragraph`,
`heading1`–`heading3`, `bullet`, `numbered`, `check`, `quote`, `code`, `divider`
or `board`. Text may hold `**bold**`, `_italic_`, `~~strike~~` and `` `code` ``.
Limits: 3,000 blocks, 20,000 characters a block, 1 MB a document.

`boards` in the answer maps linked board ids to names, only for boards the
reader can open.

## Two people editing

A change to the title or blocks must carry `baseVersion`, the `version` it was
made on. If someone saved in between, the answer is 409 `document_changed` with
the current `document`. The app then asks whether to use theirs or keep yours.

While a document is open and has nothing unsaved, the app looks for changes
every 15 seconds.

## History

A version is kept when someone else starts editing, or after 10 minutes of edits
by one person. The newest 100 are kept.
