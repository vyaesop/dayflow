# Public forms

Collect input from people without a Dayflow account (public consultations,
service requests, registrations): a **form view** on a board turns answers
into items. Behind the **`forms`** feature flag; when it is off the builder
endpoints answer `403 feature_disabled` and every public link answers 404.

## Building a form

Create a view with `type: "form"` (`POST /v1/boards/:id/views`). Its form is
created on first read.

| Method | Path | Who | |
| --- | --- | --- | --- |
| GET | `/v1/views/:viewId/form` | board viewers | the form (below) |
| PATCH | `/v1/views/:viewId/form` | board editors | any of the keys below; audit `form.updated` |
| POST | `/v1/views/:viewId/form/rotate-token` | board editors | new share token; the old link stops working; audit `form.token_rotated` |

API tokens need `boards:read` / `boards:write`.

```jsonc
{
  "id": "…", "viewId": "…", "boardId": "…",
  "token": "x3Q…(43 chars)", "url": "https://dayflow.example.gov.et/f/x3Q…",
  "title": "Master plan consultation",          // null → the view name
  "description": "Tell us what you think.",
  "questions": [                                 // order = display order
    { "field": "name", "label": "Your name", "help": null, "required": true },   // "name" = the item name
    { "field": "<columnId>", "label": "Location", "help": "Where is it?", "required": false }
  ],
  "groupId": null,                               // target group; null → the board's first group
  "thankYouMessage": null,
  "showLogo": true,                              // organisation logo (Settings → Branding), same-origin uploads only
  "isOpen": true, "closesAt": null,              // closed when isOpen=false or closesAt is past
  "requireSignIn": false,                        // internal forms, see below
  "allowFiles": false, "maxUploadMb": 5,         // file questions are off by default; 1–15 MB
  "submissionCount": 12, "lastSubmittedAt": "…",
  "acceptingSubmissions": true,
  "questionableColumnIds": ["…"],                // item columns that can be questions
  "createdAt": "…", "updatedAt": "…"
}
```

Question columns: text, long text, email, phone, link, number, rating, date,
status, dropdown, tags, checkbox, location, geography (latitude/longitude
inputs) and — only with `allowFiles` — files. A deleted column's question
disappears. Errors: `400 {code:"invalid_form", path}`.

The share token is 32 random bytes (base64url, 256 bits) and is the only
capability; rotate it if a link leaks. `url` uses `PUBLIC_BASE_URL` when set.

## The public page: `/f/<token>`

Served by the API itself (no app, no JavaScript, no third-party fonts,
scripts, CAPTCHAs or analytics), mobile-friendly, in English, Spanish,
Chinese or Amharic (`am`): `?lang=`, else the browser's `Accept-Language`, else the
organisation's default language, else English. Question texts are the
organisation's own. Branding: display name, logo (only an uploaded
`/v1/files/…` logo, never an external URL), primary colour.

`POST /f/<token>` (urlencoded, or multipart when there are file questions)
re-renders the form with per-question errors (400), or shows the thank-you
page (201), "closed" (403), "sign-in required" (403) or "too many responses"
(429 + `Retry-After`).

JSON twin for custom front ends:

- `GET /v1/public/forms/:token` → `{title, description, organisation, questions: [{field, type, label, help, required, options?, max?}], timingToken, acceptingSubmissions, requireSignIn, …}`
- `POST /v1/public/forms/:token/submissions` `{answers: {<field>: value}, _t: <timingToken>, website: ""}` →
  `201 {ok}`, `400 invalid_answers {errors: {<field>: message}}`, `400 form_too_fast|form_expired|form_invalid`,
  `403 form_closed|sign_in_required`, `404 form_not_found`, `429 rate_limited`.
  Answers are strings (as an HTML form posts them; selects post label/option
  ids) or structured cell values; a geography answer may be `{lat, lng}`.

## What a submission does

1. **Open?** `isOpen` and `closesAt`.
2. **Honeypot.** A visually hidden `website` input; if it is filled the
   response looks successful but nothing is stored.
3. **Time to submit.** The page embeds `_t = <issuedAt>.<HMAC>` (keyed by the
   server secret). Faster than **3 s** or older than **24 h**, or a forged
   value, is refused and the form is shown again.
4. **Rate limits** (Postgres token buckets, like API tokens; no Redis):
   per IP and form **10 burst, 30/hour** (table `rate_limit_buckets`, the key
   holds a SHA-256 of the IP, never the IP itself; idle rows are purged);
   per form **60 burst, 600/hour** (on the `board_forms` row). Invalid
   submissions are charged too.
5. **Answers** are validated by each column type (the same code as cell
   writes); errors are shown per question.
6. **The item** is created through the normal write path as a **system
   actor** (no user): activity rows and events carry `via: {formId}`, so
   realtime, **automations** (e.g. "when an item is created…") and
   **webhooks** (`item.created`, `cell.changed`) fire as for any item.
   Workflow conditions on people are skipped (automation mode).
7. Uploaded files (if allowed) are attached to the item's files column,
   recorded as uploaded by the form's creator; each file ≤ `maxUploadMb`.
8. `submissionCount` is incremented and an audit entry `form.submitted`
   (actor type `system`, target = the item, metadata `{formId, viewId, boardId}`,
   IP and user agent) is written.

## Internal forms (`requireSignIn: true`)

The public page then only says "sign in required" and anonymous submissions
are refused. Members of the organisation submit from the app (or any client
with their session) via `POST /v1/forms/:token/submissions` (same body as the
JSON endpoint); the item is created by that member, still with
`via: {formId}`. Other accounts get 404.

## Security notes

- Only the token lookup crosses tenants: `withRlsBypass('forms.public-token')`
  in `FormsService.loadPublic`; everything after it runs as the form's
  account (`runAsAccount`). `board_forms` has `account_id` + RLS
  (`tenant_isolation`, `owner_maintenance`).
- The page sends `Cache-Control: no-store`, `noindex`, `no-referrer`; the
  global Helmet CSP applies (`form-action 'self'`, no scripts).
