import { BadRequestException, Inject, Injectable, Logger, Optional, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, eq, gt, isNull, lt, or, sql } from 'drizzle-orm';
import { createHash } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import { accounts, ssoHandoffCodes, ssoLoginStates } from '../../db/schema';
import type { Env } from '../../config/env';
import { EventsService } from '../events/events.service';
import { AuditService } from '../security/audit.service';
import { MemberProvisioningService } from '../security/member-provisioning.service';
import { SessionService, type AuthSession } from '../auth/session.service';
import { SettingsService } from '../settings/settings.service';
import { emailDomain } from './domain-verification';
import { OidcError, pkceChallenge, randomToken } from './oidc';
import { OidcService } from './oidc.service';
import { buildSaml, samlIdentity, SamlValidationError, validateSamlResponse, type SamlReplayStore } from './saml';
import { SsoConfigService, type SsoConnection } from './sso-config.service';

export const DEFAULT_RETURN_URL = 'dayflow://sso/callback';
const STATE_TTL_MS = 10 * 60 * 1000;
const HANDOFF_TTL_MS = 2 * 60 * 1000;

function sha256(value: string): string {
  return createHash('sha256').update(value).digest('hex');
}

/** A login failure that should be reported back to the app on its return URL. */
export class SsoLoginError extends Error {
  constructor(
    readonly code: string,
    message: string,
    readonly returnTo: string | null,
  ) {
    super(message);
  }
}

export type SsoStartResult =
  | { sso: false }
  | { sso: true; protocol: string; accountId: string; accountName: string; enforced: boolean; redirectUrl: string };

/**
 * The SSO login flow:
 *
 * 1. `start(email)` — the email's domain is a verified domain of an
 *    SSO-enabled account → a login state (state/nonce/PKCE verifier or SAML
 *    request id) is stored and the IdP URL returned for the app to open.
 * 2. The IdP sends the browser back to `/auth/sso/oidc/callback` or the
 *    account's SAML ACS. The state is consumed (single use), the identity
 *    validated and the user resolved (or JIT-provisioned).
 * 3. The browser is redirected to the app's return URL with a one-time
 *    `code` (2 minutes, hashed at rest) — never with tokens.
 * 4. The app POSTs the code (plus its PKCE verifier when it sent a
 *    `clientChallenge` at start) to `/auth/sso/exchange` and receives the
 *    normal session.
 */
