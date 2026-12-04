# Organisation settings API

Each organisation (account) configures branding, terminology, locale defaults
and feature flags without code changes. Everything is under `/v1`. Every
member can read the settings; only **admins** can change them. Every change
is written to the audit log as `account.settings_updated`, with the changed
`sections` and their `before`/`after` values.

Errors carry `{ statusCode, message, code?, path?, requestId }`.

## `GET /account/settings`

Returns the settings resolved for the caller: the organisation's values with
defaults filled in, plus the caller's own overrides. API tokens need
`account:read`.

```jsonc
{
  "account":  { "id": "…", "name": "Planning Commission", "slug": "planning-commission" },
  "branding": {
    "displayName": "Planning Commission",   // default: the account name
    "logoUrl": "/v1/files/<id>/content",    // default: accounts.logo_url; null = none
    "primaryColor": "#0A7C3E",              // null = Dayflow indigo
    "accentColor": null,
    "loginMessage": "Sign in with your ministry email"
  },
  "terminology": {                          // only the overrides; missing = l10n default
    "en": { "board": { "singular": "Project", "plural": "Projects" } },
    "am": { "item":  { "singular": "ተግባር" } }
  },
  "locale": {                               // organisation defaults
    "defaultLanguage": "en", "timezone": "Africa/Addis_Ababa", "calendar": "both",
    "weekStart": "sunday", "dateFormat": "dd/MM/yyyy", "numberFormat": "locale", "currency": "ETB"
  },
  "features": { "automations": true, "agile": true, "time_tracking": true, "formulas": true,
                "public_api": true, "webhooks": true, "import_export": true, "sso": true },
  "user":      { "language": "en", "timezone": null, "calendarDisplay": "gregorian" },
  "effective": { /* locale with the user's overrides applied */ "language": "en", "timezone": "Africa/Addis_Ababa", "calendar": "gregorian", … },
  "canEdit": false,
  "updatedAt": "2026-11-15T09:00:00.000Z"   // null until the first save
}
```

| Section | Field | Values | Default |
| --- | --- | --- | --- |
| branding | `displayName` | 1–80 chars | account name |
| | `logoUrl` | an uploaded `/v1/files/<id>/content` or an `https://` URL (prefer the logo endpoint) | none |
| | `primaryColor` | `#RRGGBB`; needs **4.5:1** contrast with white (buttons put white labels on it) | `#5B5BD6` |
| | `accentColor` | `#RRGGBB`; needs **3:1** against the light surface | none |
| | `loginMessage` | ≤ 500 chars | none |
| terminology | `<locale>.<noun>.singular / plural` | locales `en es zh am`; nouns `workspace board group item subitem update`; 1–40 chars, no `{ } < >` or control characters | the app's l10n strings (`termBoard`, `termBoards`, … in `app_<locale>.arb`; Amharic: የሥራ ቦታ, ሰሌዳ, ምድብ, ንጥል, ንዑስ ንጥል, ዝማኔ) |
| locale | `defaultLanguage` | `en es zh am` | `en` |
| | `timezone` | IANA name (`Africa/Addis_Ababa`) | `UTC` |
| | `calendar` | `gregorian ethiopian both` | `gregorian` |
| | `weekStart` | `monday sunday saturday` | `monday` |
| | `dateFormat` | `locale dd/MM/yyyy MM/dd/yyyy yyyy-MM-dd dd.MM.yyyy "d MMM yyyy"` | `locale` |
| | `numberFormat` | `locale "1,234.56" "1.234,56" "1 234,56" 1234.56` | `locale` |
| | `currency` | ISO 4217 (`ETB`) | `USD` |
| features | each flag | boolean | `true` |
| maps | `tileUrl` | `https://…` or `/path` template with `{z}` `{x}` `{y}` | OpenStreetMap standard tiles (evaluation only — self-host in production, see [maps.md](maps.md)) |
| | `tileAttribution` | 1–300 chars, no `< >` | `© OpenStreetMap contributors` |
| | `maxZoom` | 1–22 | `19` |
| | `wmsUrl` / `wmsLayers` | optional WMS overlay URL / comma-separated layers | none |

`calendar` drives Ethiopian-calendar display, pickers, date presets, report
roll-ups and the `ET*` formula functions; dates are always stored Gregorian.
See [ethiopian-calendar.md](ethiopian-calendar.md).

