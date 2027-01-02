import { Inject, Injectable, Logger, UnauthorizedException } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import type { Request } from 'express';
import { Database, DRIZZLE } from '../../db/db.module';
import type { AuthContext } from '../../common/auth-context';
import { rowsOf } from '../events/jobs.service';
import { ipAllowed, normalizeIp } from './cidr';
import { ipNotAllowed } from './security-policy.service';
import { SessionRegistry } from './session-registry.service';

/**
 * Per-request checks that a stateless JWT cannot carry, run by
 * `JwtAuthGuard` after the token verifies (one indexed query):
 *
 * - the login session (`sid`) is still active — revoking a session, "sign
 *   out everywhere", an admin revoke or a SCIM deactivation take effect on
 *   the very next request rather than when the access token expires;
 * - the membership still exists and is active (deactivated/removed → 401),
 *   and the request runs with the member's *current* role;
 * - the account's IP allowlist admits the caller (403 `ip_not_allowed`).
 *
 * API tokens (platform module) should call `check()` too, with
 * `auth.actorType = 'token'` and no `sessionId`: membership and allowlist
 * then apply to them in the same way.
 */
@Injectable()
export class SessionGate {
  private readonly logger = new Logger(SessionGate.name);

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly sessions: SessionRegistry,
  ) {}

  async check(request: Request & { auth: AuthContext }): Promise<void> {
    const auth = request.auth;
    const ip = normalizeIp(request.ip ?? request.socket?.remoteAddress);
    auth.ip = ip ?? undefined;
    const ua = request.headers['user-agent'];
    if (typeof ua === 'string') auth.userAgent = ua;

    const verdict = await this.evaluate(auth, ip);
    if (!verdict.ok) {
      if (verdict.code === 'ip_not_allowed') throw ipNotAllowed();
      throw new UnauthorizedException(
        verdict.code === 'session_revoked'
          ? { code: 'session_revoked', message: 'This session has been signed out.' }
          : { code: 'membership_inactive', message: 'You no longer have access to this account.' },
      );
    }
    auth.role = verdict.role ?? auth.role;

    if (auth.sessionId) {
      this.sessions.touchLazily(auth.sessionId, ip).catch((err: Error) => this.logger.warn(`Session touch failed: ${err.message}`));
    }
  }

  /**
   * The same checks without a request, for long-lived connections (realtime
   * WebSockets re-check on subscribe, periodically and on access-change
   * signals). Must run in the account's tenant scope.
   */
  async evaluate(auth: Pick<AuthContext, 'sessionId' | 'userId' | 'accountId'>, ip: string | null): Promise<GateVerdict> {
    const res = await this.db.execute(sql`
      select
        (select s.revoked_at is null from user_sessions s where s.id = ${auth.sessionId ?? null}::uuid) as session_ok,
        (select m.status from account_members m where m.user_id = ${auth.userId}::uuid and m.account_id = ${auth.accountId}::uuid) as status,
        (select m.role from account_members m where m.user_id = ${auth.userId}::uuid and m.account_id = ${auth.accountId}::uuid) as role,
        (select p.ip_allowlist from account_security_policies p where p.account_id = ${auth.accountId}::uuid) as allowlist`);
    const row = rowsOf(res)[0] ?? {};

    if (auth.sessionId && row.session_ok !== true) return { ok: false, code: 'session_revoked' };
    if (row.status !== 'active') return { ok: false, code: 'membership_inactive' };
    if (!ipAllowed(ip, parseTextArray(row.allowlist))) return { ok: false, code: 'ip_not_allowed' };
    return { ok: true, role: typeof row.role === 'string' ? (row.role as AuthContext['role']) : undefined };
  }
}

export type GateVerdict =
  | { ok: true; role?: AuthContext['role'] }
  | { ok: false; code: 'session_revoked' | 'membership_inactive' | 'ip_not_allowed' };

/** node-postgres returns text[] as an array; other drivers may hand back the `{a,b}` literal. */
function parseTextArray(value: unknown): string[] {
  if (Array.isArray(value)) return value.map(String);
  if (typeof value === 'string' && value.startsWith('{')) {
    const inner = value.slice(1, -1);
    return inner ? inner.split(',').map((v) => v.replace(/^"|"$/g, '')) : [];
  }
  return [];
}
