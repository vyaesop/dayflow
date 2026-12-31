import { BadRequestException, Inject, Injectable, Logger, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { and, eq, gt, isNull, lt } from 'drizzle-orm';
import { createHash } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import { telegramLogins, users } from '../../db/schema';
import type { SelectTokenPayload, TelegramLinkPayload } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { SessionService, type AccountSummary } from '../auth/session.service';
import { OidcError, pkceChallenge, randomToken } from './oidc';
import { OidcService, type OidcClientConfig } from './oidc.service';
import { appendParams, SsoLoginError } from './sso-login.service';

/** Three slashes on purpose: the whole route is the path, so it cannot be mistaken for the SSO return URL. */
export const TELEGRAM_APP_RETURN_URL = 'dayflow:///telegram/callback';
const STATE_TTL_MS = 10 * 60 * 1000;
const HANDOFF_TTL_MS = 2 * 60 * 1000;

export type TelegramExchangeResult =
  | { status: 'existing'; selectToken: string; accounts: AccountSummary[] }
  | { status: 'email_required'; linkToken: string; fullName: string | null };

function sha256(value: string): string {
  return createHash('sha256').update(value).digest('hex');
}

/**
 * "Continue with Telegram" (OpenID Connect, https://core.telegram.org/bots/telegram-login):
 *
 * 1. `start` stores a login attempt and returns the Telegram URL to open.
 * 2. Telegram sends the browser to `/auth/telegram/callback`; the id_token is
 *    validated and the browser goes on to the app with a one-time code.
 * 3. The app trades the code (plus its PKCE verifier) at `exchange`. A linked
 *    Telegram account continues like a verified email code. An unknown one gets
 *    a `linkToken`: Telegram never shares an email address and every Dayflow
 *    user has one, so the user proves theirs once through `/auth/otp/*`,
 *    passing the token to `otp/verify`, which links the two.
 */
@Injectable()
export class TelegramLoginService {
  private readonly logger = new Logger(TelegramLoginService.name);
  private readonly client: OidcClientConfig | null;
  private readonly returnUrls: ReadonlySet<string>;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly oidc: OidcService,
    private readonly sessions: SessionService,
    private readonly jwt: JwtService,
    config: ConfigService<Env, true>,
  ) {
    const clientId = config.get('TELEGRAM_CLIENT_ID', { infer: true });
    const clientSecret = config.get('TELEGRAM_CLIENT_SECRET', { infer: true });
    const baseUrl = config.get('PUBLIC_BASE_URL', { infer: true }) ?? `http://localhost:${config.get('PORT', { infer: true })}`;
    this.client =
      clientId && clientSecret
        ? {
            issuer: config.get('TELEGRAM_ISSUER', { infer: true }),
            clientId,
            clientSecret,
            scopes: 'openid profile',
            redirectUri: `${baseUrl}/v1/auth/telegram/callback`,
            // Telegram does not document whether id_tokens carry the nonce in this flow.
            nonceOptional: true,
            clientIdInBody: true,
          }
        : null;
    // The web app runs on an origin the API already trusts, and routes in the URL fragment.
    const webOrigins = config
      .get('CORS_ORIGINS', { infer: true })
      .split(',')
      .map((o) => o.trim().replace(/\/+$/, ''))
      .filter(Boolean);
    this.returnUrls = new Set([TELEGRAM_APP_RETURN_URL, ...webOrigins.map((o) => `${o}/#/telegram/callback`)]);
  }

  get enabled(): boolean {
    return this.client !== null;
  }

  private requireClient(): OidcClientConfig {
    if (!this.client) {
      throw new BadRequestException({ code: 'telegram_not_configured', message: 'Telegram sign-in is not available on this server.' });
    }
    return this.client;
  }

  async start(input: { returnTo?: string; clientChallenge: string }): Promise<{ redirectUrl: string }> {
    const client = this.requireClient();
    const returnTo = input.returnTo ?? TELEGRAM_APP_RETURN_URL;
    if (!this.returnUrls.has(returnTo)) {
      throw new BadRequestException({ code: 'invalid_return_url', message: 'That return URL is not allowed.' });
    }
    const meta = await this.oidc.discover(client.issuer).catch((err: Error) => {
      this.logger.warn(`Telegram discovery failed: ${err.message}`);
      throw new BadRequestException({ code: 'telegram_unavailable', message: 'Telegram sign-in is unavailable right now. Please try again.' });
    });
    const state = randomToken(32);
    const nonce = randomToken(24);
    const codeVerifier = randomToken(48);
    await this.db.insert(telegramLogins).values({
      id: sha256(state),
      nonce,
      codeVerifier,
      returnTo,
      clientChallenge: input.clientChallenge,
      expiresAt: new Date(Date.now() + STATE_TTL_MS),
    });
    return { redirectUrl: this.oidc.authorizationUrl(meta, client, { state, nonce, codeChallenge: pkceChallenge(codeVerifier) }) };
  }

  /** Handles Telegram's redirect. Returns the URL to send the browser to (the app, with a one-time code). */
  async callback(query: { state?: unknown; code?: unknown; error?: unknown }): Promise<string> {
    const client = this.requireClient();
    // Consume first: the state (and with it the PKCE verifier) is single use.
    const [row] =
      typeof query.state === 'string'
        ? await this.db
            .update(telegramLogins)
            .set({ consumedAt: new Date() })
            .where(and(eq(telegramLogins.id, sha256(query.state)), isNull(telegramLogins.consumedAt), gt(telegramLogins.expiresAt, new Date())))
            .returning()
        : [];
    if (!row) {
      throw new SsoLoginError('invalid_state', 'This sign-in attempt has expired or was already used. Start again from the app.', null);
    }
    if (query.error || typeof query.code !== 'string') {
      throw new SsoLoginError(query.error === 'access_denied' ? 'access_denied' : 'telegram_error', 'Telegram sign-in was not completed.', row.returnTo);
    }
    let sub: string;
    let fullName: string | null;
    try {
      const claims = await this.oidc.redeem(client, { code: query.code, codeVerifier: row.codeVerifier, nonce: row.nonce });
      sub = claims.sub;
      fullName = typeof claims.name === 'string' ? claims.name.trim().slice(0, 120) || null : null;
    } catch (err) {
      this.logger.warn(`Telegram login failed: ${err instanceof OidcError ? err.code : 'error'} — ${(err as Error).message}`);
      throw new SsoLoginError('telegram_error', 'Telegram sign-in could not be verified. Please try again.', row.returnTo);
    }
    const code = randomToken(32);
    await this.db
      .update(telegramLogins)
      .set({ telegramSub: sub, fullName, handoffHash: sha256(code), expiresAt: new Date(Date.now() + HANDOFF_TTL_MS) })
      .where(eq(telegramLogins.id, row.id));
    return appendParams(row.returnTo, { code });
  }

  async exchange(input: { code: string; codeVerifier: string }): Promise<TelegramExchangeResult> {
    const [row] = await this.db
      .update(telegramLogins)
      .set({ exchangedAt: new Date() })
      .where(and(eq(telegramLogins.handoffHash, sha256(input.code)), isNull(telegramLogins.exchangedAt), gt(telegramLogins.expiresAt, new Date())))
      .returning();
    if (!row?.telegramSub) {
      throw new UnauthorizedException({ code: 'invalid_code', message: 'This sign-in code has expired or was already used.' });
    }
    if (pkceChallenge(input.codeVerifier) !== row.clientChallenge) {
      throw new UnauthorizedException({ code: 'invalid_code_verifier', message: 'The code verifier does not match this sign-in.' });
    }
    const [user] = await this.db.select({ id: users.id }).from(users).where(eq(users.telegramSub, row.telegramSub)).limit(1);
    if (!user) {
      const payload: TelegramLinkPayload = { typ: 'telegram_link', tg: row.telegramSub };
      return { status: 'email_required', linkToken: await this.jwt.signAsync(payload, { expiresIn: '30m' }), fullName: row.fullName };
    }
    const payload: SelectTokenPayload = { sub: user.id, typ: 'select', amr: 'telegram' };
    return {
      status: 'existing',
      selectToken: await this.jwt.signAsync(payload, { expiresIn: '10m' }),
      accounts: await this.sessions.accountsForUser(user.id),
    };
  }

  /** Housekeeping for the maintenance job. */
  async purgeExpired(): Promise<number> {
    const cutoff = new Date(Date.now() - 24 * 60 * 60 * 1000);
    const rows = await this.db.delete(telegramLogins).where(lt(telegramLogins.expiresAt, cutoff)).returning({ id: telegramLogins.id });
    return rows.length;
  }
}
