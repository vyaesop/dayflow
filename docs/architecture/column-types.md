# Column types

Every board column has a type (`status`, `number`, `formula`, …). Each type is
one **definition**: a description of its value, settings, filtering, SQL,
export, transfer and formula/mirror behaviour. A **registry** looks the
definition up. The API and the Flutter client each keep a registry. No code
outside the definitions switches on `column.type` to decide how a value
behaves.

To add a type you write:

| Step | Where | Notes |
|---|---|---|
| 1. Enum value + migration | `apps/api/src/db/schema/enums.ts`, `apps/api/drizzle/` | The **only** database step. |
| 2. API definition | `apps/api/src/modules/columns/types/<type>.ts` + one line in `types/index.ts` | |
| 3. Dart definition | `apps/mobile/lib/features/board/column_types/` + one line in `column_type_registry.dart` | |
| 4. l10n strings | `apps/mobile/lib/l10n/app_{en,es,zh}.arb`, then `flutter gen-l10n` | |
| 5. Tests | value/settings unit tests; the registry contract tests cover the rest | |

## API

```
apps/api/src/modules/columns/
  column-type.ts      ColumnTypeDefinition and the shared read-path types (QueryColumn, QueryItem, FieldKind…)
  helpers.ts          validation, cell-reading and SQL building blocks shared by definitions
  registry.ts         ColumnTypeRegistry, the `columnTypes` instance, ALL_COLUMN_TYPES (= the enum)
  registry.spec.ts    contract test (every enum value defined; capabilities and SQL fragments consistent)
  types/index.ts      COLUMN_TYPE_DEFINITIONS — the registration list
  types/*.ts          one definition per type (shared shapes: text-like.ts, option-list.ts, links.ts, item-meta.ts)
```

### What a definition declares

| Member | Used by |
|---|---|
| `id`, `storage` (`cell` / `item` / `computed` / `links`) | `COMPUTED_COLUMN_TYPES`, `LINK_COLUMN_TYPES`, the SQL fallback reason |
| `capabilities` — `editable`, `filterable`, `sortable` (false only for a filterable type whose `sortKey` is always null, e.g. `geo`), `groupable` (kanban lanes), `schedulable` (calendar `dateColumnId`, formula `#start`/`#end`) | `isReadOnlyColumnType`, `validateViewConfig` |
| `defaultSettings()`, `normalizeSettings(input)` | `defaultSettingsFor`, `normalizeColumnSettings` (which adds the common `summary`/`description` keys) |
| `prepareSettings(settings, env)` (optional, async) | column create/update (`BoardWritesService`): database checks and org defaults — referenced users, teams and columns exist, the org currency. `env` is a `ColumnSettingsEnv` |
| `normalizeValue(raw, settings)` | `normalizeColumnValue` (cell writes, automations, bulk writes). `null`/`undefined` never reach it; they clear the cell. Read-only types throw. |
| `filter` — `kind(column)`, `value(cell, item, column, kind)`, optional `sortKey(value, column, ctx)`, optional `resolvesMe` (choice ids that include people: `me` expands to the viewer and their teams) | `view-query.ts`: filtering, sorting and conditional colours (the specification) |
| `sql` — fragments `text` / `date` / `number` / `hasIds` / `idProbes` / `checked`, plus an optional `sortKey`, **or** `'in-memory'` | `query/view-sql.ts` (paged items endpoint). `'in-memory'` makes `compileView` return `{ ok: false }` and the view is evaluated by `applyView` |
| `display(cell, column, item, ctx)` | CSV export, Excel, automation templates |
| `exportNumber(cell)` | Excel: keeps the cell a native number |
| `exportFormat(cell, column)` | Excel: the number format of that native number (currency: `#,##0.00 "ETB"`) |
| `searchKey: 'text'` | full-text search over cells (only `text` is covered by the GIN index) |
| `formula` — `type(settings, part)`, `value({cell, raw, item, settings, part, memberNames})` | formula type-checking (`refType`) and evaluation (`referenceValue`) |
| `mirror` — `kind`, `number` / `text` / `span` | mirror columns that target this type |
| `transfer` — `mapped`, `remapValue`, `remapSettings` | move to board (`planColumnMapping`, `remapCellValue`), duplicate board (`remapRelationSettings`) |

