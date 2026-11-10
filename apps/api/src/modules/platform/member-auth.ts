import { and, eq } from 'drizzle-orm';
import type { Database } from '../../db/db.module';
import { accountMembers } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';

/**
 * Rebuilds an AuthContext for background work done on someone's behalf
 * (webhook visibility checks, import/export jobs), with their *current*
 * role. Null when they are no longer an active member — the work must stop.
 */
export async function memberAuth(db: Database, accountId: string, userId: string): Promise<AuthContext | null> {
  const [row] = await db
    .select({ role: accountMembers.role })
    .from(accountMembers)
    .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.userId, userId), eq(accountMembers.status, 'active')))
    .limit(1);
  return row ? { accountId, userId, role: row.role } : null;
}
