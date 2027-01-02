# Public API versioning and deprecation policy

The public API is everything published in `GET /v1/openapi.json` — the
endpoints open to API tokens (`dfp_…`, `dfa_…`). Session-only endpoints used by
the Dayflow apps (auth, sessions, token management, notifications, …) are not
covered and may change with app releases.

## Versions

- The major version is in the URL: `/v1/…`. It changes only for breaking
  changes, and a new major version runs side by side with the old one for at
  least **12 months**.
- The document's `info.version` (and the `X-Dayflow-Api-Version` header on
  `/v1/openapi.json`) is a date, bumped whenever the published surface changes.

**Non-breaking (shipped any time, no notice):** new endpoints, new optional
request fields, new response fields, new enum values in responses, new webhook
event types and new fields in webhook payloads, new scopes, new
`RateLimit-*`-style headers. Clients must ignore unknown fields and event types.

**Breaking (needs a deprecation cycle or a new major version):** removing or
renaming an endpoint, field or event type; changing a field's type or meaning;
making an optional request field required; tightening validation of existing
input; changing what a scope grants.

## Deprecation

1. The endpoint is marked deprecated in the OpenAPI document (`deprecated:
   true`, plus `x-sunset`) and in the changelog.
2. Every response from it carries
   - `Deprecation: @<unix seconds>` (RFC 9745) — when it was deprecated,
   - `Sunset: <HTTP date>` (RFC 8594) — earliest removal date,
   - `Link: <https://docs.dayflow.app/api/versioning>; rel="deprecation"`.
3. The sunset date is at least **6 months** after the deprecation date.
   Account admins whose tokens still call the endpoint in the last 30 days
   before sunset are contacted.
4. After the sunset date the endpoint may answer `410 Gone`.

In code: `@Deprecated({ since, sunset, replacement })` from
`apps/api/src/common/deprecation.ts` on the handler; `DeprecationInterceptor`
adds the headers.

Currently deprecated:

| Endpoint | Since | Sunset | Use instead |
| --- | --- | --- | --- |
| `POST /v1/updates/:id/like` | 2026-11-01 | 2027-05-01 | `POST /v1/updates/:id/reactions` with `{"emoji":"👍"}` |

## Webhooks

Webhook payloads follow the same rules: fields and event types are only
added. A breaking payload change ships as a new event type name.
