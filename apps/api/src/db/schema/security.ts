import { sql } from 'drizzle-orm';
import {
  bigserial,
  boolean,
  index,
  integer,
  jsonb,
  pgTable,
  primaryKey,
  text,
  timestamp,
  uniqueIndex,
  uuid,
} from 'drizzle-orm/pg-core';
import { accountRole } from './enums';
import { accounts } from './accounts';
import { users } from './auth';

/**
 * Security audit log. Append-only: the service has no update path and a
 * trigger (see the migration's custom SQL) rejects UPDATE outright. Rows are
 * removed only by the `security.audit_retention` job (AUDIT_RETENTION_DAYS)
 * or with their account.
 *
 * `actor_user_id` and `target_id` carry no foreign keys — the log must
 * outlive the users and objects it describes. `account_id` is null for
 * events that cannot be attributed to an account (a failed login for an
 * unknown email).
 */
export const auditLog = pgTable(
  'audit_log',
  {
    id: bigserial('id', { mode: 'number' }).primaryKey(),
    accountId: uuid('account_id').references(() => accounts.id, { onDelete: 'cascade' }),
    actorUserId: uuid('actor_user_id'),
    /** user | token | scim | system */
    actorType: text('actor_type').notNull().default('user'),
    action: text('action').notNull(),
    targetType: text('target_type'),
    targetId: text('target_id'),
    ip: text('ip'),
    userAgent: text('user_agent'),
    requestId: text('request_id'),
    metadata: jsonb('metadata').notNull().default({}),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    index('audit_log_account_idx').on(t.accountId, t.id),
    index('audit_log_account_action_idx').on(t.accountId, t.action, t.id),
    index('audit_log_actor_idx').on(t.accountId, t.actorUserId, t.id),
    index('audit_log_created_idx').on(t.createdAt),
  ],
);

/**
 * One row per login session — the unit the user sees under "Active sessions"
 * and can revoke. `id` is the refresh-token family id, so every rotated
 * refresh token of a login points back here, and access tokens carry it as
 * `sid`. Revoking a session revokes its refresh tokens and makes the access
 * tokens minted for it fail at the guard immediately.
 */
export const userSessions = pgTable(
  'user_sessions',
  {
    id: uuid('id').primaryKey(),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    accountId: uuid('account_id'),
    /** password | otp | telegram | google (legacy) | sso_oidc | sso_saml | signup | switch | legacy */
    authMethod: text('auth_method').notNull().default('legacy'),
    mfa: boolean('mfa').notNull().default(false),
    userAgent: text('user_agent'),
    ip: text('ip'),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    lastUsedAt: timestamp('last_used_at', { withTimezone: true }).notNull().defaultNow(),
    expiresAt: timestamp('expires_at', { withTimezone: true }),
    revokedAt: timestamp('revoked_at', { withTimezone: true }),
    revokedReason: text('revoked_reason'),
  },
  (t) => [index('user_sessions_user_idx').on(t.userId, t.revokedAt), index('user_sessions_account_idx').on(t.accountId, t.userId)],
);

