# Identity & security API

Everything here is under `/v1`. "Admin" means the caller's role in the
current account is `admin`. Errors carry `{ statusCode, message, code?, requestId }`;
the `code` values below are stable and meant for the client to branch on.

## Login flows (changes for the client)

### Password login — `POST /auth/login/password { email, password }`

Answers one of:

| `status` | Meaning | Next step |
| --- | --- | --- |
| `ok` | `{ session }` — logged in | — |
| `choose` | `{ selectToken, accounts }` | `POST /auth/login/select { selectToken, accountId }` |
| `2fa_required` | `{ challengeToken }` — the user has 2FA | `POST /auth/login/2fa { challengeToken, code }` |

`code` is a 6-digit TOTP code or a recovery code (`xxxxx-xxxxx`).
`/auth/login/2fa` answers the same `ok | choose` shapes.

Session creation (any login, account select or switch) can fail with **403**:

| `code` | Meaning / client action |
| --- | --- |
| `sso_required` | The account enforces SSO. Body has `accountId`. Send the user to the SSO flow. |
| `2fa_setup_required` | The account requires 2FA for password logins and the user has none. Body has `challengeToken`: call `POST /auth/login/2fa/setup { challengeToken }` → `{ secret, otpauthUri }` (show as QR), then `POST /auth/login/2fa { challengeToken, code }` → `{ status:'ok', session, recoveryCodes }` (show the codes once). |
| `2fa_required` | Same, user already enrolled: body has `challengeToken` for `/auth/login/2fa`. |
| `ip_not_allowed` | Outside the account's IP allowlist. |

Wrong codes: 400 `invalid_code`; after 5 wrong codes the second factor locks for
15 minutes: 429 `2fa_locked`. A code (time step) is accepted only once.

Every session payload now includes `sessionId`.

### SSO

1. `POST /auth/sso/start { email, returnTo?, clientChallenge? }`
   → `{ sso: false }` (use password/OTP) or
   `{ sso: true, protocol, accountId, accountName, enforced, redirectUrl }`.
   - `returnTo`: `dayflow://sso/callback` (default; the app registers this scheme) or a web URL
     allowed by the server's `SSO_RETURN_URLS` (the web app returns to `<origin>/#/sso/callback`,
     so list `<origin>/#/sso/`).
   - `clientChallenge` (recommended for the app): `base64url(SHA-256(codeVerifier))`, with a
     random `codeVerifier` the app keeps. Protects the hand-off against another app that
     registered the same URL scheme.
2. Open `redirectUrl` in the system browser / ASWebAuthenticationSession / Custom Tab.
3. The browser comes back to `returnTo?code=<one-time code>` — or `returnTo?error=<code>&error_description=…`.
   Error codes: `wrong_audience`, `bad_signature`, `expired`, `email_domain_not_allowed`,
   `not_provisioned`, `membership_inactive`, `sso_disabled`, `idp_error`, `invalid_state`, …
   (when the state itself is unknown/used, the API shows a plain error page instead).
4. `POST /auth/sso/exchange { code, codeVerifier? }` → the normal session payload
   (`401 invalid_code` / `invalid_code_verifier`). Codes live 2 minutes and work once.
   Tokens never appear in a URL.

### Sign-out and sessions

- `POST /auth/logout { refreshToken }` now revokes the whole session.
- `POST /auth/password/change` keeps the current session and signs out all others. New
  password errors (400): `password_too_short`, `password_reused`, `password_breached`.
- A revoked session's access token gets **401 `session_revoked`** on its next request; a
  deactivated/removed member gets **401 `membership_inactive`**. Treat both like a failed
  refresh (back to login).
- Realtime (`/v1/realtime`) applies the same checks: when the socket authenticates, on every
  `subscribe`, every `REALTIME_RECHECK_MS` (60 s) and immediately when a session is revoked, a
  member deactivated/removed or the IP allowlist changed (signalled across instances on the
  `dayflow_access` LISTEN/NOTIFY channel). The client then receives `{type:'error', code}`
  (`session_revoked` | `membership_inactive` | `ip_not_allowed`) and the socket closes with
  **4401** (4403 for `ip_not_allowed`). Treat 4401 like a failed refresh; do not reconnect in a loop.