## `PATCH /account/settings` (admin)

The body is a partial document with any of `branding`, `terminology`, `locale`,
`features` and `maps`. Within each section:

* any key you send replaces the stored value, and `null` resets that key to
  its default;
* terminology merges by locale and then by noun. `{"en":{"board":null}}`
  removes one override and `{"en":null}` removes every override for that
  locale.

Unknown keys are rejected. The response is the resolved settings, the same
as `GET`.

| Status / `code` | When |
| --- | --- |
| 400 `invalid_settings` | Validation failed. `path` names the field, e.g. `locale.timezone`. |
| 400 `invalid_color` | The colour is not `#RRGGBB`. |
| 400 `insufficient_contrast` | The colour fails the contrast rule. The body includes `contrast: { color, onLight, onDark, ok, warnings }`. |
| 403 `admin_only` | The caller is not an admin. |

## Logo

* `POST /account/settings/logo` (admin): multipart `file`, PNG/JPEG/GIF/WebP,
  up to 15 MB. The file is stored through the files storage driver (local
  disk or S3). The call sets `branding.logoUrl` and `accounts.logo_url`, and
  returns the resolved settings.
* `DELETE /account/settings/logo` (admin): removes the logo.

## Login-screen branding: `GET /public/accounts/:slug/branding`

This endpoint needs no authentication and is throttled. It returns only
`{ displayName, logoUrl, primaryColor, accentColor, loginMessage }`, or 404
for an unknown slug. White-label builds pass the slug with
`--dart-define=ORG_SLUG=…`. Otherwise the app shows the branding it cached
from the last session.

## Per-user overrides: `PATCH /me`

`PATCH /me` accepts:

* `timezone`: an IANA name, or `null` to follow the organisation;
* `calendarDisplay`: `gregorian`, `ethiopian`, `both`, or `null`;
* `language` (existing).

`GET /me` returns `user.timezone` and `user.calendarDisplay`.
`effective` in the settings response applies these overrides.

## Feature flags

When a flag is off, the server refuses that module with
**403 `{ code: "feature_disabled", feature }`**. The client also hides it.

| Flag | Enforced on |
| --- | --- |
| `automations` | `/automations/**`, `/boards/:id/automations`, automation runs |
| `agile` | every agile endpoint: workflows, sprints, releases, reports |
| `time_tracking` | time entries and timer endpoints |
| `formulas` | `/formulas/functions` and `/boards/:id/formulas/validate` |
| `public_api` | `/api-tokens/**`. Every request made with an API token (`dfp_`/`dfa_`) is refused. |
| `webhooks` | `/webhooks/**` |
| `import_export` | `/imports/**`, board exports (`export.xlsx`, `/exports/**`) |
| `maps` | `/boards/:id/geojson`, creating `map` views ([maps.md](maps.md)) |
| `forms` | `/views/:id/form/**`, creating `form` views, public `/f/<token>` pages and submissions ([forms.md](forms.md)) |
| `sso` | `/admin/sso/**`. `POST /auth/sso/start` answers `{ sso:false }`, and SSO enforcement is lifted, so nobody is locked out. |

On the server, add `@RequiresFeature('<flag>')` from
`modules/settings/feature.guard` to a controller or handler. The guard
authenticates the request itself when it runs before `JwtAuthGuard`.

Existing data is kept when a flag is off. For example, automation rules stay
stored but do not fire (the engine skips them). Turning a flag
back on restores the module as it was.

## Server-side use

* **Automations:** a rule created without `timezone` uses the organisation's
  time zone.
* **Agile reports:** day buckets (cumulative flow, created vs resolved,
  cycle-time range) and the default "last 30 days" window use the
  organisation's time zone.
* **Date presets** (saved views, `POST /boards/:id/items/query`, exports):
  resolve in the requester's effective calendar (`ethiopian`/`both` → EC
  months, quarters and years), the organisation's `weekStart`, and the
  user's or organisation's time zone when one is set.
* **Notification emails:** the subject is prefixed `[<displayName>]` and the
  header shows the organisation's name, logo and primary colour.

Each API process caches the settings for 30 seconds and clears its own cache
when settings are saved. Other processes see a change within 30 seconds.
