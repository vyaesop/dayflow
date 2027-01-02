# Formula language

Engine: `apps/api/src/modules/relations/formula/` (pure TypeScript: `parser.ts` → AST, `index.ts`
compile/type-check/evaluate, `functions.ts`, `values.ts`). No `eval`. A Dart port should follow this
document and the spec cases in `formula.spec.ts`.

## Grammar

```
formula        := expression EOF
expression     := comparison
comparison     := concat ( ("=" | "==" | "<>" | "!=" | "<" | "<=" | ">" | ">=") concat )*
concat         := additive ( "&" additive )*
additive       := multiplicative ( ("+" | "-") multiplicative )*
multiplicative := unary ( ("*" | "/") unary )*
unary          := ("-" | "+") unary | power
power          := primary ( "^" unary )?            -- right-associative; -2^2 = -4, 2^-1 = 0.5
primary        := NUMBER | STRING | BOOLEAN | REF | call | "(" expression ")"
call           := IDENT "(" [ expression ( ("," | ";") expression )* ] ")"
```

Tokens (whitespace between tokens is ignored):

- `NUMBER`: `12`, `1.5`, `.5`, `1e3`, `2.5E-2`.
- `STRING`: `"…"` or `'…'`. Escapes: doubled quote (`"say ""hi"""`), `\"`, `\'`, `\\`, `\n`, `\t`.
- `BOOLEAN`: `TRUE` / `FALSE` (any case, not followed by `(`).
- `REF`: `{…}` — `\}`, `\{` and `\\` escape inside; surrounding spaces trimmed.
- `IDENT`: `[A-Za-z_][A-Za-z0-9_]*`, a function name (case-insensitive). A bare identifier that is not
  TRUE/FALSE or a call is an error ("wrap column names in {curly braces}").
- `!=` is `<>`, `==` is `=`. Limits: 2000 characters, nesting depth 64.

## References

Resolution order for `{name}`: `@name` (the item name) → a column id → a column title
(case-insensitive, trimmed; two columns with that title is an error) → `Title#start|end|from|to`
(timeline/date ends) → `Name` / `Item name` / `Item` (the item name) → error. A formula may not
reference its own column; cycles across formula columns are rejected at save (and evaluate to `#CYCLE!`
if they ever exist). Only columns of the formula's level (items or subitems) are visible.

Saved formulas are **canonical**: every reference becomes `{<columnId>}`, `{<columnId>#start}`,
`{<columnId>#end}` or `{@name}`; the author's spacing is kept. Editors show titles by substituting them
(the validate endpoint returns `display`). A reference to a deleted or hidden column evaluates to `#REF!`.

Column values as formula values:

| column | value |
|---|---|
| number, rating | number (blank when empty) |
| vote, files | count |
| item_id / auto_number | serial / position |
| checkbox | boolean |
| date | date (with time when set) |
| creation_log, last_updated | date-time (server local) |
| timeline | `#start`/`#end` → date; plain → text `"YYYY-MM-DD - YYYY-MM-DD"` |
| status | label text |
| dropdown, tags | labels joined `", "` |
| people | names joined `", "` |
| text, long_text, email, phone, link, location | text (url / address) |
| formula | its result |
| mirror | number → number, date → range start, others → display text |
| progress | percent (number) |
| time_tracking | hours (decimal number) |
| connect_boards, dependency | linked names joined `", "` |

## Values and coercion

Types: number, text, boolean, date (a calendar day, optionally with time), blank, error.

- Dates are *floating*: a day has no time zone, arithmetic is in whole UTC days, so `DAYS()` across a
  daylight-saving change is exact. `TODAY()`/`NOW()` use the server's local calendar.
- Arithmetic: blank → 0, booleans → 1/0, numeric text → number, other text → `#VALUE!`. Text that is an
  ISO date (`"2026-01-31"`) is a date in `+`/`-` and in date parameters.
- `date + n`, `n + date`, `date - n` → date (n truncated to whole days for dates without time);
  `date - date` → days (fractional when a time is involved); `date + date`, `n - date`, `date * …` are
  errors.
- `/` by 0, `MOD(x,0)`, `AVERAGE()` of nothing, `0^-n` → `#DIV/0!`. Non-finite results, `SQRT(-1)`,
  `POWER(-8, .5)` → `#NUM!`.
- `&` and text functions convert: numbers print with ≤12 significant digits (`0.1+0.2` → `0.3`),
  booleans as `TRUE`/`FALSE`, dates as `YYYY-MM-DD[ HH:mm]`, blank as `""`. Results over 10 000
  characters → `#VALUE!`.