The operator semantics stay in `view-query.ts` and `view-sql.ts`. These
include "negative operators are true for an empty cell", date presets and
NULLS LAST sorting. They are generic over the **filter kind**. A definition
only says where its comparable value lives, in memory and in SQL. The
compiler asks for exactly the fragments the kind needs:

| kind | SQL fragments | operators |
|---|---|---|
| text | `text` | contains, not_contains, is, is_not, is_empty, is_not_empty |
| choice / people | `hasIds`, `idProbes` | is_any_of, is_none_of, is_empty, is_not_empty |
| files | `hasIds` | is_empty, is_not_empty |
| date | `date` (a `YYYY-MM-DD` string) | is, is_before, is_after, is_between, is_empty, is_not_empty |
| number | `number` (float8, NULL when empty) | eq, neq, gt, gte, lt, lte, is_empty, is_not_empty |
| checkbox | `checked` | is_checked, is_not_checked |
| relation | — (link-backed, always in memory) | contains, not_contains, is_empty, is_not_empty |
| geo | `hasIds`, `bbox` (four float8: min/max lng/lat) | is_empty, is_not_empty, within_bbox |

A definition's SQL and in-memory paths **must agree** on every value. The
differential tests enforce this against Postgres:

- `test/integration/query-differential.int.ts`: random boards × random
  configs.
- `test/integration/column-registry.int.ts`: every SQL-compilable type ×
  every operator, with values drawn through the type's own accessor.

If a type cannot be expressed exactly in SQL, declare `sql: 'in-memory'`.
Never approximate it.

**Module cycles.** A few relation modules (`relations/mirror.ts`,
`relations/formula/index.ts`) import the registry, and some definitions
import from them. Definitions must therefore only use imported values
**inside functions**, never at module scope.

### What still switches on a specific type (on purpose)

These checks are about domain meaning, not value handling. They name the
type they mean. Examples:

- Workflows apply to `status` columns.
- Agile hooks react to `sprint`, `item_type` and `status` changes.
- `assignedUserIds` notifies people assigned in a `people` cell.
- `files` cells own attachment rows and are never copied.
- Dependencies shift `date`/`timeline` cells.
- Relation settings validation looks up connect/mirror targets in the database.
- The SQL auto-number window is used only for `auto_number`.
- Import coercion (`platform/imports/coerce.ts`) parses spreadsheet text per
  importable type.

A new type normally needs none of these.

## The database step

`column_type` is a Postgres enum, so a new type needs an enum value. Nothing
else in the schema changes: cells are `jsonb` in `column_values`.

1. Add the id to `columnType` in `apps/api/src/db/schema/enums.ts`.
2. Generate the migration, with `DB_LIVE_URL` empty so nothing points at a
   hosted database:

   ```sh
   cd apps/api && DB_LIVE_URL= npx drizzle-kit generate
   ```

   It produces a one-liner like:

   ```sql
   ALTER TYPE "public"."column_type" ADD VALUE 'approval';
   ```

`ALL_COLUMN_TYPES` is `columnType.enumValues`. `ColumnTypeRegistry` throws at
startup when the enum and the registered definitions disagree, and the
contract test fails too. You cannot ship one without the other.

## Flutter client

```
apps/mobile/lib/features/board/column_types/
  column_type_definition.dart   abstract ColumnTypeDefinition (+ FallbackColumnType, shared helpers)
  column_type_registry.dart     ColumnTypes.all (picker order), ColumnTypes.of(type), pickable
  choice_types.dart, people_types.dart, date_types.dart, text_types.dart,
  number_types.dart, simple_types.dart, board_info_types.dart, relation_types.dart
```

