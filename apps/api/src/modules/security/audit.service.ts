import { ForbiddenException, Inject, Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, desc, eq, gte, inArray, like, lt, lte, or, type SQL } from 'drizzle-orm';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { auditLog } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import { currentRequestId } from '../../common/request-context';
import type { Env } from '../../config/env';
import { JobsService } from '../events/jobs.service';

/**
 * Action names, `area.verb`. The API-token worker records
 * `api_token.created` / `api_token.revoked` (target = the token id,
 * metadata = { name, scopes }) through the same `record()`.
 */
export const AUDIT_ACTIONS = [
  'auth.login.succeeded',
  'auth.login.failed',
  'auth.login.break_glass',
  'auth.logout',
  'auth.refresh_reuse_detected',
  'auth.password.changed',
  'auth.telegram.linked',
  'auth.2fa.enabled',
  'auth.2fa.disabled',
  'auth.2fa.recovery_codes_regenerated',
  'auth.2fa.recovery_code_used',
  'auth.2fa.failed',
  'session.revoked',
  'session.revoked_others',
  'session.revoked_by_admin',
  'member.invited',
  'member.role_changed',
  'member.deactivated',
  'member.reactivated',
  'member.removed',
  'member.provisioned_jit',
  'account.deletion_scheduled',
  'account.deletion_cancelled',
  'account.settings_updated',
  'billing.trial_started',
  'billing.invoice_paid',
  'pack.installed',
  'pack.upgraded',
  'pack.exported',
  'security.policy_updated',
  'sso.config_updated',
  'sso.config_deleted',
  'sso.domain_added',
  'sso.domain_verified',
  'sso.domain_removed',
  'scim.token_rotated',
  'scim.token_revoked',
  'scim.user_created',
  'scim.user_updated',
  'scim.user_deactivated',
  'scim.user_reactivated',
  'scim.user_deleted',
  'scim.group_created',
  'scim.group_updated',
  'scim.group_deleted',
  'export.board_csv',
  'export.audit_log_csv',
  'api_token.created',
  'api_token.revoked',
  'file.version_deleted',
  'file.lock_broken',
  // Approval column decisions (target = the item; metadata = column, step, round, comment).
  'approval.submitted',
  'approval.resubmitted',
  'approval.approved',
  'approval.rejected',
  'approval.withdrawn',
  'approval.reassigned',
  // Public forms (docs/api/forms.md): target = the form (or the created item for submissions).
  'form.updated',
  'form.token_rotated',
  'form.submitted',
] as const;

export type AuditAction = (typeof AUDIT_ACTIONS)[number];
export type AuditActorType = 'user' | 'token' | 'scim' | 'system';

/** Who did it and from where. An `AuthContext` from a guarded request fits as-is. */
export interface AuditActor {
  accountId?: string | null;
  userId?: string | null;
  actorType?: AuditActorType;
  ip?: string | null;
  userAgent?: string | null;
}

export interface AuditEntryInput {
  action: AuditAction;
  /** Overrides the actor's account (e.g. a failed login fanned out per account). */
  accountId?: string | null;
  targetType?: string;
  targetId?: string | null;
  metadata?: Record<string, unknown>;
}

export interface AuditEntryPayload {
  id: number;
  accountId: string | null;
  actorUserId: string | null;
  actorType: string;
  action: string;
  targetType: string | null;
  targetId: string | null;
  ip: string | null;
  userAgent: string | null;
  requestId: string | null;
  metadata: Record<string, unknown>;
  createdAt: string;
}

export interface AuditQuery {
  actorUserId?: string;
  /** Exact names, or a prefix ending in `*` (`auth.*`). */
  actions?: string[];
  from?: Date;
  to?: Date;
  /** Keyset cursor: return entries with id < cursor. */
  cursor?: number;
  limit?: number;
}

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * The append-only security audit log. `record()` never throws into the
 * caller's flow: a write path should not fail because its audit row could
 * not be written (the failure is logged loudly instead). Pass a transaction
 * as `exec` when the entry must commit atomically with the change.
 */
