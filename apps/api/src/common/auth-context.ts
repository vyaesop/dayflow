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
}

export interface SignupTokenPayload {
  email: string;
  typ: 'signup';
}

export interface SelectTokenPayload {
  sub: string;
  typ: 'select';
}