A definition overrides only what it needs. Every hook defaults to the
behaviour of an unknown type:

| Hook | Used by |
|---|---|
| `pickerIcon`, `boardInfo`, `icon` | column picker (`columns_sheet.dart`). `pickerIcon: null` keeps the type out of the picker. |
| `label(l10n)`, `sentenceLabel(l10n)` | picker, column menus (`board_actions.dart`) |
| `defaultWidth` | board grid |
| `chip(CellChipRequest)`, `edit(CellEditRequest)` | cell rendering and editing in the grid, item card, item detail and subitems (`cell_editors.dart`) |
| `fieldKind`, `textValue` / `choiceIds` / `dateValue` / `numberValue`, `sortKey` | client filter engine (`view_engine.dart`) |
| `summarize(column, items, locale:)`, `hasFooterSummaryToggle`, `footerHint(l10n)` | footer summaries, column settings sheet |
| `detailPanel(CellDetailPanelRequest)` | item card: a full-width panel instead of the cell row (approval) |
| `filterOptions(column, l10n)`, `resolvesMe` | filter builder values of a choice kind; `me` in choice filters |

`chip` and `edit` implementations live as public functions in
`cell_editors.dart`, for example `statusCellChip` and `editStatusCell`,
because they reuse that file's private sheets and widgets. The definition
points at them.

Types that exist only on the API are registered as `FallbackColumnType('…')`
and behave exactly as an unknown type: no filter kind, default width, not
editable, not in the picker. No type uses it today: the relation and computed
types (`dependency`, `connect_boards`, `mirror`, `formula`, `time_tracking`,
`progress`) live in `column_types/relation_types.dart`, with their editors and
settings sheets in `lib/features/board/relations/`. Read-only types
(`formula`, `mirror`, `progress` among them) are also listed in
`readOnlyColumnTypes` (`lib/core/models/models.dart`).

`sprint` and `item_type` (`column_types/agile_types.dart`) render and edit
on mobile but stay out of the picker: the board's agile settings create them.
Their chips resolve sprint names and type definitions through
`AgileColumnDirectory` (column → board, filled when a board loads) and the
agile providers in `lib/features/agile/`.

### l10n

Strings live in `apps/mobile/lib/l10n/app_en.arb`, which is the template, and
in `app_es.arb` and `app_zh.arb`. `test/l10n_test.dart` fails unless every
locale file has exactly the template's keys. Each type uses these keys:

- `colType<Name>`: the display name, e.g. `"colTypeApproval": "Approval"`.
- `boardColumnType<Name>`: the lower-case form used inside sentences, e.g.
  `"approval"`.
- `colSettingsFooterHint<Name>`: only when `hasFooterSummaryToggle` is true.

Run `flutter gen-l10n` in `apps/mobile` and commit the regenerated
`lib/l10n/app_localizations*.dart`.

## Worked example: an `approval` column

> The real `approval` and `currency` types now ship (see
> [approvals.md](../api/approvals.md), [currency.md](../api/currency.md)).
> The approval type is read-only for cell writes — its actions are endpoints —
> and uses `prepareSettings`, `resolvesMe`, and on the client
> `detailPanel` (item-card panel) and `filterOptions` (choice values offered
> by the filter builder). The sketch below remains as a minimal example.

The column holds a reviewer decision: `{decision: 'approved' | 'rejected' |
'pending', by?: userId, at?: ISO timestamp}`. It filters like a choice and
sorts in decision order.

**1. Enum + migration.** Add `'approval'` to `columnType` in `enums.ts`, then
run `DB_LIVE_URL= npx drizzle-kit generate`. The migration is:

```sql
ALTER TYPE "public"."column_type" ADD VALUE 'approval';
```

**2. API definition:** `apps/api/src/modules/columns/types/approval.ts`

