# Dashboards

A dashboard shows widgets fed by several boards. It is not the per-board
`dashboard` view.

## Who can do what

| | Private | Shared (`shared: true`) |
|---|---|---|
| See it | its owner | everyone in the account except guests |
| Edit or delete it | its owner | its owner and account admins |

Viewers and guests cannot create dashboards. **Numbers are worked out for the
person looking**: boards and columns they cannot see are left out, so two people
can see different totals on the same dashboard.

## Endpoints

| | |
|---|---|
| `GET /v1/dashboards` | Dashboards you can see |
| `POST /v1/dashboards` | Create one |
| `GET /v1/dashboards/:id` | One dashboard with its widgets |
| `PATCH /v1/dashboards/:id` | Change it; `widgets` replaces the whole list |
| `DELETE /v1/dashboards/:id` | Delete it |
| `GET /v1/dashboards/:id/data?today=YYYY-MM-DD` | The widgets' results; `today` is the viewer's date, used for overdue and upcoming |

## Widgets

At most 30, each with a unique `id`, a `title`, 1 to 20 `boardIds` and a `size`
(`half` or `full`).

| `type` | Extra fields | Shows |
|---|---|---|
| `number` | `metric`: `count`, `done`, `overdue`, `sum`, `average`; the last two need `columnIds` (number columns) | One figure |
| `chart` | `groupBy`: `status`, `person`, `board`, `group`; `chart`: `bar`, `pie` | Items per group |
| `battery` | | Progress by status |
| `upcoming` | | The next 10 dated items |

Subitems are not counted. Board and column ids are not checked on save, so a
dashboard stays editable after one of its boards is deleted.