## Me

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/me/sessions` | `[{ id, current, accountId, authMethod, mfa, userAgent, ip, createdAt, lastUsedAt }]` (`authMethod`: password, otp, telegram, google (legacy), sso_oidc, sso_saml, signup, legacy) |
| DELETE | `/me/sessions/:id` | 204 |
| POST | `/me/sessions/revoke-others` | `{ revoked }` |
| GET | `/me/2fa` | `{ enabled, enabledAt, recoveryCodesRemaining, pendingEnrollment }` |
| POST | `/me/2fa/enroll` | `{ secret, otpauthUri }` |
| POST | `/me/2fa/enable { code }` | `{ recoveryCodes }` (10, shown once) |
| POST | `/me/2fa/disable { password } \| { code }` | 204 |
| POST | `/me/2fa/recovery-codes { code }` | `{ recoveryCodes }` — replaces the old set |

## Admin

### Security policy
- `GET /admin/security/policy` → `{ require2fa, ipAllowlist, yourIp, updatedAt }`
- `PUT /admin/security/policy { require2fa?, ipAllowlist? }` — CIDR blocks or addresses, IPv4/IPv6;
  `[]` removes the restriction. 400 `invalid_cidr` (`invalid: [...]`), 400
  `ip_allowlist_excludes_you` (`yourIp`) — a list must contain the saving admin's address.
  The allowlist applies to every request of the account's sessions, to new logins and
  refreshes, to SCIM, and (via `SessionGate`) to API tokens.
- `POST /admin/members/:userId/sessions/revoke` → `{ revoked }` (this account only).
- `GET /admin/sessions` → active sessions of the account's members, newest activity first:
  the `/me/sessions` shape plus `userId`, `email`, `fullName` (max 500).
- `DELETE /admin/sessions/:id` → 204; signs out one session of this account (404 for another
  account's), audited as `session.revoked_by_admin`.
- The policy payload also carries `passwordPolicy: { minLength, historyCount, breachCheck }` —
  server configuration (`PASSWORD_*`), read-only.
- `GET /members` adds, for admins, `lastActiveAt` (latest session activity in this account, or
  null) and `twoFactor` per member.

### Audit log
- `GET /admin/audit-log?actorUserId&action&from&to&cursor&limit` → `{ entries, nextCursor }`.
  `action` is a comma list; `auth.*` matches a prefix. Newest first; pass `nextCursor` back as
  `cursor`. Entry: `{ id, accountId, actorUserId, actorType (user|token|scim|system), action,
  targetType, targetId, ip, userAgent, requestId, metadata, createdAt }`.
- `GET /admin/audit-log/export.csv` — same filters, up to 100k rows (itself audited).

Actions: `auth.login.succeeded|failed|break_glass` (metadata `method`, `reason`),
`auth.logout`, `auth.refresh_reuse_detected`, `auth.password.changed`,
`auth.2fa.enabled|disabled|failed|recovery_code_used|recovery_codes_regenerated`,
`session.revoked|revoked_others|revoked_by_admin`,
`member.invited|role_changed|deactivated|reactivated|removed|provisioned_jit`,
`account.deletion_scheduled|deletion_cancelled`, `security.policy_updated`,
`sso.config_updated|config_deleted|domain_added|domain_verified|domain_removed`,
`scim.token_rotated|token_revoked|user_created|user_updated|user_deactivated|user_reactivated|user_deleted|group_created|group_updated|group_deleted`,
`export.board_csv`, `export.audit_log_csv`, `api_token.created`, `api_token.revoked`.

The log is append-only (a DB trigger rejects UPDATE); a daily job deletes entries older than
`AUDIT_RETENTION_DAYS` (default 365).

**For the API-token module:** record token events with
`AuditService.record({ ...auth }, { action: 'api_token.created' | 'api_token.revoked', targetType: 'api_token', targetId, metadata: { name, scopes } })`.
In the guard, after resolving a `dfp_` token set `request.auth = { …, actorType: 'token' }`
(no `sessionId`) and call `SessionGate.check(request)` — that enforces membership status
(deactivated members' tokens stop working), the current role and the IP allowlist.

### SSO configuration
- `GET /admin/sso` → `{ configured, protocol, enabled, enforce, jitProvisioning, defaultRole,
  oidc: { issuer, clientId, hasClientSecret, scopes, redirectUri },
  saml: { metadataUrl, idpEntityId, ssoUrl, certificates[{subject, notAfter, fingerprint256}], spEntityId, acsUrl, spMetadataUrl },
  domains: [...] }` — show `redirectUri` / `spEntityId` + `acsUrl` + `spMetadataUrl` to the admin
  for the IdP setup.
- `PUT /admin/sso` — `{ protocol: 'oidc'|'saml', enabled?, enforce?, jitProvisioning?,
  defaultRole?: member|viewer|guest, oidcIssuer?, oidcClientId?, oidcClientSecret? (write-only),
  oidcScopes?, samlMetadataUrl? | samlMetadataXml? | (samlIdpEntityId, samlSsoUrl, samlCertificates[]) }`.
  The OIDC issuer is discovered on save (400 `oidc_discovery_failed`); SAML metadata is parsed
  (400 `metadata_invalid`, …). `enforce` needs `enabled` and a verified domain (400
  `no_verified_domain`). Client id/secret are encrypted at rest.
- `DELETE /admin/sso`
- `POST /admin/sso/domains { domain }` → `{ id, domain, verified, txtRecordName, txtRecordValue, … }`;
  tell the admin to publish `TXT <txtRecordName> "<txtRecordValue>"`.
- `POST /admin/sso/domains/:id/verify` — 400 `txt_record_not_found`, 409 `domain_claimed`.
- `DELETE /admin/sso/domains/:id` — 400 `last_verified_domain` while SSO is enforced.

Only emails on verified domains can sign in through the account's IdP. With enforcement on,
password, OTP and Telegram logins into the account are refused (`sso_required`) except an OTP
login by an admin (break-glass, audited as `auth.login.break_glass`). Switching accounts inherits
the original login method, so it cannot bypass enforcement or 2FA.

SAML specifics: SP-initiated only (HTTP-Redirect AuthnRequest, HTTP-POST response to
`acsUrl`); assertions must be signed by an IdP certificate; Audience = `spEntityId`,
Recipient = `acsUrl`, NotBefore/NotOnOrAfter with `SSO_CLOCK_SKEW_SEC`; each request id and
assertion id is accepted once. Email comes from `email`/`mail`/the emailaddress claim or an
email-shaped NameID.

### SCIM provisioning
- `GET /admin/scim/token` → `{ baseUrl, active, hint, createdAt, lastUsedAt }`
- `POST /admin/scim/token` → `{ token, baseUrl, hint }` — the token (`dfs_…`) is shown once;
  issuing a new one revokes the previous.
- `DELETE /admin/scim/token`

The IdP is configured with base URL `<PUBLIC_BASE_URL>/v1/scim/v2` and the token as bearer.
Supported: `/Users` and `/Groups` (= teams) with GET (filter `userName|externalId|id|emails.value eq "…"`,
`displayName eq` for groups, `startIndex`/`count`, `excludedAttributes=members`), POST, PUT, PATCH
(`add|replace|remove`, path-less object values, Entra's string booleans, `members[value eq "…"]`),
DELETE; `/ServiceProviderConfig`, `/ResourceTypes`, `/Schemas`. No bulk, sort or etags.
`active:false` deactivates the membership and revokes its sessions; DELETE removes the
membership. New users get `defaultRole` from the SSO config (default `member`). userName/email
changes are accepted but ignored (the email is the user's login across accounts).

## Server configuration

See `apps/api/.env.example`: `APP_ENCRYPTION_KEY`, `APP_ENCRYPTION_KEY_PREVIOUS`,
`AUDIT_RETENTION_DAYS`, `PASSWORD_MIN_LENGTH`, `PASSWORD_HISTORY_COUNT`,
`PASSWORD_BREACH_CHECK`, `HIBP_API_URL`, `TRUST_PROXY`, `SSO_RETURN_URLS`,
`SSO_CLOCK_SKEW_SEC`, `SSO_DNS_SERVERS`, `MFA_ISSUER`. SSO requires `PUBLIC_BASE_URL` in production.
In production, IdP URLs must be https and must not resolve to internal addresses.
