import { createHash, randomBytes } from 'node:crypto';
import { BadRequestException, Inject, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, asc, eq, sql } from 'drizzle-orm';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { Database, DRIZZLE } from '../../db/db.module';
import { boardIsLive } from '../../db/live';
import { boardForms, boards, boardViews, columns, groups } from '../../db/schema';
import { runAsAccount, withRlsBypass } from '../../db/tenant-scope';
import { BoardContextService } from '../access/board-context.service';
import { ItemWritesService } from '../boards/item-writes.service';
import { FilesService } from '../files/files.service';
import { AuditService } from '../security/audit.service';
import { SettingsService } from '../settings/settings.service';
import {
  acceptingSubmissions,
  checkTiming,
  configFromRow,
  DEFAULT_FORM_CONFIG,
  FORM_LIMIT,
  honeypotTripped,
  invalidForm,
  IP_LIMIT,
  issueTimingToken,
  NAME_FIELD,
  parseFormPatch,
  parseSubmission,
  questionableColumns,
  validateQuestions,
  type FormColumn,
  type FormConfig,
  type RawAnswer,
  type TimingVerdict,
} from './forms.logic';
import { takeBucketToken, takeFormToken } from './rate-buckets';

type FormRow = typeof boardForms.$inferSelect;

export interface FormPayload extends FormConfig {
  id: string;
  viewId: string;
  boardId: string;
  token: string;
  url: string;
  isOpen: boolean;
  closesAt: string | null;
  requireSignIn: boolean;
  submissionCount: number;
  lastSubmittedAt: string | null;
  acceptingSubmissions: boolean;
  /** Board columns that can be questions (files only when uploads are allowed). */
  questionableColumnIds: string[];
  createdAt: string;
  updatedAt: string;
}

/** Everything a public page needs, loaded under the form's account. */
export interface PublicForm {
  row: FormRow;
  config: FormConfig;
  title: string;
  columns: FormColumn[];
  firstGroupId: string | null;
  groupIds: string[];
  orgName: string;
  brand: { name: string; logoUrl: string | null; primaryColor: string | null };
  defaultLanguage: string;
}

export type SubmitResult =
  | { kind: 'ok'; itemId: string | null }
  | { kind: 'closed' }
  | { kind: 'sign_in_required' }
  | { kind: 'timing'; verdict: Exclude<TimingVerdict, 'ok'> }
  | { kind: 'invalid'; errors: Record<string, string> }
  | { kind: 'rate_limited'; retryAfter: number }
  | { kind: 'failed'; message: string };

export interface UploadedFile {
  fieldname: string;
  originalname: string;
  mimetype: string;
  size: number;
  buffer: Buffer;
}

const TOKEN_SHAPE = /^[A-Za-z0-9_-]{43}$/;

function newToken(): string {
  return randomBytes(32).toString('base64url');
}

/**
 * Public forms: the builder endpoints (per `form` view), the share token,
 * and the unauthenticated submission path. A submission creates the item
 * through `ItemWritesService.createItemAsSystem` — the normal write path,
 * with `via: {formId}` — so validation, activity, realtime, automations and
 * webhooks behave exactly as for any other new item.
 */