- Comparison: numbers numerically; text case-insensitively (code-point order of lower-cased text);
  number vs numeric text numerically; dates by time (ISO text compared as a date); blank equals `0`,
  `""` and `FALSE`; blank is before any date.
- Truthiness (IF/AND/OR/NOT): blank, `0`, `""`, `"false"` are false.
- Errors propagate through operators and functions (IF/SWITCH only evaluate the chosen branch).
  Codes: `#DIV/0!`, `#VALUE!`, `#REF!`, `#NAME?`, `#NUM!`, `#N/A`, `#CYCLE!`.

Text functions count Unicode code points (`LEN("🚀") = 1`, combining marks count separately).

## Functions

| function | notes |
|---|---|
| `IF(cond, then[, else])` | missing else → blank |
| `AND(…)`, `OR(…)`, `NOT(x)` | |
| `SWITCH(x, case1, result1, …[, default])` | `=` semantics; no match and no default → `#N/A` |
| `ISBLANK(x)` | blank or `""` |
| `SUM(…)`, `AVERAGE(…)` | skip blanks and non-numeric text |
| `MIN(…)`, `MAX(…)` | of numbers (0 when none), or of dates when every non-blank argument is a date |
| `ROUND(x[, d])`, `ROUNDUP`, `ROUNDDOWN` | half away from zero / away / toward zero; `d` may be negative; `1.005→1.01` |
| `ABS`, `MOD(a, b)` (sign of b), `POWER(a, b)`, `SQRT` | |
| `CONCATENATE(…)` | |
| `LEFT(s[, n=1])`, `RIGHT(s[, n=1])`, `LEN(s)` | n < 0 → `#VALUE!` |
| `UPPER`, `LOWER`, `TRIM` | TRIM also collapses inner whitespace |
| `REPLACE(s, start, count, new)` | 1-based |
| `SUBSTITUTE(s, old, new[, instance])` | |
| `TEXT(x[, pattern])` | numbers: `0`/`#` digits, `,` grouping, `.` decimals, trailing `%` ×100, literal prefix/suffix (`"$#,##0.00"`); dates: FORMAT_DATE tokens |
| `FORMAT_DATE(date[, pattern])` | default `MMM D, YYYY`; tokens `YYYY YY MMMM MMM MM M DD D dddd ddd HH H hh h mm ss A a`, `[literal]` |
| `TODAY()`, `NOW()` | |
| `DAYS(end, start)` | blank when either is blank |
| `WORKDAYS(end, start)` | Mon–Fri, both ends inclusive, negative when end < start |
| `ADD_DAYS(date, n)` | |
| `YEAR`, `MONTH`, `DAY`, `WEEKNUM` | WEEKNUM is ISO-8601 |
| `DATEVALUE(text)` | `YYYY-MM-DD` or `YYYY-MM-DD[T ]HH:mm[:ss]`, else `#VALUE!` |
| `ETDATE(date[, style])` | the date in the Ethiopian calendar as text: `"Megabit 22, 2018"`; style `"translit"` (default), `"geez"` (`"መጋቢት 22, 2018"`) or `"english"` (approximate Gregorian month name); other styles → `#VALUE!` |
| `ETYEAR(date)`, `ETMONTH(date)`, `ETDAY(date)` | Ethiopian year, month (1–13; 13 = Pagume) and day |
| `EFY(date)` | Ethiopian fiscal year (Hamle 1 – Sene 30), numbered by the EC year it ends in: `EFY("2024-07-08")` = 2017 |

The Ethiopian functions read the stored (Gregorian) date's calendar day; they
work the same whatever the organisation's calendar setting. See
[ethiopian-calendar.md](ethiopian-calendar.md).

## Save-time validation

`POST /boards/:id/columns` / `PATCH /columns/:id` with `{formula}` (or `POST /boards/:id/formulas/validate`)
reject with 400 `Formula error: …(at position N)` for syntax errors, unknown columns/functions, wrong
argument counts, circular references, and static type errors: a date where a number is required
(`{Due} * 2`, `SQRT(TODAY())`), non-numeric text literals where a number is required (`SQRT("abc")`), a
number/boolean or a non-date text literal where a date is required (`YEAR(5)`), `date + date`,
`number - date`. The inferred `resultType` (`number`, `text`, `boolean`, `date`, or `any` when branches
differ) is stored and decides how the column filters and sorts.

## Cell values

`{type:'number'|'text'|'boolean'|'date', value, display}`; dates as `YYYY-MM-DD[ HH:mm]`; blank → `null`;
errors `{type:'error', error:{code, message}, display: code}` — never an HTTP error.
