import { Inject, Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { and, eq, isNull, lt, or } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import {
  accounts,
  boardPresence,
  boards,
  domainEvents,
  invitations,
  items,
  jobs,
  otpCodes,
  otpThrottle,
  refreshTokens,
} from '../../db/schema';
import { JobsService } from '../events/jobs.service';

const DAY_MS = 24 * 60 * 60 * 1000;

/** How long the outbox keeps events (realtime resume and late subscribers read from it). */
export const EVENT_RETENTION_DAYS = 30;

/**
 * Housekeeping, run as recurring jobs on the Postgres queue so it happens on
 * long-running hosts (in-process worker) and on serverless (the cron-driven
 * drain endpoint) alike: purges dead auth artifacts and old outbox/queue rows
 * so tables don't grow without bound, empties the trash, and executes account
 * deletions whose 30-day grace period has ended. Every task is idempotent, so
 * an occurrence that runs twice (at-least-once delivery) is harmless.
 */
@Injectable()
export class MaintenanceService implements OnModuleInit {
  private readonly logger = new Logger(MaintenanceService.name);

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly jobs: JobsService,
  ) {}

  onModuleInit(): void {
    const recurring: Array<[string, string, () => Promise<void>]> = [
      ['maintenance.purge_auth', '04:10', () => this.purgeAuthArtifacts()],
      ['maintenance.purge_trash', '04:20', () => this.purgeTrash()],
      ['maintenance.account_deletions', '04:30', () => this.processDueAccountDeletions()],
      ['maintenance.purge_outbox', '04:40', () => this.purgeOutbox()],
    ];
    for (const [queue, at, task] of recurring) {
      this.jobs.register(queue, () => task(), { maxAttempts: 3, backoffMs: 60_000 });
      this.jobs.schedule(queue, { dailyAtUtc: at });
    }
  }

  async purgeAuthArtifacts(): Promise<void> {
    const now = Date.now();
    const [tokens, otps, ledgers, invites] = await Promise.all([
      // Keep expired tokens 7 days and revoked ones 30 for incident forensics.
      this.db
        .delete(refreshTokens)
        .where(
          or(
            lt(refreshTokens.expiresAt, new Date(now - 7 * DAY_MS)),
            lt(refreshTokens.revokedAt, new Date(now - 30 * DAY_MS)),
          ),
        )
        .returning({ id: refreshTokens.id }),
      this.db
        .delete(otpCodes)
        .where(lt(otpCodes.expiresAt, new Date(now - DAY_MS)))
        .returning({ id: otpCodes.id }),
      this.db
        .delete(otpThrottle)
        .where(
          and(
            lt(otpThrottle.updatedAt, new Date(now - DAY_MS)),
            or(isNull(otpThrottle.lockedUntil), lt(otpThrottle.lockedUntil, new Date(now))),
          ),
        )
        .returning({ email: otpThrottle.email }),
      this.db
        .delete(invitations)
        .where(lt(invitations.expiresAt, new Date(now - 30 * DAY_MS)))
        .returning({ id: invitations.id }),
    ]);
    this.logger.log(
      `Purged ${tokens.length} refresh tokens, ${otps.length} OTP codes, ${ledgers.length} OTP ledgers, ${invites.length} invitations`,
    );
  }

  async purgeTrash(): Promise<void> {
    // Trash keeps rows 30 days; after that boards and items are gone for good.
    const cutoff = new Date(Date.now() - 30 * DAY_MS);
    const [gone, orphans] = await Promise.all([
      this.db.delete(boards).where(lt(boards.trashedAt, cutoff)).returning({ id: boards.id }),
      this.db.delete(items).where(lt(items.trashedAt, cutoff)).returning({ id: items.id }),
    ]);
    this.logger.log(`Purged ${gone.length} boards and ${orphans.length} items from the trash`);
  }

  async processDueAccountDeletions(): Promise<void> {
    // Everything account-scoped cascades from the accounts row.
    const deleted = await this.db
      .delete(accounts)
      .where(lt(accounts.deletionScheduledAt, new Date()))
      .returning({ id: accounts.id, name: accounts.name });
    for (const account of deleted) {
      this.logger.warn(`Deleted account ${account.id} ("${account.name}") after its grace period`);
    }
  }

  /** Old outbox events, finished jobs and presence rows left behind by crashed instances. */
  async purgeOutbox(): Promise<void> {
    const now = Date.now();
    const [events, done, dead, presence] = await Promise.all([
      this.db
        .delete(domainEvents)
        .where(lt(domainEvents.createdAt, new Date(now - EVENT_RETENTION_DAYS * DAY_MS)))
        .returning({ id: domainEvents.id }),
      this.db
        .delete(jobs)
        .where(and(eq(jobs.status, 'done'), lt(jobs.updatedAt, new Date(now - 7 * DAY_MS))))
        .returning({ id: jobs.id }),
      this.db
        .delete(jobs)
        .where(and(eq(jobs.status, 'dead'), lt(jobs.updatedAt, new Date(now - 30 * DAY_MS))))
        .returning({ id: jobs.id }),
      this.db
        .delete(boardPresence)
        .where(lt(boardPresence.lastSeenAt, new Date(now - DAY_MS)))
        .returning({ id: boardPresence.connectionId }),
    ]);
    this.logger.log(
      `Purged ${events.length} domain events, ${done.length} finished and ${dead.length} dead jobs, ${presence.length} stale presence rows`,
    );
  }
}