/** TOTP second factor. Secrets are encrypted at rest (CryptoBox, APP_ENCRYPTION_KEY). */
export const userMfa = pgTable('user_mfa', {
  userId: uuid('user_id')
    .primaryKey()
    .references(() => users.id, { onDelete: 'cascade' }),
  secretEnc: text('secret_enc'),
  /** Secret handed out by enroll but not yet confirmed with a code. */
  pendingSecretEnc: text('pending_secret_enc'),
  enabledAt: timestamp('enabled_at', { withTimezone: true }),
  /** Highest TOTP time step accepted so far — a code is never accepted twice. */
  lastUsedStep: integer('last_used_step').notNull().default(0),
  failedAttempts: integer('failed_attempts').notNull().default(0),
  lockedUntil: timestamp('locked_until', { withTimezone: true }),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

export const mfaRecoveryCodes = pgTable(
  'mfa_recovery_codes',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    /** SHA-256 of the normalized code (codes are 50+ bits of randomness, so a fast hash is fine). */
    codeHash: text('code_hash').notNull(),
    usedAt: timestamp('used_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('mfa_recovery_codes_user_idx').on(t.userId), uniqueIndex('mfa_recovery_codes_hash_uq').on(t.userId, t.codeHash)],
);

/** Previous password hashes, for reuse prevention (PASSWORD_HISTORY_COUNT). */
export const passwordHistory = pgTable(
  'password_history',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    passwordHash: text('password_hash').notNull(),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('password_history_user_idx').on(t.userId, t.createdAt)],
);

/** Account-level security settings managed by account admins. */
export const accountSecurityPolicies = pgTable('account_security_policies', {
  accountId: uuid('account_id')
    .primaryKey()
    .references(() => accounts.id, { onDelete: 'cascade' }),
  /** Password logins into this account need a TOTP second factor. */
  require2fa: boolean('require_2fa').notNull().default(false),
  /** CIDR blocks (IPv4/IPv6). Empty = no restriction. */
  ipAllowlist: text('ip_allowlist').array().notNull().default(sql`'{}'::text[]`),
  updatedByUserId: uuid('updated_by_user_id'),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

/** Per-account SSO connection (one per account; OIDC or SAML 2.0). */
export const ssoConnections = pgTable('sso_connections', {
  accountId: uuid('account_id')
    .primaryKey()
    .references(() => accounts.id, { onDelete: 'cascade' }),
  /** oidc | saml */
  protocol: text('protocol').notNull(),
  enabled: boolean('enabled').notNull().default(false),
  /** Members must sign in through SSO; password and OTP logins are refused (admins keep OTP break-glass). */
  enforce: boolean('enforce').notNull().default(false),
  jitProvisioning: boolean('jit_provisioning').notNull().default(false),
  defaultRole: accountRole('default_role').notNull().default('member'),
  oidcIssuer: text('oidc_issuer'),
  /** Encrypted at rest (CryptoBox). */
  oidcClientIdEnc: text('oidc_client_id_enc'),
  oidcClientSecretEnc: text('oidc_client_secret_enc'),
  oidcScopes: text('oidc_scopes'),
  samlMetadataUrl: text('saml_metadata_url'),
  samlIdpEntityId: text('saml_idp_entity_id'),
  samlSsoUrl: text('saml_sso_url'),
  /** PEM (or bare base64) signing certificates of the IdP. */
  samlCertificates: text('saml_certificates').array().notNull().default(sql`'{}'::text[]`),
  updatedByUserId: uuid('updated_by_user_id'),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

/**
 * Email domains an account claims for SSO routing. A domain routes logins
 * only once verified via a DNS TXT record, and only one account can hold a
 * verified claim on a domain.
 */
export const ssoDomains = pgTable(
  'sso_domains',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    domain: text('domain').notNull(),
    verificationToken: text('verification_token').notNull(),
    verifiedAt: timestamp('verified_at', { withTimezone: true }),
    lastCheckedAt: timestamp('last_checked_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    uniqueIndex('sso_domains_account_domain_uq').on(t.accountId, t.domain),
    uniqueIndex('sso_domains_verified_uq').on(t.domain).where(sql`${t.verifiedAt} is not null`),
  ],
);

/**
 * In-flight SSO logins (state → nonce, PKCE verifier, SAML request id,
 * client return URL). Single use: the callback consumes the row atomically,
 * so a replayed callback (same state / InResponseTo) is refused.
 */
export const ssoLoginStates = pgTable(
  'sso_login_states',
  {
    /** SHA-256 of the `state` (OIDC) / `RelayState` (SAML) value. */
    id: text('id').primaryKey(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    protocol: text('protocol').notNull(),
    nonce: text('nonce'),
    codeVerifier: text('code_verifier'),
    samlRequestId: text('saml_request_id'),
    returnTo: text('return_to').notNull(),
    /** Optional S256 challenge from the app; the hand-off exchange must present its verifier. */
    clientChallenge: text('client_challenge'),
    loginHint: text('login_hint'),
    expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
    consumedAt: timestamp('consumed_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('sso_login_states_expires_idx').on(t.expiresAt), index('sso_login_states_saml_req_idx').on(t.samlRequestId)],
);

/**
 * One-time codes that hand a completed SSO login from the browser to the
 * app. The callback redirects to `dayflow://sso/callback?code=…` (or an
 * allowed web URL); the app POSTs the code to `/auth/sso/exchange` to get
 * tokens. Tokens never appear in a URL.
 */
export const ssoHandoffCodes = pgTable('sso_handoff_codes', {
  codeHash: text('code_hash').primaryKey(),
  userId: uuid('user_id')
    .notNull()
    .references(() => users.id, { onDelete: 'cascade' }),
  accountId: uuid('account_id')
    .notNull()
    .references(() => accounts.id, { onDelete: 'cascade' }),
  method: text('method').notNull(),
  clientChallenge: text('client_challenge'),
  expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
  consumedAt: timestamp('consumed_at', { withTimezone: true }),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
});

/** Per-account SCIM bearer tokens (hashed). Rotating issues a new one and revokes the old. */
export const scimTokens = pgTable(
  'scim_tokens',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    tokenHash: text('token_hash').notNull(),
    /** Last 4 characters, to tell tokens apart in the admin UI. */
    hint: text('hint').notNull(),
    createdByUserId: uuid('created_by_user_id'),
    lastUsedAt: timestamp('last_used_at', { withTimezone: true }),
    revokedAt: timestamp('revoked_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('scim_tokens_hash_uq').on(t.tokenHash), index('scim_tokens_account_idx').on(t.accountId)],
);

/** SCIM `externalId`s assigned by the IdP, per account and resource (users and groups/teams). */
export const scimExternalIds = pgTable(
  'scim_external_ids',
  {
    accountId: uuid('account_id')
      .notNull()
      .references(() => accounts.id, { onDelete: 'cascade' }),
    /** User | Group */
    resourceType: text('resource_type').notNull(),
    resourceId: uuid('resource_id').notNull(),
    externalId: text('external_id').notNull(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    primaryKey({ columns: [t.accountId, t.resourceType, t.resourceId] }),
    index('scim_external_ids_ext_idx').on(t.accountId, t.resourceType, t.externalId),
  ],
);