@Injectable()
export class SsoLoginService {
  private readonly logger = new Logger(SsoLoginService.name);
  private readonly returnUrls: string[];
  private readonly skewMs: number;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly configs: SsoConfigService,
    private readonly oidc: OidcService,
    private readonly sessions: SessionService,
    private readonly provisioning: MemberProvisioningService,
    private readonly events: EventsService,
    private readonly audit: AuditService,
    config: ConfigService<Env, true>,
    @Optional() private readonly settings?: SettingsService,
  ) {
    this.returnUrls = config
      .get('SSO_RETURN_URLS', { infer: true })
      .split(',')
      .map((u) => u.trim())
      .filter(Boolean);
    this.skewMs = config.get('SSO_CLOCK_SKEW_SEC', { infer: true }) * 1000;
  }

  // ---------------------------------------------------------------- start

  async start(input: { email: string; returnTo?: string; clientChallenge?: string }): Promise<SsoStartResult> {
    const domain = emailDomain(input.email);
    if (!domain) return { sso: false };
    const conn = await this.configs.connectionForDomain(domain);
    if (!conn?.enabled) return { sso: false };
    // The organisation switched the SSO module off: fall back to its other login methods.
    if (this.settings && !(await this.settings.isEnabled(conn.accountId, 'sso'))) return { sso: false };

    const returnTo = this.validateReturnTo(input.returnTo);
    if (input.clientChallenge !== undefined && !/^[A-Za-z0-9_-]{43}$/.test(input.clientChallenge)) {
      throw new BadRequestException({ code: 'invalid_client_challenge', message: 'clientChallenge must be a base64url SHA-256 (43 characters).' });
    }
    const [account] = await this.db.select({ name: accounts.name }).from(accounts).where(eq(accounts.id, conn.accountId)).limit(1);
    const state = randomToken(32);
    const base = {
      id: sha256(state),
      accountId: conn.accountId,
      protocol: conn.protocol,
      returnTo,
      clientChallenge: input.clientChallenge ?? null,
      loginHint: input.email.trim().toLowerCase(),
      expiresAt: new Date(Date.now() + STATE_TTL_MS),
    };

    let redirectUrl: string;
    if (conn.protocol === 'oidc') {
      const client = this.configs.oidcClient(conn);
      const meta = await this.oidc.discover(client.issuer).catch((err: Error) => {
        throw new BadRequestException({ code: 'idp_unavailable', message: err.message });
      });
      const nonce = randomToken(24);
      const codeVerifier = randomToken(48);
      await this.db.insert(ssoLoginStates).values({ ...base, nonce, codeVerifier });
      redirectUrl = this.oidc.authorizationUrl(meta, client, {
        state,
        nonce,
        codeChallenge: pkceChallenge(codeVerifier),
        loginHint: base.loginHint,
      });
    } else {
      await this.db.insert(ssoLoginStates).values(base);
      const saml = this.samlFor(conn, base.id);
      redirectUrl = await saml.getAuthorizeUrlAsync(state, undefined, { additionalParams: {} });
    }
    return {
      sso: true,
      protocol: conn.protocol,
      accountId: conn.accountId,
      accountName: account?.name ?? '',
      enforced: conn.enforce,
      redirectUrl,
    };
  }

  private validateReturnTo(raw: string | undefined): string {
    if (!raw) return DEFAULT_RETURN_URL;
    if (raw === DEFAULT_RETURN_URL) return raw;
    const allowed = this.returnUrls.some((prefix) => raw === prefix || (raw.startsWith(prefix) && /[/?]$/.test(prefix)));
    if (!allowed) throw new BadRequestException({ code: 'invalid_return_url', message: 'That return URL is not allowed.' });
    return raw;
  }

  // ----------------------------------------------------------------- OIDC

  /** Handles the IdP redirect. Returns the URL to send the browser to (the app, with a one-time code). */
  async oidcCallback(query: { state?: string; code?: string; error?: string; error_description?: string }): Promise<string> {
    if (!query.state) throw new SsoLoginError('invalid_state', 'The sign-in link is incomplete. Start again from the app.', null);
    const stateId = sha256(query.state);
    // Consume first: the state (and with it the nonce and PKCE verifier) is single use.
    const [row] = await this.db
      .update(ssoLoginStates)
      .set({ consumedAt: new Date() })
      .where(
        and(
          eq(ssoLoginStates.id, stateId),
          eq(ssoLoginStates.protocol, 'oidc'),
          isNull(ssoLoginStates.consumedAt),
          gt(ssoLoginStates.expiresAt, new Date()),
        ),
      )
      .returning();
    if (!row) {
      throw new SsoLoginError('invalid_state', 'This sign-in attempt has expired or was already used. Start again from the app.', null);
    }
    if (query.error) {
      throw new SsoLoginError('idp_error', `${query.error}${query.error_description ? `: ${query.error_description}` : ''}`, row.returnTo);
    }
    if (!query.code) throw new SsoLoginError('invalid_request', 'The identity provider did not return a code.', row.returnTo);

    const conn = await this.configs.connection(row.accountId);
    if (!conn?.enabled || conn.protocol !== 'oidc') {
      throw new SsoLoginError('sso_disabled', 'Single sign-on is no longer enabled for this account.', row.returnTo);
    }
    let email: string;
    let fullName: string | undefined;
    try {
      const result = await this.oidc.exchange(this.configs.oidcClient(conn), {
        code: query.code,
        codeVerifier: row.codeVerifier ?? '',
        nonce: row.nonce ?? '',
      });
      email = result.email;
      const c = result.claims;
      fullName = (typeof c.name === 'string' && c.name) || [c.given_name, c.family_name].filter((v) => typeof v === 'string').join(' ') || undefined;
    } catch (err) {
      const code = err instanceof OidcError ? err.code : 'idp_error';
      await this.auditFailure(row.accountId, 'sso_oidc', code, (err as Error).message);
      throw new SsoLoginError(code, (err as Error).message, row.returnTo);
    }
    return this.complete(conn, row, email, fullName, 'sso_oidc');
  }

  // ----------------------------------------------------------------- SAML

  async samlAcs(accountId: string, body: { SAMLResponse?: string; RelayState?: string }): Promise<string> {
    if (!body.SAMLResponse) throw new SsoLoginError('invalid_request', 'No SAMLResponse was posted.', null);
    const row = await this.findSamlState(accountId, body);
    if (!row) throw new SsoLoginError('invalid_state', 'This sign-in attempt has expired or was already used. Start again from the app.', null);
    const conn = await this.configs.connection(accountId);
    if (!conn?.enabled || conn.protocol !== 'saml') {
      throw new SsoLoginError('sso_disabled', 'Single sign-on is no longer enabled for this account.', row.returnTo);
    }
    let identity: { email: string; fullName?: string };
    try {
      const profile = await validateSamlResponse(this.samlFor(conn, row.id), body.SAMLResponse, this.configs.acsUrl(accountId));
      identity = samlIdentity(profile);
    } catch (err) {
      const code = err instanceof SamlValidationError ? err.code : 'invalid_response';
      await this.auditFailure(accountId, 'sso_saml', code, (err as Error).message);
      throw new SsoLoginError(code, (err as Error).message, row.returnTo);
    }
    return this.complete(conn, row, identity.email, identity.fullName, 'sso_saml');
  }

  async spMetadata(accountId: string): Promise<string> {
    const conn = await this.configs.connection(accountId);
    if (!conn || conn.protocol !== 'saml') throw new BadRequestException('SAML is not configured for this account');
    return this.samlFor(conn, '').generateServiceProviderMetadata(null, null);
  }

  private async findSamlState(accountId: string, body: { SAMLResponse?: string; RelayState?: string }) {
    const live = and(
      eq(ssoLoginStates.accountId, accountId),
      eq(ssoLoginStates.protocol, 'saml'),
      isNull(ssoLoginStates.consumedAt),
      gt(ssoLoginStates.expiresAt, new Date()),
    );
    if (body.RelayState) {
      const [row] = await this.db.select().from(ssoLoginStates).where(and(live, eq(ssoLoginStates.id, sha256(body.RelayState)))).limit(1);
      if (row) return row;
    }
    // Some IdPs drop RelayState; fall back to the (not yet verified) InResponseTo for the lookup only.
    const xml = Buffer.from(body.SAMLResponse ?? '', 'base64').toString('utf8');
    const inResponseTo = /<(?:\w+:)?Response\b[^>]*\sInResponseTo="([^"]+)"/.exec(xml)?.[1];
    if (!inResponseTo) return null;
    const [row] = await this.db.select().from(ssoLoginStates).where(and(live, eq(ssoLoginStates.samlRequestId, inResponseTo))).limit(1);
    return row ?? null;
  }

  /** node-saml bound to one login state row: the request id lives on the row and is consumed with it. */
  private samlFor(conn: SsoConnection, stateId: string) {
    const db = this.db;
    const store: SamlReplayStore = {
      async saveRequest(requestId) {
        if (stateId) await db.update(ssoLoginStates).set({ samlRequestId: requestId }).where(eq(ssoLoginStates.id, stateId));
      },
      async getRequest(requestId) {
        const [row] = await db
          .select({ createdAt: ssoLoginStates.createdAt })
          .from(ssoLoginStates)
          .where(
            and(
              eq(ssoLoginStates.id, stateId),
              eq(ssoLoginStates.samlRequestId, requestId),
              isNull(ssoLoginStates.consumedAt),
              gt(ssoLoginStates.expiresAt, new Date()),
            ),
          )
          .limit(1);
        return row ? row.createdAt.toISOString() : null;
      },
      async consumeRequest(requestId) {
        const [row] = await db
          .update(ssoLoginStates)
          .set({ consumedAt: new Date() })
          .where(and(eq(ssoLoginStates.id, stateId), eq(ssoLoginStates.samlRequestId, requestId), isNull(ssoLoginStates.consumedAt)))
          .returning({ createdAt: ssoLoginStates.createdAt });
        return row ? row.createdAt.toISOString() : null;
      },
      async rememberAssertion(assertionId, expiresAtMs) {
        // Seen assertion ids share the state table as consumed marker rows.
        const inserted = await db
          .insert(ssoLoginStates)
          .values({
            id: `assertion:${sha256(`${conn.accountId}:${assertionId}`)}`,
            accountId: conn.accountId,
            protocol: 'saml_assertion',
            returnTo: '',
            expiresAt: new Date(expiresAtMs),
            consumedAt: new Date(),
          })
          .onConflictDoNothing()
          .returning({ id: ssoLoginStates.id });
        return inserted.length > 0;
      },
    };
    return buildSaml({
      entityId: this.configs.spEntityId(conn.accountId),
      acsUrl: this.configs.acsUrl(conn.accountId),
      idp: this.configs.samlIdp(conn),
      clockSkewMs: this.skewMs,
      store,
    });
  }

  // ------------------------------------------------------- common ending

  /**
   * Maps the IdP identity to a member: the email must be on one of the
   * account's verified domains (an IdP cannot vouch for addresses outside
   * them), then the existing membership is used or — with JIT on — the
   * user and membership are created.
   */
  private async complete(
    conn: SsoConnection,
    row: typeof ssoLoginStates.$inferSelect,
    email: string,
    fullName: string | undefined,
    method: 'sso_oidc' | 'sso_saml',
  ): Promise<string> {
    const fail = async (code: string, message: string): Promise<never> => {
      await this.auditFailure(conn.accountId, method, code, message, email);
      throw new SsoLoginError(code, message, row.returnTo);
    };
    const domain = emailDomain(email);
    const verified = await this.configs.verifiedDomains(conn.accountId);
    if (!domain || !verified.includes(domain)) {
      return fail('email_domain_not_allowed', `${email} is not on a verified domain of this account.`);
    }

    const userId = await this.events.transaction(async (tx) => {
      const { userId: existingId } = await this.provisioning
        .ensureUser(tx, email, fullName)
        .then((r) => ({ userId: r.userId }));
      const membership = await this.provisioning.membership(conn.accountId, existingId, tx);
      if (membership) {
        if (membership.status !== 'active') throw new SsoLoginError('membership_inactive', 'Your access to this account has been deactivated.', row.returnTo);
        return existingId;
      }
      if (!conn.jitProvisioning) {
        throw new SsoLoginError('not_provisioned', 'You have not been added to this account yet. Ask an admin to invite you.', row.returnTo);
      }
      await this.provisioning.addMember(tx, { accountId: conn.accountId, userId: null }, conn.accountId, existingId, conn.defaultRole);
      await this.audit.record(
        { accountId: conn.accountId, actorType: 'system' },
        { action: 'member.provisioned_jit', targetType: 'user', targetId: existingId, metadata: { email, role: conn.defaultRole, method } },
        tx,
      );
      return existingId;
    }).catch(async (err) => {
      if (err instanceof SsoLoginError) await this.auditFailure(conn.accountId, method, err.code, err.message, email);
      throw err;
    });

    const code = randomToken(32);
    await this.db.insert(ssoHandoffCodes).values({
      codeHash: sha256(code),
      userId,
      accountId: conn.accountId,
      method,
      clientChallenge: row.clientChallenge,
      expiresAt: new Date(Date.now() + HANDOFF_TTL_MS),
    });
    return appendParams(row.returnTo, { code });
  }

  /** Step 4: one-time code → session. */
  async exchange(input: { code: string; codeVerifier?: string }, meta: { ip?: string | null; userAgent?: string }): Promise<AuthSession> {
    const [row] = await this.db
      .update(ssoHandoffCodes)
      .set({ consumedAt: new Date() })
      .where(
        and(
          eq(ssoHandoffCodes.codeHash, sha256(input.code)),
          isNull(ssoHandoffCodes.consumedAt),
          gt(ssoHandoffCodes.expiresAt, new Date()),
        ),
      )
      .returning();
    if (!row) throw new UnauthorizedException({ code: 'invalid_code', message: 'This sign-in code has expired or was already used.' });
    if (row.clientChallenge && (!input.codeVerifier || pkceChallenge(input.codeVerifier) !== row.clientChallenge)) {
      throw new UnauthorizedException({ code: 'invalid_code_verifier', message: 'The code verifier does not match this sign-in.' });
    }
    return this.sessions.createSession(row.userId, row.accountId, meta.userAgent, {
      method: row.method as 'sso_oidc' | 'sso_saml',
      ip: meta.ip,
    });
  }

  /** Housekeeping for the maintenance job. */
  async purgeExpired(): Promise<number> {
    const cutoff = new Date(Date.now() - 24 * 60 * 60 * 1000);
    const states = await this.db.delete(ssoLoginStates).where(lt(ssoLoginStates.expiresAt, cutoff)).returning({ id: ssoLoginStates.id });
    const codes = await this.db
      .delete(ssoHandoffCodes)
      .where(or(lt(ssoHandoffCodes.expiresAt, cutoff), sql`${ssoHandoffCodes.consumedAt} < ${cutoff}`))
      .returning({ c: ssoHandoffCodes.codeHash });
    return states.length + codes.length;
  }

  private async auditFailure(accountId: string, method: string, reason: string, detail: string, email?: string): Promise<void> {
    this.logger.warn(`SSO login failed for account ${accountId} (${method}): ${reason} — ${detail}`);
    await this.audit.record(
      { accountId, actorType: 'system' },
      { action: 'auth.login.failed', targetType: 'account', targetId: accountId, metadata: { method, reason, ...(email ? { email } : {}) } },
    );
  }
}

export function appendParams(url: string, params: Record<string, string>): string {
  const query = new URLSearchParams(params).toString();
  return `${url}${url.includes('?') ? '&' : '?'}${query}`;
}
