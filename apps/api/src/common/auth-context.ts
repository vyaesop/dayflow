export interface AuthContext {
  userId: string;
  accountId: string;
  role: 'admin' | 'member' | 'viewer' | 'guest';
  /**
   * The caller's `X-Client-Id` (one per running app instance / browser tab).
   * Stamped on the domain events a request produces so realtime fan-out can
   * skip exactly the connection that made the change — not every device of
   * the same user.
   */
  clientId?: string;
  /** Login session (`sid` claim, = refresh-token family) — absent for API tokens and pre-session tokens. */
  sessionId?: string;
  /** Who is acting, for the audit log (default `user`). */
  actorType?: 'user' | 'token' | 'scim' | 'system';
  /** Client address and user agent, stamped by the guard for audit entries. */
  ip?: string;
  userAgent?: string;
  /** Set when the request authenticated with an API token (dfp_/dfa_) instead of a session. */
  apiToken?: { id: string; kind: 'personal' | 'account'; scopes: string[] };
}

/** Client ids are opaque, short and printable; anything else is ignored. */
const CLIENT_ID = /^[A-Za-z0-9._:-]{1,100}$/;

export function parseClientId(raw: unknown): string | undefined {
  const value = Array.isArray(raw) ? raw[0] : raw;
  return typeof value === 'string' && CLIENT_ID.test(value) ? value : undefined;
}

export interface AccessTokenPayload {
  sub: string;
  acc: string;
  role: AuthContext['role'];
  typ: 'access';
  /** Session id (see AuthContext.sessionId). */
  sid?: string;
}

export interface SignupTokenPayload {
  email: string;
  typ: 'signup';
  /** Telegram identity to link to the new user. */
  tg?: string;
}

/** A verified Telegram identity that has no Dayflow user yet; `otp/verify` links it to the proven email. */
export interface TelegramLinkPayload {
  typ: 'telegram_link';
  tg: string;
}

export interface SelectTokenPayload {
  sub: string;
  typ: 'select';
  /** How the user authenticated (`password`, `otp`, `telegram`); sessions opened from this token record it. */
  amr?: string;
  /** Whether a second factor was verified. */
  mfa?: boolean;
}

/** Between a correct password and the second factor (or its first-time setup). */
export interface MfaChallengePayload {
  sub: string;
  typ: 'mfa';
  /** `verify` = enter a TOTP/recovery code; `setup` = the account requires 2FA and the user must enroll first. */
  purpose: 'verify' | 'setup';
  /** Account the login is for, when already known. */
  acc?: string;
}