```ts
import { BadRequestException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { ColumnTypeDefinition } from '../column-type';
import { asRecord, capabilities, containsProbe, isEmpty, positionSortKey, UUID } from '../helpers';

const DECISIONS = ['pending', 'approved', 'rejected'] as const;

export const approvalType: ColumnTypeDefinition = {
  id: 'approval',
  storage: 'cell',
  capabilities: capabilities({ groupable: true }),

  normalizeValue(raw) {
    const value = asRecord(raw, 'approval');
    if (isEmpty(value.decision)) return null;
    if (!DECISIONS.includes(value.decision as never)) throw new BadRequestException('decision must be pending, approved or rejected');
    if (value.by !== undefined && (typeof value.by !== 'string' || !UUID.test(value.by))) throw new BadRequestException('by must be a user id');
    return value.by ? { decision: value.decision, by: value.by } : { decision: value.decision };
  },

  // Filters as a choice whose "ids" are the decisions; sorts pending → approved → rejected.
  filter: {
    kind: () => 'choice',
    value: (cell) => (typeof cell?.decision === 'string' ? [cell.decision] : []),
    sortKey: (value) => positionSortKey(value, DECISIONS.map((id) => ({ id }))),
  },
  sql: {
    hasIds: (r) => sql`(jsonb_typeof(${r.cell()} -> 'decision') = 'string')`,
    idProbes: (r, id) => [containsProbe(r.cell(), { decision: id })],
    sortKey: (r) => ({
      expr: sql`(case when jsonb_typeof(${r.cell()} -> 'decision') = 'string' then coalesce(array_position(${sql.param([...DECISIONS])}::text[], ${r.cell()} ->> 'decision') - 1, ${DECISIONS.length})::float8 end)`,
      type: 'number',
    }),
  },

  display: (cell) => (typeof cell?.decision === 'string' ? cell.decision : ''),
  formula: { type: () => 'text', value: ({ cell }) => (typeof cell?.decision === 'string' ? cell.decision : null) },
  mirror: { kind: 'text', text: (cell) => (typeof cell.decision === 'string' ? cell.decision : null) },
  transfer: { mapped: true },
};
```

Register it with `import { approvalType } from './approval';` and add
`approvalType` to `COLUMN_TYPE_DEFINITIONS` in `types/index.ts`.

**3. Tests (API).**

- Add value and settings cases to `column-values.spec.ts`, e.g.
  `normalizeColumnValue('approval', {}, {decision: 'nope'})` throws.
- `registry.spec.ts` covers the rest automatically: the definition exists,
  its capabilities are consistent, it has the `hasIds`/`idProbes` fragments
  a choice needs, and every operator compiles.
- Add a `case 'approval'` to `randomCell` and `'approval'` to `ALL_TYPES` in
  `test/integration/board-fixture.ts`. The first test of
  `column-registry.int.ts` fails until you do. The SQL ≡ memory differential
  then runs for every operator with values drawn through `filter.value`.

**4. Dart definition.** Add an `ApprovalColumnType` to `choice_types.dart`,
or create `approval_type.dart`:

```dart
class ApprovalColumnType extends ColumnTypeDefinition {
  const ApprovalColumnType() : super('approval');

  @override
  IconData? get pickerIcon => Icons.verified_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeApproval;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeApproval;
  @override
  FieldKind? get fieldKind => FieldKind.choice;
  @override
  List<String> choiceIds(Map<String, dynamic> cell) =>
      cell['decision'] is String ? [cell['decision'] as String] : const [];
  @override
  Widget? chip(CellChipRequest r) => approvalCellChip(r);   // in cell_editors.dart
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editApprovalCell(r); // in cell_editors.dart
}
```

Add `ApprovalColumnType()` to `ColumnTypes.all` (picker order) and the id to
the known types in `test/column_type_registry_test.dart`.

**5. l10n.** Add `colTypeApproval` / `boardColumnTypeApproval` to all three
`.arb` files, then run `flutter gen-l10n`.

**6. Run the checks.**

- API: `npm run typecheck -w @dayflow/api && npm run api:test && npm run test:int -w @dayflow/api`
- Mobile: `flutter analyze && flutter test --exclude-tags e2e`
