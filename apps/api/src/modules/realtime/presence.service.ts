import { Inject, Injectable } from '@nestjs/common';
import { and, eq, gt, ne, sql } from 'drizzle-orm';
import { randomBytes } from 'node:crypto';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardPresence, userProfiles } from '../../db/schema';

export interface Viewer {
  userId: string;
  fullName: string;
  avatarUrl: string | null;
}

/** A presence row older than this belongs to a connection that is gone (crashed instance). */
export const PRESENCE_STALE_MS = 75_000;

/**
 * Who is viewing which board, stored in `board_presence` so every API
 * instance can list viewers connected to its peers. The gateway refreshes its
 * own rows on each heartbeat (30s); readers ignore rows past
 * `PRESENCE_STALE_MS`, so a crashed instance's viewers fade out on their own.
 */
@Injectable()
export class PresenceService {
  /** Identifies this process's rows. */
  readonly instanceId = randomBytes(6).toString('hex');

  constructor(@Inject(DRIZZLE) private readonly db: Database) {}

  /**
   * Marks the connection as viewing `boardId`. `firstForUser` is true when no
   * other live connection of the same user is on the board — only then do
   * other viewers need a "joined" signal.
   */
  async join(connectionId: string, boardId: string, userId: string): Promise<{ firstForUser: boolean; viewers: Viewer[] }> {
    await this.db
      .insert(boardPresence)
      .values({ connectionId, boardId, userId, instanceId: this.instanceId })
      .onConflictDoUpdate({
        target: [boardPresence.connectionId, boardPresence.boardId],
        set: { lastSeenAt: sql`now()`, userId, instanceId: this.instanceId },
      });
    const others = await this.db
      .select({ connectionId: boardPresence.connectionId })
      .from(boardPresence)
      .where(
        and(
          eq(boardPresence.boardId, boardId),
          eq(boardPresence.userId, userId),
          ne(boardPresence.connectionId, connectionId),
          this.fresh(),
        ),
      )
      .limit(1);
    return { firstForUser: others.length === 0, viewers: await this.viewers(boardId) };
  }

  /** Removes the connection from `boardId`; `lastForUser` when the user has no other live connection there. */
  async leave(connectionId: string, boardId: string, userId: string): Promise<{ lastForUser: boolean }> {
    await this.db
      .delete(boardPresence)
      .where(and(eq(boardPresence.connectionId, connectionId), eq(boardPresence.boardId, boardId)));
    const others = await this.db
      .select({ connectionId: boardPresence.connectionId })
      .from(boardPresence)
      .where(and(eq(boardPresence.boardId, boardId), eq(boardPresence.userId, userId), this.fresh()))
      .limit(1);
    return { lastForUser: others.length === 0 };
  }

  /** Distinct users currently viewing the board. */
  async viewers(boardId: string): Promise<Viewer[]> {
    const rows = await this.db
      .selectDistinctOn([boardPresence.userId], {
        userId: boardPresence.userId,
        fullName: userProfiles.fullName,
        avatarUrl: userProfiles.avatarUrl,
      })
      .from(boardPresence)
      .leftJoin(userProfiles, eq(userProfiles.userId, boardPresence.userId))
      .where(and(eq(boardPresence.boardId, boardId), this.fresh()))
      .orderBy(boardPresence.userId);
    return rows.map((r) => ({ userId: r.userId, fullName: r.fullName ?? '', avatarUrl: r.avatarUrl ?? null }));
  }

  async profile(userId: string): Promise<Viewer> {
    const [row] = await this.db
      .select({ fullName: userProfiles.fullName, avatarUrl: userProfiles.avatarUrl })
      .from(userProfiles)
      .where(eq(userProfiles.userId, userId))
      .limit(1);
    return { userId, fullName: row?.fullName ?? '', avatarUrl: row?.avatarUrl ?? null };
  }

  /** Keeps this instance's rows fresh; called from the gateway heartbeat. */
  async heartbeat(): Promise<void> {
    await this.db.update(boardPresence).set({ lastSeenAt: sql`now()` }).where(eq(boardPresence.instanceId, this.instanceId));
  }

  /** Drops this instance's rows on shutdown. */
  async clearInstance(): Promise<void> {
    await this.db.delete(boardPresence).where(eq(boardPresence.instanceId, this.instanceId));
  }

  private fresh() {
    return gt(boardPresence.lastSeenAt, sql`now() - (${PRESENCE_STALE_MS} * interval '1 millisecond')`);
  }
}
