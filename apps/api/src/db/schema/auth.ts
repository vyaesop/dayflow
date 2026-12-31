import { index, integer, pgTable, text, timestamp, uniqueIndex, uuid } from 'drizzle-orm/pg-core';
import { otpPurpose, useFor } from './enums';

export const users = pgTable(
  'users',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    email: text('email').notNull(),
    passwordHash: text('password_hash'),
    /** Legacy: Google/Apple sign-in was removed; kept so no data is dropped. */
    googleSub: text('google_sub'),
    appleSub: text('apple_sub'),
    /** Telegram's OIDC `sub`, linked once the user has proved their email address. */
    telegramSub: text('telegram_sub'),
    emailVerifiedAt: timestamp('email_verified_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('users_email_uq').on(t.email), index('users_google_sub_idx').on(t.googleSub), uniqueIndex('users_telegram_sub_uq').on(t.telegramSub)],
);

/**
 * One row per "Continue with Telegram" attempt: first the browser leg (state,
 * nonce, PKCE verifier), then the one-time code that hands the verified
 * Telegram identity to the app. Both halves are single use and short-lived;
 * `id` and `handoffHash` are SHA-256 hashes.
 */
export const telegramLogins = pgTable(
  'telegram_logins',
  {
    id: text('id').primaryKey(),
    nonce: text('nonce').notNull(),
    codeVerifier: text('code_verifier').notNull(),
    returnTo: text('return_to').notNull(),
    /** S256 challenge from the app; the exchange must present its verifier. */
    clientChallenge: text('client_challenge').notNull(),
    telegramSub: text('telegram_sub'),
    fullName: text('full_name'),
    handoffHash: text('handoff_hash'),
    /** End of the current half's lifetime. */
    expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
    consumedAt: timestamp('consumed_at', { withTimezone: true }),
    exchangedAt: timestamp('exchanged_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [uniqueIndex('telegram_logins_handoff_uq').on(t.handoffHash), index('telegram_logins_expires_idx').on(t.expiresAt)],
);

export const userProfiles = pgTable(
  'user_profiles',
  {
    userId: uuid('user_id')
      .primaryKey()
      .references(() => users.id, { onDelete: 'cascade' }),
    fullName: text('full_name').notNull(),
    avatarUrl: text('avatar_url'),
    /** Preset personal status, e.g. working_from_home | out_sick | on_break | out_of_office | working_outside | family_time | do_not_disturb */
    personalStatus: text('personal_status'),
    language: text('language').notNull().default('en'),
    /** Per-user override of the organisation's time zone (IANA); null = follow the organisation. */
    timezone: text('timezone'),
    /** Per-user calendar display (gregorian | ethiopian | both); null = follow the organisation. */
    calendarDisplay: text('calendar_display'),
    useFor: useFor('use_for'),
    manageCategory: text('manage_category'),
    workCategory: text('work_category'),
    onboardingCompletedAt: timestamp('onboarding_completed_at', { withTimezone: true }),
    setupChecklist: text('setup_checklist').array().notNull().default([]),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  // People search matches names by trigram, so partial and misspelt names hit.
  (t) => [index('user_profiles_full_name_trgm_idx').using('gin', t.fullName.op('gin_trgm_ops'))],
);

export const otpCodes = pgTable(
  'otp_codes',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    email: text('email').notNull(),
    codeHash: text('code_hash').notNull(),
    purpose: otpPurpose('purpose').notNull(),
    attempts: integer('attempts').notNull().default(0),
    consumedAt: timestamp('consumed_at', { withTimezone: true }),
    expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('otp_codes_email_idx').on(t.email)],
);

/**
 * Per-email OTP failure ledger. Lives outside `otp_codes` so requesting a new
 * code cannot reset the attempt budget; too many wrong codes lock the email
 * for a cool-down window regardless of how many codes were issued.
 */
export const otpThrottle = pgTable('otp_throttle', {
  email: text('email').primaryKey(),
  failedAttempts: integer('failed_attempts').notNull().default(0),
  lockedUntil: timestamp('locked_until', { withTimezone: true }),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
});

export const refreshTokens = pgTable(
  'refresh_tokens',
  {
    id: uuid('id').primaryKey().defaultRandom(),
    userId: uuid('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    accountId: uuid('account_id'),
    tokenHash: text('token_hash').notNull(),
    /** Rotation chain id — all tokens descended from one login share a family; reuse detection revokes the family. */
    familyId: uuid('family_id').notNull(),
    revokedAt: timestamp('revoked_at', { withTimezone: true }),
    replacedById: uuid('replaced_by_id'),
    userAgent: text('user_agent'),
    expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [index('refresh_tokens_user_idx').on(t.userId), uniqueIndex('refresh_tokens_hash_uq').on(t.tokenHash)],
);
