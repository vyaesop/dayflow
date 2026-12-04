# Amharic (አማርኛ, `am`)

> **Status: machine-assisted first pass — needs native-speaker review before
> release.** `apps/mobile/lib/l10n/app_am.arb` was translated with machine
> assistance from `app_en.arb` (every key, ICU plurals and placeholders
> preserved and checked by `test/l10n_test.dart`). Nothing in it has been read
> by a native speaker yet. Start with the [review list](#review-first) below.

## What ships

| Where | What |
| --- | --- |
| App strings | `app_am.arb` — every key of `app_en.arb` (header `@@x-status` repeats the review note) |
| Language picker | "አማርኛ" in Settings → Language and on the welcome screen; stored as `language: "am"` (`PATCH /v1/me` now only accepts `en es zh am`) |
| Material / Cupertino widgets | `flutter_localizations` ships `am` (date pickers, text-field menus, …) — asserted in `l10n_test.dart` |
| Dates and numbers | `DfFormat` uses `intl`'s `am` data (`DateFormat.yMMMd('am')`, `NumberFormat`); Ethiopian-calendar month names are written in Ge'ez (መስከረም …) when the UI language is `am` |
| Font | **Noto Sans Ethiopic** (variable, SIL Open Font License 1.1) bundled as `apps/mobile/assets/fonts/NotoSansEthiopic-Variable.ttf`, licence text next to it (`NotoSansEthiopic-OFL.txt`, also registered in the app's licence page). It is the theme's `fontFamilyFallback` after Inter, so Ge'ez renders the same on Android, iOS and web even where the system has no Ethiopic font |
| Layout | the 200 % text-scale screen tests (`test/text_scale_test.dart`) run in `am` at phone and desktop widths |
| Public form page | `/f/<token>?lang=am` (and `Accept-Language: am`, or an organisation default of `am`); CSS font stack includes Noto Sans Ethiopic / Abyssinica SIL / Nyala / Ebrima |
| Notification emails | Recipients whose language is `am` get Amharic subject, line and footer (`notification-copy.ts`, `mail.service.ts`); nouns there stay generic (ንጥል, ሰሌዳ) |
| Terminology defaults | `termWorkspace … termUpdates` in `app_am.arb`: የሥራ ቦታ, ሰሌዳ, ምድብ, ንጥል, ንዑስ ንጥል, ዝማኔ (plurals …ዎች / …ች). Organisations override them per language under Settings → Organisation → Terminology (`terminology.am`) |

## Conventions used in the first pass

* Register: plain formal Amharic; polite second person in sentences
  ("እባክዎ … ይሞክሩ"). Buttons and menu items mostly use the short imperative
  (አስቀምጥ, ሰርዝ, ፈልግ) — some chunks used the polite form (ይፍጠሩ) for titles;
  reviewers should settle one rule.
* Kept untranslated: Dayflow, product names (Google, Microsoft Entra ID, Okta,
  Excel …), protocol names and codes (SSO, SCIM, SAML, OIDC, API, CSV, JSON),
  `@name`, keyboard keys. Arabic digits; Ethiopic punctuation (። ፣ ፤ ፦).
* Noun placeholders (`{board}`, `{items}`, …) carry the organisation's own word,
  so they never take suffixes (no `{board}ው`): prefixes (`የ{board}`, `በ{board}`,
  `ወደ {board}`) and demonstratives (`ይህ {board}`) instead. `{board}` and
  `{boardCap}` print the same word in Ge'ez.
* Fixed terms: account መለያ, organisation ተቋም, team ቡድን, column ዓምድ, view እይታ,
  status ሁኔታ, label ስያሜ, template አብነት, automation አውቶሜሽን, approval ይሁንታ,
  archive ማህደር, trash መጣያ, cancel ይቅር, delete ሰርዝ, remove አስወግድ, restore መልስ,
  condition (automations/workflows) መስፈርት.

## Review first

The ~50 strings people see on every visit, in rough order of exposure:

1. `termWorkspace`, `termWorkspaces`, `termBoard`, `termBoards`, `termGroup`,
   `termGroups`, `termItem`, `termItems`, `termSubitem`, `termSubitems`,
   `termUpdate`, `termUpdates` — the default nouns; they appear in hundreds of
   strings. Decide these first (ሰሌዳ for board and ዝማኔ for update are the
   least certain).
2. Navigation: `navHome`, `navMyWork`, `navNotifications`, `navMore`,
   `navSearch`, `navUpdateFeed`, `navFavorites`, `navSettings`.
3. Common buttons: `commonCancel`, `commonSave`, `commonDelete`, `commonDone`,
   `commonAdd`, `commonCreate`, `commonEdit`, `commonClose`, `commonTryAgain`,
   `commonSomethingWentWrong`.
4. Sign-in: `welcomeTagline`, `welcomeCreateAccount`, `authEmailLabel`,
   `authEmailHint`, `authContinueWithEmail`, `authOtpTitle`, `authOtpSubtitle`,
   `authPasswordLabel`, `authLogIn`, `settingsLogOut`.
5. Home and shell: `homeGoodMorning`, `homeGoodAfternoon`, `homeGoodEvening`,
   `shellCreate`, `shellNewBoard`, `shellSearchHint`.
6. Boards: `boardScreenNewItem`, `boardScreenItemName`, `boardMenuRename`,
   `boardMenuArchive`, `boardMenuDelete`, `boardScreenDeleteBoardBody`,
   `boardScreenArchiveItemsTitle`, `filterSheetMatchLabel`, `sortSheetEmpty`.
7. My Work, updates, notifications: `myWorkEmptyTitle`, `myWorkHideDone`,
   `itemWriteUpdateHint`, `itemUpdatesEmptyTitle`, `notificationsReplied`,
   `notificationsNewUpdate`, `searchHint`.
8. Time: `timeJustNow`, `timeMinutesAgo`, `timeYesterday`, `timeMinutesShort`
   (written out as ደቂቃ — wider than "5m"), `ecClockDay`, `ecClockNight`.

Also on the server: the `am` block in `apps/api/src/modules/forms/forms.html.ts`
and `describeAm` in `apps/api/src/modules/notifications/notification-copy.ts`.

### Flagged by the first pass

* No settled word for "feed" (used ፍሰት), "recipe" (ዝግጁ ደንብ / ዝግጁ አሰራሮች — two
  variants, pick one), burndown/burnup, lead time, "fix version", "grandfathered".
* "keyboard" (የቁልፍ ሰሌዳ) and "clipboard" (ቅንጥብ ሰሌዳ) contain ሰሌዳ, the default
  word for board; if the board term stays ሰሌዳ consider rewording those.
* "region" was rendered ክልል, which in Ethiopia also means a regional state.
* Label stubs that sit before a picker ("Where", "If", "Move to", "Sort by",
  "Lanes by", "Dates from") read awkwardly in Amharic word order — check them in
  the running app.
* Colour names without a common Amharic word (amber, teal, indigo) are
  descriptive.
* SSO/IdP field names (Entity ID, ACS URL, Client ID …) were left in English or
  given with the English in brackets, since admins match them against English
  consoles.

## Changing strings

Edit `app_en.arb` first, then the same key in `app_es.arb`, `app_zh.arb` and
`app_am.arb`, run `flutter gen-l10n`, and `flutter test test/l10n_test.dart`
(keys and placeholders must match) and `test/terminology_leak_test.dart` (no
core noun may be hard-coded in English).

### Added at merge (also a first pass — review these too)

Fourteen keys arrived from the background-duplication and Ethiopian-calendar
automation work after the main pass and were translated during the merge:
`boardDuplicateInBackground`, `boardDuplicateProgress`, `boardDuplicateFailed`,
`boardDuplicateKeepWorking`, `notificationsBoardCopied`,
`notificationsBoardCopyFailed`, `autoTrigEveryEcMonth`,
`autoTrigLastDayOfMonth`, `autoTrigLastDayOfEcMonth`, `autoTrigQuarterDay`,
`autoTrigQuarterLastDay`, `autoPeriodQuarter`, `autoPeriodEcQuarter`,
`autoPeriodEfyQuarter`. The quarter wording (ሩብ ዓመት / የበጀት ዓመት ሩብ) is the
one most worth checking.
