import { createSign } from 'node:crypto';
import { Inject, Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, eq, inArray } from 'drizzle-orm';
import type { Env } from '../../config/env';
import { parseServiceAccount, type FcmServiceAccount } from '../../config/fcm-account';
import { Database, DRIZZLE } from '../../db/db.module';
import { deviceTokens } from '../../db/schema';

export interface PushMessage {
  title: string;
  body: string;
  /** Delivered to the app when the notification is tapped. */
  data: Record<string, string>;
}

const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const TIMEOUT_MS = 10_000;

/**
 * Push notifications through Firebase Cloud Messaging's HTTP v1 API, off
 * until FCM_SERVICE_ACCOUNT is set. Two plain HTTPS calls (OAuth token, send),
 * so no Firebase SDK is needed. Devices are addressed by Firebase
 * installation id (`fid`), which replaces FCM's deprecated tokens.
 */
@Injectable()
export class PushService {
  private readonly logger = new Logger(PushService.name);
  private readonly account: FcmServiceAccount | null;
  private token: { value: string; expiresAt: number } | null = null;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    config: ConfigService<Env, true>,
  ) {
    const raw = config.get('FCM_SERVICE_ACCOUNT', { infer: true });
    this.account = raw ? parseServiceAccount(raw) : null;
  }

  get enabled(): boolean {
    return this.account !== null;
  }

  /** A device belongs to whoever signed in on it last. */
  async register(userId: string, token: string, platform: string): Promise<void> {
    await this.db
      .insert(deviceTokens)
      .values({ userId, fcmToken: token, platform })
      .onConflictDoUpdate({ target: deviceTokens.fcmToken, set: { userId, platform, createdAt: new Date() } });
  }

  async unregister(userId: string, token: string): Promise<void> {
    await this.db.delete(deviceTokens).where(and(eq(deviceTokens.userId, userId), eq(deviceTokens.fcmToken, token)));
  }

  /**
   * Sends to each of the user's devices and forgets the ones FCM reports as
   * gone. Throws, so the job retries, only when no device could be reached:
   * retrying after a partial success would notify the others twice.
   */
  async send(userId: string, message: PushMessage): Promise<void> {
    if (!this.account) return;
    const devices = await this.db.select().from(deviceTokens).where(eq(deviceTokens.userId, userId));
    if (devices.length === 0) return;

    const accessToken = await this.accessToken(this.account);
    const results = await Promise.all(
      devices.map((d) =>
        this.sendOne(this.account!, accessToken, d.fcmToken, message).catch((e: unknown) => {
          this.logger.warn(`Push failed: ${e instanceof Error ? e.message : String(e)}`);
          return 'failed' as const;
        }),
      ),
    );
    const gone = devices.filter((_, i) => results[i] === 'gone').map((d) => d.id);
    if (gone.length) await this.db.delete(deviceTokens).where(inArray(deviceTokens.id, gone));
    if (results.includes('failed') && !results.includes('sent')) throw new Error('Push delivery failed');
  }

  private async sendOne(account: FcmServiceAccount, accessToken: string, installationId: string, message: PushMessage): Promise<'sent' | 'gone'> {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(account.projectId)}/messages:send`, {
      method: 'POST',
      headers: { authorization: `Bearer ${accessToken}`, 'content-type': 'application/json' },
      body: JSON.stringify({
        message: {
          fid: installationId,
          notification: { title: message.title, body: message.body },
          data: message.data,
          android: { priority: 'HIGH' },
          apns: { payload: { aps: { sound: 'default' } } },
        },
      }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (res.ok) return 'sent';
    const body = await res.text();
    // The app was uninstalled or its registration dropped.
    if (res.status === 404 || body.includes('UNREGISTERED')) return 'gone';
    if (res.status === 401) this.token = null;
    throw new Error(`FCM answered ${res.status}`);
  }

  private async accessToken(account: FcmServiceAccount): Promise<string> {
    if (this.token && this.token.expiresAt > Date.now()) return this.token.value;
    const res = await fetch(account.tokenUri, {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: serviceAccountAssertion(account, Date.now()),
      }),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    if (!res.ok) throw new Error(`Google token endpoint answered ${res.status}`);
    const json = (await res.json()) as { access_token: string; expires_in: number };
    // Renewed a minute early so a send never carries an expiring token.
    this.token = { value: json.access_token, expiresAt: Date.now() + (json.expires_in - 60) * 1000 };
    return json.access_token;
  }
}

/** The RS256 JWT a service account trades for an access token. */
export function serviceAccountAssertion(account: FcmServiceAccount, nowMs: number): string {
  const encode = (value: unknown) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const iat = Math.floor(nowMs / 1000);
  const unsigned = `${encode({ alg: 'RS256', typ: 'JWT' })}.${encode({
    iss: account.clientEmail,
    scope: SCOPE,
    aud: account.tokenUri,
    iat,
    exp: iat + 3600,
  })}`;
  return `${unsigned}.${createSign('RSA-SHA256').update(unsigned).sign(account.privateKey, 'base64url')}`;
}