@Injectable()
export class FormsService {
  private readonly logger = new Logger(FormsService.name);
  private readonly timingSecret: string;
  private readonly publicBaseUrl: string | undefined;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly ctx: BoardContextService,
    private readonly itemWrites: ItemWritesService,
    private readonly files: FilesService,
    private readonly audit: AuditService,
    private readonly settings: SettingsService,
    config: ConfigService<Env, true>,
  ) {
    this.timingSecret = `form-timing:${config.get('JWT_SECRET', { infer: true })}`;
    this.publicBaseUrl = config.get('PUBLIC_BASE_URL', { infer: true });
  }

  // ------------------------------------------------------------ builder

  async get(auth: AuthContext, viewId: string, origin: string): Promise<FormPayload> {
    const view = await this.formView(auth, viewId);
    await this.ctx.visibleBoard(auth, view.boardId);
    const row = await this.ensureRow(auth, view);
    return this.present(row, await this.boardColumns(view.boardId), origin);
  }

  async update(auth: AuthContext, viewId: string, body: unknown, origin: string): Promise<FormPayload> {
    const view = await this.formView(auth, viewId);
    await this.ctx.writableBoard(auth, view.boardId);
    const patch = parseFormPatch(body);
    const row = await this.ensureRow(auth, view);
    const before = configFromRow(row.config);
    const cols = await this.boardColumns(view.boardId);
    const next: FormConfig = { ...before };
    for (const key of ['title', 'description', 'groupId', 'thankYouMessage', 'showLogo', 'allowFiles', 'maxUploadMb'] as const) {
      if (patch[key] !== undefined) (next as unknown as Record<string, unknown>)[key] = patch[key];
    }
    if (patch.questions !== undefined) next.questions = patch.questions;
    if (patch.questions !== undefined || patch.allowFiles !== undefined) {
      next.questions = validateQuestions(next.questions, cols, next.allowFiles);
    }
    if (next.groupId) {
      const [group] = await this.db
        .select({ id: groups.id })
        .from(groups)
        .where(and(eq(groups.id, next.groupId), eq(groups.boardId, view.boardId)))
        .limit(1);
      if (!group) throw invalidForm('groupId is not a group of this board', 'groupId');
    }
    const set: Partial<typeof boardForms.$inferInsert> = { config: next, updatedAt: new Date() };
    if (patch.isOpen !== undefined) set.isOpen = patch.isOpen;
    if (patch.closesAt !== undefined) set.closesAt = patch.closesAt ? new Date(patch.closesAt) : null;
    if (patch.requireSignIn !== undefined) set.requireSignIn = patch.requireSignIn;
    const [updated] = await this.db.update(boardForms).set(set).where(eq(boardForms.id, row.id)).returning();
    await this.audit.record(auth, {
      action: 'form.updated',
      targetType: 'form',
      targetId: row.id,
      metadata: { viewId, boardId: view.boardId, keys: Object.keys(patch) },
    });
    return this.present(updated, cols, origin);
  }

  async rotateToken(auth: AuthContext, viewId: string, origin: string): Promise<FormPayload> {
    const view = await this.formView(auth, viewId);
    await this.ctx.writableBoard(auth, view.boardId);
    const row = await this.ensureRow(auth, view);
    const [updated] = await this.db
      .update(boardForms)
      .set({ token: newToken(), updatedAt: new Date() })
      .where(eq(boardForms.id, row.id))
      .returning();
    await this.audit.record(auth, { action: 'form.token_rotated', targetType: 'form', targetId: row.id, metadata: { viewId, boardId: view.boardId } });
    return this.present(updated, await this.boardColumns(view.boardId), origin);
  }

  // ------------------------------------------------------------- public

  /**
   * Resolves a share token to its form, board and branding. The token
   * lookup is the only cross-account read (named RLS bypass); everything else
   * runs as the form's account. Null when the token is unknown, the board is
   * archived/deleted or the organisation turned forms off.
   */
  async loadPublic(token: string): Promise<PublicForm | null> {
    if (!TOKEN_SHAPE.test(token)) return null;
    const [hit] = await withRlsBypass('forms.public-token', () =>
      this.db.select({ id: boardForms.id, accountId: boardForms.accountId }).from(boardForms).where(eq(boardForms.token, token)).limit(1),
    );
    if (!hit) return null;
    return runAsAccount(hit.accountId, async () => {
      if (!(await this.settings.isEnabled(hit.accountId, 'forms'))) return null;
      const [found] = await this.db
        .select({ form: boardForms, viewName: boardViews.name, boardName: boards.name })
        .from(boardForms)
        .innerJoin(boards, eq(boards.id, boardForms.boardId))
        .innerJoin(boardViews, eq(boardViews.id, boardForms.viewId))
        .where(and(eq(boardForms.id, hit.id), boardIsLive()))
        .limit(1);
      if (!found) return null;
      const [cols, groupRows, brand, stored] = await Promise.all([
        this.boardColumns(found.form.boardId),
        this.db.select({ id: groups.id }).from(groups).where(eq(groups.boardId, found.form.boardId)).orderBy(asc(groups.position)),
        this.settings.brandFor(hit.accountId),
        this.settings.stored(hit.accountId),
      ]);
      const config = configFromRow(found.form.config);
      return {
        row: found.form,
        config,
        title: config.title ?? found.viewName,
        columns: questionableColumns(cols, config.allowFiles),
        firstGroupId: groupRows[0]?.id ?? null,
        groupIds: groupRows.map((g) => g.id),
        orgName: brand?.name ?? '',
        brand: {
          name: brand?.name ?? '',
          logoUrl: config.showLogo ? (brand?.logoUrl ?? null) : null,
          primaryColor: brand?.primaryColor ?? null,
        },
        defaultLanguage: stored.stored.locale.defaultLanguage ?? 'en',
      };
    });
  }

  timingToken(form: PublicForm): string {
    return issueTimingToken(this.timingSecret, form.row.id);
  }

  /**
   * One submission. Order: open? → sign-in → honeypot (silently "accepted")
   * → time-to-submit → per-IP and per-form rate limits → answers → item.
   */
  async submit(
    form: PublicForm,
    answers: Record<string, RawAnswer>,
    uploads: UploadedFile[],
    meta: { ip: string | null; userAgent: string | null; user?: AuthContext },
  ): Promise<SubmitResult> {
    const { row, config } = form;
    if (!acceptingSubmissions(row)) return { kind: 'closed' };
    if (row.requireSignIn && (!meta.user || meta.user.accountId !== row.accountId)) return { kind: 'sign_in_required' };
    if (honeypotTripped(answers)) {
      this.logger.warn(`form ${row.id}: honeypot tripped, submission dropped`);
      return { kind: 'ok', itemId: null };
    }
    const timing = checkTiming(this.timingSecret, row.id, answers._t);
    if (timing !== 'ok') return { kind: 'timing', verdict: timing };

    return runAsAccount(row.accountId, async () => {
      const ipKey = `form-ip:${row.id}:${createHash('sha256').update(meta.ip ?? 'unknown').digest('hex').slice(0, 32)}`;
      const perIp = await takeBucketToken(this.db, ipKey, IP_LIMIT);
      if (!perIp.allowed) return { kind: 'rate_limited', retryAfter: perIp.retryAfter };
      const perForm = await takeFormToken(this.db, row.id, FORM_LIMIT);
      if (!perForm.allowed) return { kind: 'rate_limited', retryAfter: perForm.retryAfter };

      // Geo questions post `<id>__lat` / `<id>__lng`.
      const merged: Record<string, RawAnswer> = { ...answers };
      for (const column of form.columns) {
        if (column.type !== 'geo') continue;
        const lat = answers[`${column.id}__lat`];
        const lng = answers[`${column.id}__lng`];
        if (merged[column.id] === undefined && (lat !== undefined || lng !== undefined)) {
          merged[column.id] = { lat: firstString(lat), lng: firstString(lng) };
        }
      }
      const uploadCounts: Record<string, number> = {};
      for (const f of uploads) uploadCounts[f.fieldname] = (uploadCounts[f.fieldname] ?? 0) + 1;
      const parsed = parseSubmission(config, form.columns, merged, uploadCounts);
      const maxBytes = config.maxUploadMb * 1024 * 1024;
      for (const field of parsed.fileFields) {
        if (uploads.some((f) => f.fieldname === field && f.size > maxBytes)) parsed.errors[field] = `max:${config.maxUploadMb}`;
        if (!row.createdByUserId) parsed.errors[field] = 'Uploads are not available for this form';
      }
      if (Object.keys(parsed.errors).length) return { kind: 'invalid', errors: parsed.errors };

      const groupId = config.groupId && form.groupIds.includes(config.groupId) ? config.groupId : form.firstGroupId;
      if (!groupId) return { kind: 'failed', message: 'board has no group' };
      const via = { formId: row.id };
      const userId = row.requireSignIn ? meta.user!.userId : null;
      let itemId: string;
      try {
        const item = await this.itemWrites.createItemAsSystem({ accountId: row.accountId, via, userId, clientId: `form:${row.id}` }, row.boardId, {
          groupId,
          name: parsed.name ?? `${form.title} #${row.submissionCount + 1}`,
          values: parsed.values,
        });
        itemId = item.id;
      } catch (err) {
        if (err instanceof BadRequestException) return { kind: 'failed', message: err.message };
        throw err;
      }

      for (const field of parsed.fileFields) {
        const owner = {
          userId: row.createdByUserId!,
          accountId: row.accountId,
          role: 'member',
          actorType: 'system',
          clientId: `form:${row.id}`,
          via,
        } as AuthContext & { via: typeof via };
        for (const file of uploads.filter((f) => f.fieldname === field)) {
          await this.files.uploadAsSystem(owner, file, { boardId: row.boardId, itemId, columnId: field });
        }
      }

      await this.db
        .update(boardForms)
        .set({ submissionCount: sql`${boardForms.submissionCount} + 1`, lastSubmittedAt: new Date() })
        .where(eq(boardForms.id, row.id));
      await this.audit.record(
        {
          accountId: row.accountId,
          userId,
          actorType: userId ? 'user' : 'system',
          ip: meta.ip,
          userAgent: meta.userAgent,
        },
        { action: 'form.submitted', targetType: 'item', targetId: itemId, metadata: { formId: row.id, viewId: row.viewId, boardId: row.boardId } },
      );
      return { kind: 'ok', itemId };
    });
  }

  /** The public definition JSON clients render (no internal ids beyond column ids). */
  publicDefinition(form: PublicForm) {
    const byId = new Map(form.columns.map((c) => [c.id, c]));
    return {
      title: form.title,
      description: form.config.description,
      organisation: form.brand,
      defaultLanguage: form.defaultLanguage,
      acceptingSubmissions: acceptingSubmissions(form.row),
      requireSignIn: form.row.requireSignIn,
      allowFiles: form.config.allowFiles,
      maxUploadMb: form.config.maxUploadMb,
      thankYouMessage: form.config.thankYouMessage,
      timingToken: this.timingToken(form),
      questions: form.config.questions
        .filter((q) => q.field === NAME_FIELD || byId.has(q.field))
        .map((q) => {
          const column = byId.get(q.field);
          const settings = (column?.settings ?? {}) as Record<string, unknown>;
          return {
            field: q.field,
            type: column?.type ?? 'text',
            label: q.label ?? column?.title ?? 'Name',
            help: q.help,
            required: q.required,
            ...(Array.isArray(settings.labels) ? { options: (settings.labels as Array<{ id: string; label: string }>).map((l) => ({ id: l.id, label: l.label })) } : {}),
            ...(Array.isArray(settings.options) ? { options: (settings.options as Array<{ id: string; label: string }>).map((o) => ({ id: o.id, label: o.label })) } : {}),
            ...(column?.type === 'rating' ? { max: typeof settings.max === 'number' ? settings.max : 5 } : {}),
          };
        }),
    };
  }

  // ------------------------------------------------------------ helpers

  formUrl(token: string, origin: string): string {
    return `${this.publicBaseUrl ?? origin}/f/${token}`;
  }

  private async formView(auth: AuthContext, viewId: string) {
    const [row] = await this.db
      .select({ id: boardViews.id, boardId: boardViews.boardId, type: boardViews.type })
      .from(boardViews)
      .innerJoin(boards, eq(boardViews.boardId, boards.id))
      .where(and(eq(boardViews.id, viewId), eq(boards.accountId, auth.accountId), boardIsLive()))
      .limit(1);
    if (!row) throw new NotFoundException('View not found');
    if (row.type !== 'form') throw invalidForm('This view is not a form view');
    return row;
  }

  /** The view's form row, created with defaults (and a fresh token) on first use. */
  private async ensureRow(auth: AuthContext, view: { id: string; boardId: string }): Promise<FormRow> {
    const [existing] = await this.db.select().from(boardForms).where(eq(boardForms.viewId, view.id)).limit(1);
    if (existing) return existing;
    const [created] = await this.db
      .insert(boardForms)
      .values({
        accountId: auth.accountId,
        boardId: view.boardId,
        viewId: view.id,
        token: newToken(),
        config: DEFAULT_FORM_CONFIG,
        createdByUserId: auth.userId,
      })
      .onConflictDoNothing({ target: boardForms.viewId })
      .returning();
    if (created) return created;
    const [raced] = await this.db.select().from(boardForms).where(eq(boardForms.viewId, view.id)).limit(1);
    return raced;
  }

  private async boardColumns(boardId: string): Promise<FormColumn[]> {
    const rows = await this.db
      .select({ id: columns.id, type: columns.type, title: columns.title, settings: columns.settings, scope: columns.scope })
      .from(columns)
      .where(eq(columns.boardId, boardId))
      .orderBy(asc(columns.position));
    return rows;
  }

  private present(row: FormRow, cols: FormColumn[], origin: string): FormPayload {
    const config = configFromRow(row.config);
    return {
      id: row.id,
      viewId: row.viewId,
      boardId: row.boardId,
      token: row.token,
      url: this.formUrl(row.token, origin),
      ...config,
      isOpen: row.isOpen,
      closesAt: row.closesAt?.toISOString() ?? null,
      requireSignIn: row.requireSignIn,
      submissionCount: row.submissionCount,
      lastSubmittedAt: row.lastSubmittedAt?.toISOString() ?? null,
      acceptingSubmissions: acceptingSubmissions(row),
      questionableColumnIds: questionableColumns(cols, config.allowFiles).map((c) => c.id),
      createdAt: row.createdAt.toISOString(),
      updatedAt: row.updatedAt.toISOString(),
    };
  }
}

function firstString(v: RawAnswer): string {
  if (Array.isArray(v)) return v[0] ?? '';
  return typeof v === 'string' || typeof v === 'number' ? String(v) : '';
}
