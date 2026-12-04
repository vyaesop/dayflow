import { Inject, Injectable, Logger, OnModuleInit, Optional } from '@nestjs/common';
import { and, eq, isNull } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { notificationPrefs, notifications, userProfiles, users } from '../../db/schema';
import { JobsService } from '../events/jobs.service';
import { MailService } from '../mail/mail.service';
import { SettingsService } from '../settings/settings.service';
import { describeNotification } from './notification-copy';

export interface NotificationInput {
  accountId: string;
  userId: string;
  type: 'mention' | 'assigned' | 'reply' | 'account_invite' | 'board_invite' | 'update_on_subscribed' | 'automation' | 'webhook_disabled' | 'approval' | 'board_duplicated';
  actorUserId: string | null;
  payload: Record<string, unknown>;
}

export const NOTIFICATION_EMAIL_QUEUE = 'notifications.email';

/**
 * Single entry point for creating notifications. The in-app rows are written
 * on the caller's executor — pass the request transaction so they commit (or
 * roll back) with the change that caused them — and each one that may need
 * an email gets a `notifications.email` job in the same transaction.
 *
 * The email job runs outside the request with retries and backoff (a mail
 * provider outage no longer slows or fails writes). It is idempotent:
 * `email_sent_at` is checked before and stamped after sending, so a retried
 * or duplicated job never mails twice once a send has been recorded.
 */
@Injectable()
export class NotifierService implements OnModuleInit {
  private readonly logger = new Logger(NotifierService.name);

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly mail: MailService,
    private readonly jobs: JobsService,
    @Optional() private readonly settings?: SettingsService,
  ) {}

  onModuleInit(): void {
    this.jobs.register<{ notificationId: string }>(
      NOTIFICATION_EMAIL_QUEUE,
      ({ notificationId }) => this.sendEmail(notificationId),
      { maxAttempts: 6, backoffMs: 30_000 },
    );
  }

  async dispatch(inputs: NotificationInput[], options?: { email?: boolean; tx?: Executor }): Promise<void> {
    if (inputs.length === 0) return;
    const exec = options?.tx ?? this.db;
    const rows = await exec.insert(notifications).values(inputs).returning({ id: notifications.id });
    if (options?.email === false) return;
    // Recipients with email turned off are filtered when the job runs, so a
    // preference change made in between is honoured.
    await this.jobs.enqueueMany(
      exec,
      rows.map((row) => ({ queue: NOTIFICATION_EMAIL_QUEUE, payload: { notificationId: row.id }, dedupeKey: `email:${row.id}` })),
    );
  }

  /** Job handler: emails one notification if its recipient still wants email. */
  async sendEmail(notificationId: string): Promise<void> {
    const [row] = await this.db
      .select({
        id: notifications.id,
        accountId: notifications.accountId,
        type: notifications.type,
        actorUserId: notifications.actorUserId,
        payload: notifications.payload,
        emailSentAt: notifications.emailSentAt,
        email: users.email,
        language: userProfiles.language,
        emailEnabled: notificationPrefs.emailEnabled,
      })
      .from(notifications)
      .innerJoin(users, eq(users.id, notifications.userId))
      .leftJoin(userProfiles, eq(userProfiles.userId, notifications.userId))
      .leftJoin(notificationPrefs, eq(notificationPrefs.userId, notifications.userId))
      .where(eq(notifications.id, notificationId))
      .limit(1);
    // Deleted (account gone), already sent, or opted out: nothing to do.
    // A missing prefs row means defaults (enabled); an explicit false opts out.
    if (!row || row.emailSentAt || row.emailEnabled === false) return;

    let actorName = '';
    if (row.actorUserId) {
      const [actor] = await this.db
        .select({ fullName: userProfiles.fullName })
        .from(userProfiles)
        .where(eq(userProfiles.userId, row.actorUserId))
        .limit(1);
      actorName = actor?.fullName ?? '';
    }
    const copy = describeNotification(
      row.type,
      actorName,
      row.payload as { boardName?: string; itemName?: string; accountName?: string; snippet?: string; message?: string },
      row.language,
    );
    if (!copy) return;

    // Throws on provider failure → the job is retried with backoff.
    // Sent in the organisation's name and colours (Settings → Branding).
    const brand = (await this.settings?.brandFor(row.accountId)) ?? undefined;
    await this.mail.sendNotificationEmail(row.email, copy.subject, copy.line, brand, row.language);
    await this.db
      .update(notifications)
      .set({ emailSentAt: new Date() })
      .where(and(eq(notifications.id, notificationId), isNull(notifications.emailSentAt)));
    this.logger.debug(`Notification ${notificationId} emailed`);
  }
}
