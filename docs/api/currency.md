# Currency columns and the budget roll-up

A `currency` column holds money: an exact decimal amount in an ISO 4217
currency. Definition: `modules/columns/types/currency.ts`; arithmetic:
`modules/columns/money.ts`; roll-up: `modules/budget`.

## Settings

| Key | Default | Meaning |
| --- | --- | --- |
| `currency` | the organisation's currency (Settings → Locale, e.g. `ETB`) | ISO 4217 code; filled in when the column is created without one |
| `decimals` | `2` | 0–6; amounts are rounded to this on write |
| `display` | `symbol` | `symbol` (`Br 1,250.00`) or `code` (`ETB 1,250.00`); clients format with the org number format |
| `budgetRole` | none | `budget`, `committed` or `actual` — counted by the budget roll-up |
| `summary` | sum | `none` hides the footer |

## Value

```json
{ "amount": "1250.50", "currency": "ETB" }
```

- `amount` is a **decimal string**, never a float. Writes accept a string
  (`"1250.5"`, `"+3"`, `"-0.125"`) or, for convenience, a JSON number (its
  shortest text is parsed — no exponents). It is rounded **half away from
  zero** to the column's decimals (`"2.675"` → `"2.68"`, where a float would
  give 2.67) and stored with exactly that many fraction digits. At most 15
  integer digits.
- `currency` defaults to the column's; a cell may name another currency
  (an imported USD invoice on an ETB board).
- 400 for anything else (`"1,250"`, `"1e3"`, unknown codes, extra keys).

## Reading

- **Filters and sorting** treat it as a number (the amount as float8, in SQL
  and in memory alike — the differential tests cover it). The currency is not
  part of the comparison.
- **Formulas and mirrors** read the amount as a number.
- **CSV** exports the plain amount (`1250.50`); **Excel** writes a native
  number with a number format such as `#,##0.00 "ETB"`.
- **Footers** (client) sum **per currency** with exact decimal arithmetic —
  different currencies are never added together.

## Budget roll-up

`GET /v1/boards/:id/budget-summary` (boards:read):

```json
{
  "boardId": "…",
  "columns": [{ "id": "…", "title": "Budget", "role": "budget", "currency": "ETB" }, …],
  "totals": [
    { "currency": "ETB", "budget": "200000000.30", "committed": "150000000.00",
      "actual": "0.20", "available": "50000000.10", "itemCount": 2 },
    { "currency": "USD", "budget": "1000.00", "committed": "0.00",
      "actual": "1200.50", "available": "-200.50", "itemCount": 1 }
  ],
  "groups": [{ "groupId": "…", "title": "Phase 1", "totals": [ … ] }, …]
}
```

- Sums every live top-level item's cells in the currency columns that have a
  `budgetRole`, per currency (sorted by code), for the board and per group.
- `available = budget − committed − actual` (negative = over budget).
- Totals are exact decimal strings with the most decimals any contributing
  column uses. Columns hidden from the caller by column permissions do not
  count.
- The mobile Dashboard view shows it as the **Budget** widget when the board
  has columns with a budget role.
