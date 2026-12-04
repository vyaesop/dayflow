# Ethiopian calendar

Dayflow can show and compute dates in the Ethiopian calendar (EC), the
Gregorian calendar (GC), or both. It is a platform feature: the organisation
setting `locale.calendar` (`gregorian | ethiopian | both`) and the per-user
override `calendarDisplay` decide what each person sees
([settings.md](settings.md)).

## Storage rule

**Dates are always stored as Gregorian ISO `YYYY-MM-DD`** (date cells,
timelines, due dates, timestamps). Nothing in the database is Ethiopian.
Conversion happens only:

* at display and input (the Flutter formatter and date picker), and
* in calendar-aware computations: date presets, report roll-ups and the
  `ET*`/`EFY` formula functions.

Changing the calendar setting never rewrites data.

## Conventions

| | |
| --- | --- |
| Era | Amete Mihret. Meskerem 1, 1 EC = Julian Day Number 1 724 221 (29 Aug 8 CE Julian). |
| Months | 12 months of 30 days, then Pagume (month 13) with 5 days, or 6 in a leap year. |
| Leap year | EC year `y` is a leap year when `(y + 1) % 4 == 0` (… 2011, 2015, 2019 …). Its Pagume has 6 days. |
| New year (Enkutatash) | Meskerem 1 = 11 September, or 12 September in the GC year before a Gregorian leap year (1900–2099). E.g. Meskerem 1 2016 = 12 Sep 2023, Meskerem 1 2017 = 11 Sep 2024. |
| Gregorian | Proleptic Gregorian, plain y/m/d without time zones. |
| Weekday | Same as Gregorian (weeks do not change). Week start comes from `locale.weekStart`. |

### Month names

Month names stay in Amharic transliteration in every UI language. Ge'ez script
is used when the UI language is Amharic (`am`, ready for when it ships). The
English name is an approximate equivalent for reports and tooltips.

| # | Transliteration | Ge'ez | ≈ English | Starts (non-leap) |
| -- | -- | -- | -- | -- |
| 1 | Meskerem | መስከረም | September | Sep 11 |
| 2 | Tikimt | ጥቅምት | October | Oct 11 |
| 3 | Hidar | ኅዳር | November | Nov 10 |
| 4 | Tahsas | ታኅሣሥ | December | Dec 10 |
| 5 | Tir | ጥር | January | Jan 9 |
| 6 | Yekatit | የካቲት | February | Feb 8 |
| 7 | Megabit | መጋቢት | March | Mar 10 |
| 8 | Miyazia | ሚያዝያ | April | Apr 9 |
| 9 | Ginbot | ግንቦት | May | May 9 |
| 10 | Sene | ሰኔ | June | Jun 8 |
| 11 | Hamle | ሐምሌ | July | Jul 8 |
| 12 | Nehase | ነሐሴ | August | Aug 7 |
| 13 | Pagume | ጳጉሜን | — | Sep 6 |

Weekdays: Ehud እሑድ (Sun), Segno ሰኞ, Maksegno ማክሰኞ, Rob ረቡዕ, Hamus ሐሙስ,
Arb ዓርብ, Kidame ቅዳሜ.

### Quarters

* **EC calendar quarters** (used by `this_quarter` etc. for EC users):
  Q1 Meskerem–Hidar, Q2 Tahsas–Yekatit, Q3 Megabit–Ginbot,
  **Q4 Sene–Pagume** (Pagume joins the last quarter, so Q4 has 95/96 days).

### Ethiopian fiscal year (EFY)

The Ethiopian government's fiscal year runs **Hamle 1 – Sene 30**
(8 July – 7 July; Hamle 1 falls on 8 July in every year from 1900 to 2099).

**Numbering:** an EFY is named after the EC year in which it **ends**, as in
federal budget proclamations: "the 2017 EFY budget" covers Hamle 1, 2016 EC –
Sene 30, 2017 EC = **8 Jul 2024 – 7 Jul 2025**. So Hamle, Nehase and Pagume of
EC year `y` belong to EFY `y + 1`; every other month belongs to EFY `y`.

EFY quarters:

| Quarter | Months | ≈ Gregorian |
| -- | -- | -- |
| Q1 | Hamle, Nehase, Pagume, Meskerem | 8 Jul – 10 Oct (11 Oct after a leap Pagume) |
| Q2 | Tikimt, Hidar, Tahsas | Oct – early Jan |
| Q3 | Tir, Yekatit, Megabit | Jan – early Apr |
| Q4 | Miyazia, Ginbot, Sene | Apr – 7 Jul |

### Ethiopian clock (optional)

The Ethiopian day starts at dawn: 06:00 is 12 o'clock "day", 07:00 is 1,
17:59 is 11:59 day; 18:00 is 12 o'clock "night" and 05:00 is 11 night.
`toEthiopianTime` / `fromEthiopianTime` (TS and Dart) and
`DfFormat.ethiopianTime` implement it. Times are still shown in the 24/12-hour
Western clock by default.