@Injectable()
export class AuditService implements OnModuleInit {
  private readonly logger = new Logger(AuditService.name);
  private readonly retentionDays: number;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly jobs: JobsService,
    config: ConfigService<Env, true>,
  ) {
    this.retentionDays = config.get('AUDIT_RETENTION_DAYS', { infer: true });
  }

  onModuleInit(): void {
    this.jobs.register('security.audit_retention', async () => void (await this.purgeExpired()), { maxAttempts: 3, backoffMs: 60_000 });
    this.jobs.schedule('security.audit_retention', { dailyAtUtc: '04:50' });
  }

  async record(actor: AuditActor | AuthContext | null, entry: AuditEntryInput, exec: Executor = this.db): Promise<void> {
    const a = (actor ?? {}) as AuditActor;
    try {
      await exec.insert(auditLog).values({
        accountId: entry.accountId !== undefined ? entry.accountId : (a.accountId ?? null),
        actorUserId: a.userId ?? null,
        actorType: a.actorType ?? (a.userId ? 'user' : 'system'),
        action: entry.action,
        targetType: entry.targetType ?? null,
        targetId: entry.targetId ?? null,
        ip: a.ip ?? null,
        userAgent: a.userAgent ? a.userAgent.slice(0, 512) : null,
        requestId: currentRequestId() ?? null,
        metadata: entry.metadata ?? {},
      });
    } catch (err) {
      if (exec !== this.db) throw err; // inside a transaction the caller must see it
      this.logger.error(`Failed to write audit entry ${entry.action}: ${(err as Error).message}`);
    }
  }

  /** Same entry for several accounts (e.g. a failed login of a user who belongs to many). */
  async recordForAccounts(actor: AuditActor | null, accountIds: string[], entry: AuditEntryInput): Promise<void> {
    if (accountIds.length === 0) return this.record(actor, { ...entry, accountId: null });
    for (const accountId of accountIds.slice(0, 20)) await this.record(actor, { ...entry, accountId });
  }

  async list(auth: AuthContext, query: AuditQuery): Promise<{ entries: AuditEntryPayload[]; nextCursor: string | null }> {
    this.assertAdmin(auth);
    const limit = Math.min(Math.max(query.limit ?? 50, 1), 200);
    const rows = await this.db
      .select()
      .from(auditLog)
      .where(and(...this.filters(auth.accountId, query), query.cursor ? lt(auditLog.id, query.cursor) : undefined))
      .orderBy(desc(auditLog.id))
      .limit(limit + 1);
    const page = rows.slice(0, limit);
    return {
      entries: page.map(toPayload),
      nextCursor: rows.length > limit ? String(page[page.length - 1].id) : null,
    };
  }

  /** Streams matching entries (newest first) in pages, for the CSV export. */
  async *iterate(auth: AuthContext, query: AuditQuery, maxRows = 100_000): AsyncGenerator<AuditEntryPayload> {
    this.assertAdmin(auth);
    let cursor = query.cursor;
    let emitted = 0;
    while (emitted < maxRows) {
      const rows = await this.db
        .select()
        .from(auditLog)
        .where(and(...this.filters(auth.accountId, query), cursor ? lt(auditLog.id, cursor) : undefined))
        .orderBy(desc(auditLog.id))
        .limit(1000);
      if (rows.length === 0) return;
      for (const row of rows) {
        yield toPayload(row);
        emitted += 1;
        if (emitted >= maxRows) return;
      }
      cursor = rows[rows.length - 1].id;
    }
  }

  async purgeExpired(now = Date.now()): Promise<number> {
    const deleted = await this.db
      .delete(auditLog)
      .where(lt(auditLog.createdAt, new Date(now - this.retentionDays * DAY_MS)))
      .returning({ id: auditLog.id });
    this.logger.log(`Purged ${deleted.length} audit log entries older than ${this.retentionDays} days`);
    return deleted.length;
  }

  private filters(accountId: string, query: AuditQuery): SQL[] {
    const filters: SQL[] = [eq(auditLog.accountId, accountId)];
    if (query.actorUserId) filters.push(eq(auditLog.actorUserId, query.actorUserId));
    if (query.from) filters.push(gte(auditLog.createdAt, query.from));
    if (query.to) filters.push(lte(auditLog.createdAt, query.to));
    if (query.actions?.length) {
      const exact = query.actions.filter((a) => !a.endsWith('*'));
      const prefixes = query.actions.filter((a) => a.endsWith('*')).map((a) => a.slice(0, -1).replace(/[%_\\]/g, '\\$&'));
      const clauses: SQL[] = [];
      if (exact.length) clauses.push(inArray(auditLog.action, exact));
      for (const p of prefixes) clauses.push(like(auditLog.action, `${p}%`));
      const combined = or(...clauses);
      if (combined) filters.push(combined);
    }
    return filters;
  }

  private assertAdmin(auth: AuthContext): void {
    if (auth.role !== 'admin') throw new ForbiddenException('Only account admins can view the audit log');
  }
}

function toPayload(row: typeof auditLog.$inferSelect): AuditEntryPayload {
  return {
    id: row.id,
    accountId: row.accountId,
    actorUserId: row.actorUserId,
    actorType: row.actorType,
    action: row.action,
    targetType: row.targetType,
    targetId: row.targetId,
    ip: row.ip,
    userAgent: row.userAgent,
    requestId: row.requestId,
    metadata: (row.metadata ?? {}) as Record<string, unknown>,
    createdAt: row.createdAt.toISOString(),
  };
}