## Display modes (Flutter)

The effective calendar is `calendarDisplay ?? locale.calendar`.

| Mode | Full date | Month-day | Calendar view |
| -- | -- | -- | -- |
| `gregorian` | `Sep 22, 2024` | `Sep 22` | Gregorian months |
| `ethiopian` | `Meskerem 12, 2017` | `Meskerem 12` | EC months (Pagume as a 5/6-day month) |
| `both` | `Meskerem 12, 2017 · Sep 22, 2024` | `Meskerem 12 · Sep 22` | EC months, Gregorian day numbers and span shown small |

* `DfFormat.date / monthDay / shortDate / monthYear / dateTime / relative*`
  read the mode from `OrgScope`, so cells, item cards, activity, My Work,
  notifications and dashboards all follow it. Context-less helpers
  (`formatFullDate`, `formatMonthDay`, `formatCompactDay`,
  `formatTimelineLabel`) use `CalendarPrefs.current`, which the app keeps in
  sync with the settings.
* `showDfDatePicker` opens the Material picker for Gregorian users and the
  Ethiopian picker (day grid per EC month, 13-month grid per year, Pagume with
  5/6 days, Gregorian hint in `both`) otherwise. It always returns a Gregorian
  date. Date, timeline and filter editors use it.
* The calendar view and the picker start weeks on `locale.weekStart`.

## Date presets

Saved-view and inline filters accept presets for date columns. They resolve
server-side to an inclusive Gregorian range (`view-query.ts` for the
in-memory engine and `view-sql.ts` for SQL use the same `resolveDateRange`),
so SQL only compares `YYYY-MM-DD` ranges. The Flutter view engine mirrors it.

| Preset | Gregorian requester | Ethiopian requester (`ethiopian` or `both`) |
| -- | -- | -- |
| `today`, `yesterday`, `tomorrow`, `past`, `future` | calendar days | same |
| `this_week`, `last_week`, `next_week` | 7 days from `weekStart` | same |
| `this_month`, `last_month`, `next_month` | GC month | **EC month; Pagume is its own month** |
| `this_quarter`, `last_quarter`, `next_quarter` | GC quarter | EC calendar quarter (Q4 = Sene–Pagume) |
| `this_year`, `last_year`, `next_year` | GC year | EC year (Meskerem 1 – Pagume 5/6) |
| `this_efy`, `last_efy`, `next_efy` | EFY | EFY |
| `this_efy_quarter`, `last_efy_quarter`, `next_efy_quarter` | EFY quarter | EFY quarter |

"Requester" is the caller of the paged endpoint/export (for a saved view: the
person looking at it). `both` counts as Ethiopian because the EC date is the
primary one in that mode. "Today" is taken in the user's time zone, else the
organisation's when one is configured, else the API process's local day.

Automation conditions use the same presets with the organisation's calendar
and week start in the rule's time zone, and monthly/quarterly automation
schedules can follow EC months, EC quarters or EFY quarters
([automations.md](automations.md)). My Work (`GET /v1/my-work`) buckets by
the requester's today (their time zone) and week (`locale.weekStart`; EC
weeks are the same weeks) and echoes the bounds in `range`.

## Reports

`fiscalPeriodOf(date, calendar)` (`apps/api/src/common/ethiopian-calendar.ts`)
returns `{ year, quarter, month, key, label, monthKey, monthLabel }`:
EFY/EFY quarter/EC month for `ethiopian`, Gregorian year/quarter/month for
`gregorian`. `SettingsService.calendarFor(accountId)` gives the organisation's
reporting calendar (`both` → `ethiopian`). Agile reports use it
(`created-vs-resolved?groupBy=month|quarter`, velocity `period`, see
[agile.md](agile.md)); budget roll-ups should use the same helper.

## Formulas

`ETDATE(date[, style])`, `ETYEAR`, `ETMONTH`, `ETDAY`, `EFY` — see
[formulas.md](formulas.md).

## Implementation and tests

* TypeScript: `apps/api/src/common/ethiopian-calendar.ts`.
* Dart: `apps/mobile/lib/core/calendar/ethiopian_calendar.dart` (identical
  behaviour), `calendar_prefs.dart`, `lib/ui/widgets/df_date_picker.dart`.
* Shared vectors: `packages/contracts/calendar/ethiopian-vectors.json`
  (1 300+ dates, 1900–2100: every Enkutatash, every Pagume 5/6, every Hamle 1
  and Sene 30, Gregorian leap days, random days). They are generated by
  `generate-vectors.py` from the **Julian calendar** (Meskerem 1 = Julian
  29/30 August), independently of both implementations, and checked against
  published dates (Enkutatash 2016/2017, Genna, Timket). Both test suites load
  the same file.
