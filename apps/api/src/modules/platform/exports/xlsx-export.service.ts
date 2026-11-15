import { BadRequestException, Inject, Injectable, Logger, NotFoundException, OnModuleInit, PayloadTooLargeException } from '@nestjs/common';
import ExcelJS from 'exceljs';
import { and, asc, count, desc, eq, inArray, isNotNull, lt, or } from 'drizzle-orm';
import type { Readable } from 'node:stream';
import { Database, DRIZZLE } from '../../../db/db.module';
import { itemIsLive } from '../../../db/live';
import { accountMembers, boardExports, boardImports, items, updates, userProfiles } from '../../../db/schema';
import type { AuthContext } from '../../../common/auth-context';
import { BoardAccessService } from '../../access/board-access.service';
import { BoardContextService } from '../../access/board-context.service';
import { BoardsService, type BoardPayload } from '../../boards/boards.service';
import { columnTypes } from '../../columns/registry';
import { applyView, displayValue, visibleColumns, type QueryColumn, type QueryContext, type ViewConfig } from '../../boards/view-query';
import { EventsService } from '../../events/events.service';
import { JobsService } from '../../events/jobs.service';
import { objectKey, STORAGE_DRIVER, type StorageDriver } from '../../files/storage/storage-driver';
import { ViewsService } from '../../views/views.service';
import { memberAuth } from '../member-auth';
import { platformConfig } from '../platform-config';
import { SettingsService } from '../../settings/settings.service';

export const EXPORT_QUEUE = 'exports.run';
export const EXPORT_CLEANUP_QUEUE = 'exports.cleanup';
const EXPORT_TTL_MS = 7 * 86_400_000;
const IMPORT_FILE_TTL_MS = 30 * 86_400_000;
const XLSX_MIME = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

export interface ExportOptions {
  viewId?: string;
  includeUpdates?: boolean;
}

export interface ExportStatus {
  id: string;
  boardId: string;
  viewId: string | null;
  format: string;
  includeUpdates: boolean;
  status: string;
  fileName: string | null;
  sizeBytes: number | null;
  itemCount: number | null;
  failureReason: string | null;
  downloadUrl: string | null;
  createdAt: string;
  completedAt: string | null;
  expiresAt: string | null;
}

/**
 * Board → Excel, in the same layout as a monday.com export so the file can
 * be re-imported (and reads naturally): board name, then per group a title
 * row, a header row, item rows, and after each parent its subitem block
 * (`Subitems | Name | …` header, rows shifted one column right). A saved
 * view's filters, sort, hidden columns and column order apply, as in the
 * CSV export. Optionally a second "Updates" sheet lists every update.
 *
 * Small boards download directly; larger ones go through the `exports.run`
 * job and land in the storage driver (kept 7 days).
 */
@Injectable()
export class XlsxExportService implements OnModuleInit {
  private readonly logger = new Logger('Exports');

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    @Inject(STORAGE_DRIVER) private readonly storage: StorageDriver,
    private readonly boards: BoardsService,
    private readonly views: ViewsService,
    private readonly ctx: BoardContextService,
    private readonly boardAccess: BoardAccessService,
    private readonly events: EventsService,
    private readonly jobs: JobsService,
    private readonly settings: SettingsService,
  ) {}

  onModuleInit(): void {
    this.jobs.register<{ exportId: string }>(EXPORT_QUEUE, ({ exportId }) => this.run(exportId), { maxAttempts: 3, backoffMs: 10_000 });
    this.jobs.register(EXPORT_CLEANUP_QUEUE, () => this.cleanup());
    this.jobs.schedule(EXPORT_CLEANUP_QUEUE, { dailyAtUtc: '04:40' });
  }

  /** Synchronous export for boards up to EXPORT_SYNC_MAX_ITEMS items. */
  async exportNow(auth: AuthContext, boardId: string, options: ExportOptions): Promise<{ fileName: string; buffer: Buffer }> {
    await this.ctx.visibleBoard(auth, boardId);
    const [{ n }] = await this.db.select({ n: count() }).from(items).where(and(eq(items.boardId, boardId), itemIsLive()));
    const max = platformConfig().EXPORT_SYNC_MAX_ITEMS;
    if (Number(n) > max) {
      throw new PayloadTooLargeException({
        statusCode: 413,
        message: `Boards with more than ${max} items export in the background: POST /v1/boards/${boardId}/exports`,
        code: 'export_too_large',
      });
    }
    const { fileName, buffer } = await this.build(auth, boardId, options);
    return { fileName, buffer };
  }

  async request(auth: AuthContext, boardId: string, options: ExportOptions & { format?: string }): Promise<ExportStatus> {
    await this.ctx.visibleBoard(auth, boardId);
    if (options.format && options.format !== 'xlsx') throw new BadRequestException('Only xlsx exports run as jobs; CSV is GET /boards/:id/export.csv');
    if (options.viewId) await this.views.configFor(boardId, options.viewId);
    const row = await this.events.transaction(async (tx) => {
      const [created] = await tx
        .insert(boardExports)
        .values({ accountId: auth.accountId, userId: auth.userId, boardId, viewId: options.viewId ?? null, includeUpdates: options.includeUpdates ?? false })
        .returning();
      await this.events.record(tx, auth, { type: 'account.export_requested', payload: { exportId: created.id, boardId, format: 'xlsx' } });
      await this.jobs.enqueue(tx, EXPORT_QUEUE, { exportId: created.id }, { dedupeKey: `export:${created.id}` });
      return created;
    });
    return present(row);
  }

  async get(auth: AuthContext, exportId: string): Promise<ExportStatus> {
    return present(await this.owned(auth, exportId));
  }

  async list(auth: AuthContext, boardId?: string): Promise<ExportStatus[]> {
    const rows = await this.db
      .select()
      .from(boardExports)
      .where(and(eq(boardExports.accountId, auth.accountId), eq(boardExports.userId, auth.userId), boardId ? eq(boardExports.boardId, boardId) : undefined))
      .orderBy(desc(boardExports.createdAt))
      .limit(50);
    return rows.map(present);
  }

  /** The produced file: a presigned redirect (S3) or a byte stream. Creator only, while it can still see the board. */
  async download(auth: AuthContext, exportId: string): Promise<{ kind: 'redirect'; url: string } | { kind: 'stream'; stream: Readable; fileName: string }> {
    const row = await this.owned(auth, exportId);
    if (row.status !== 'completed' || !row.storageKey) throw new BadRequestException(`This export is ${row.status}`);
    await this.ctx.visibleBoard(auth, row.boardId, { includeInactive: true });
    const fileName = row.fileName ?? 'export.xlsx';
    const url = await this.storage.presignDownload(row.storageKey, {
      contentType: XLSX_MIME,
      contentDisposition: `attachment; filename="${fileName}"`,
      cacheControl: 'private, no-store',
    });
    if (url) return { kind: 'redirect', url };
    const stream = await this.storage.read(row.storageKey);
    if (!stream) throw new NotFoundException('The export file has expired');
    return { kind: 'stream', stream, fileName };
  }

  /** Job handler. */
  async run(exportId: string): Promise<void> {
    const [row] = await this.db.select().from(boardExports).where(eq(boardExports.id, exportId)).limit(1);
    if (!row || row.status === 'completed') return;
    await this.db.update(boardExports).set({ status: 'running' }).where(eq(boardExports.id, exportId));
    const auth = await memberAuth(this.db, row.accountId, row.userId);
    try {
      if (!auth) throw new Error('The person who requested this export is no longer an active member');
      const { fileName, buffer, itemCount } = await this.build(auth, row.boardId, { viewId: row.viewId ?? undefined, includeUpdates: row.includeUpdates });
      const key = objectKey('exports', row.accountId, row.id, fileName);
      await this.storage.put(key, buffer, { contentType: XLSX_MIME });
      await this.db
        .update(boardExports)
        .set({
          status: 'completed',
          fileName,
          storageKey: key,
          sizeBytes: buffer.length,
          itemCount,
          completedAt: new Date(),
          expiresAt: new Date(Date.now() + EXPORT_TTL_MS),
        })
        .where(eq(boardExports.id, exportId));
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      await this.db
        .update(boardExports)
        .set({ status: 'failed', failureReason: message.slice(0, 1000), completedAt: new Date() })
        .where(eq(boardExports.id, exportId));
      if (!(err instanceof NotFoundException) && auth) throw err; // let the queue retry transient failures
    }
  }

  /** Daily: removes expired export files and import uploads older than 30 days. */
  async cleanup(): Promise<void> {
    const now = new Date();
    const expired = await this.db
      .select({ id: boardExports.id, key: boardExports.storageKey })
      .from(boardExports)
      .where(or(lt(boardExports.expiresAt, now), lt(boardExports.createdAt, new Date(now.getTime() - 30 * 86_400_000))))
      .limit(1000);
    for (const e of expired) if (e.key) await this.storage.delete(e.key).catch(() => undefined);
    if (expired.length) await this.db.delete(boardExports).where(inArray(boardExports.id, expired.map((e) => e.id)));

    const oldImports = await this.db
      .select({ id: boardImports.id, key: boardImports.storageKey })
      .from(boardImports)
      .where(and(lt(boardImports.createdAt, new Date(now.getTime() - IMPORT_FILE_TTL_MS)), isNotNull(boardImports.storageKey)))
      .limit(1000);
    for (const i of oldImports) await this.storage.delete(i.key).catch(() => undefined);
    if (oldImports.length) {
      await this.db
        .update(boardImports)
        .set({ preview: {} })
        .where(inArray(boardImports.id, oldImports.map((i) => i.id)));
    }
    this.logger.log(`Cleanup removed ${expired.length} exports and ${oldImports.length} import uploads`);
  }

  // ------------------------------------------------------------------- build

  async build(auth: AuthContext, boardId: string, options: ExportOptions): Promise<{ fileName: string; buffer: Buffer; itemCount: number }> {
    const board = await this.boards.getBoard(auth, boardId);
    const config: ViewConfig = options.viewId ? await this.views.configFor(boardId, options.viewId) : {};
    const [memberNames, teamNames, redactor] = await Promise.all([
      this.memberNames(auth.accountId, board),
      this.boards.teamNames(auth),
      this.boardAccess.redactorFor(auth, [boardId]),
    ]);
    // Column permissions: hidden columns (and their cells) never reach the file.
    const hidden = redactor.hidden(boardId);
    const ctx: QueryContext = {
      userId: auth.userId,
      now: new Date(),
      ...(await this.settings.presetOptionsFor(auth.accountId, auth.userId)),
      memberNames: { ...teamNames, ...memberNames }, teamIds: board.me.teamIds };
    const columns: QueryColumn[] = board.columns.filter((c) => !hidden.has(c.id)).map((c) => ({ id: c.id, type: c.type, title: c.title, settings: c.settings, position: c.position, scope: c.scope }));
    const itemColumns = visibleColumns(columns, config, 'items');
    const subColumns = visibleColumns(columns, config, 'subitems');
    const groups = applyView(
      board.groups.map((g) => ({
        id: g.id,
        title: g.title,
        position: g.position,
        items: g.items.map((i) => ({ ...i, groupId: g.id })),
      })),
      config,
      columns,
      ctx,
    );
    const subitemsByParent = new Map(board.groups.flatMap((g) => g.items).map((i) => [i.id, i.subitems]));

    const workbook = new ExcelJS.Workbook();
    workbook.creator = 'Dayflow';
    workbook.created = new Date();
    const sheet = workbook.addWorksheet(sheetName(board.name));
    sheet.addRow([board.name]).font = { bold: true, size: 14 };
    sheet.addRow([]);
    let itemCount = 0;
    const exportedItemIds: string[] = [];

    for (const group of groups) {
      sheet.addRow([group.title]).font = { bold: true, size: 12 };
      const header = sheet.addRow(['Name', ...itemColumns.map((c) => c.title)]);
      header.font = { bold: true };
      header.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FFEFF1F5' } };
      for (const item of group.items) {
        applyFormats(sheet.addRow([item.name, ...itemColumns.map((c) => cellFor(c, item, ctx))]), 2, itemColumns, item);
        itemCount += 1;
        exportedItemIds.push(item.id);
        const subs = subitemsByParent.get(item.id) ?? [];
        if (subs.length) {
          const subHeader = sheet.addRow(['Subitems', 'Name', ...subColumns.map((c) => c.title)]);
          subHeader.font = { italic: true, bold: true };
          for (const sub of subs) {
            applyFormats(sheet.addRow(['', sub.name, ...subColumns.map((c) => cellFor(c, sub, ctx))]), 3, subColumns, sub);
            itemCount += 1;
            exportedItemIds.push(sub.id);
          }
        }
      }
      sheet.addRow([]);
    }
    sheet.getColumn(1).width = 40;
    for (let i = 2; i <= itemColumns.length + 2; i++) sheet.getColumn(i).width = 20;

    if (options.includeUpdates) await this.addUpdatesSheet(workbook, boardId, exportedItemIds, board);

    const buffer = Buffer.from(await workbook.xlsx.writeBuffer());
    const safe = board.name.replace(/[^\w\d-]+/g, '_').slice(0, 60) || 'board';
    return { fileName: `${safe}.xlsx`, buffer, itemCount };
  }

  private async addUpdatesSheet(workbook: ExcelJS.Workbook, boardId: string, itemIds: string[], board: BoardPayload): Promise<void> {
    const sheet = workbook.addWorksheet('Updates');
    const header = sheet.addRow(['Item', 'Author', 'Created at', 'Reply to', 'Update']);
    header.font = { bold: true };
    const names = new Map<string, string>();
    for (const g of board.groups) for (const i of g.items) {
      names.set(i.id, i.name);
      for (const s of i.subitems) names.set(s.id, s.name);
    }
    const allowed = new Set(itemIds);
    const rows = await this.db
      .select({ update: updates, author: userProfiles.fullName })
      .from(updates)
      .leftJoin(userProfiles, eq(userProfiles.userId, updates.authorUserId))
      .where(eq(updates.boardId, boardId))
      .orderBy(asc(updates.createdAt));
    for (const { update, author } of rows) {
      // Board discussion (no item) is always included; item updates only for exported items.
      if (update.itemId && !allowed.has(update.itemId)) continue;
      sheet.addRow([
        update.itemId ? (names.get(update.itemId) ?? '') : '(board discussion)',
        author ?? '',
        update.createdAt.toISOString(),
        update.parentId ?? '',
        update.bodyText,
      ]);
    }
    sheet.getColumn(1).width = 40;
    sheet.getColumn(5).width = 80;
  }

  private async memberNames(accountId: string, board: BoardPayload): Promise<Record<string, string>> {
    const rows = await this.db
      .select({ userId: accountMembers.userId, fullName: userProfiles.fullName })
      .from(accountMembers)
      .innerJoin(userProfiles, eq(userProfiles.userId, accountMembers.userId))
      .where(eq(accountMembers.accountId, accountId));
    const out: Record<string, string> = Object.fromEntries(board.members.map((m) => [m.userId, m.fullName]));
    for (const r of rows) out[r.userId] = r.fullName;
    return out;
  }

  private async owned(auth: AuthContext, exportId: string) {
    const [row] = await this.db
      .select()
      .from(boardExports)
      .where(and(eq(boardExports.id, exportId), eq(boardExports.accountId, auth.accountId), eq(boardExports.userId, auth.userId)))
      .limit(1);
    if (!row) throw new NotFoundException('Export not found');
    return row;
  }
}

/** Numbers stay numeric; everything else uses the shared display formatting. */
function cellFor(column: QueryColumn, item: Parameters<typeof displayValue>[1], ctx: QueryContext): string | number {
  const value = item.values[column.id] as Record<string, unknown> | null | undefined;
  const native = columnTypes.find(column.type)?.exportNumber?.(value ?? null);
  return typeof native === 'number' ? native : displayValue(column, item, ctx);
}

/** Number formats of native-number cells (e.g. currency: `#,##0.00 "ETB"`); `first` is the 1-based cell of columns[0]. */
function applyFormats(row: ExcelJS.Row, first: number, columns: QueryColumn[], item: Parameters<typeof displayValue>[1]): void {
  columns.forEach((column, i) => {
    const format = columnTypes.find(column.type)?.exportFormat?.((item.values[column.id] ?? null) as Record<string, unknown> | null, column);
    if (format) row.getCell(first + i).numFmt = format;
  });
}

function sheetName(name: string): string {
  return name.replace(/[\\/?*[\]:]/g, ' ').slice(0, 31).trim() || 'Board';
}

function present(row: typeof boardExports.$inferSelect): ExportStatus {
  return {
    id: row.id,
    boardId: row.boardId,
    viewId: row.viewId,
    format: row.format,
    includeUpdates: row.includeUpdates,
    status: row.status,
    fileName: row.fileName,
    sizeBytes: row.sizeBytes,
    itemCount: row.itemCount,
    failureReason: row.failureReason,
    downloadUrl: row.status === 'completed' ? `/v1/exports/${row.id}/download` : null,
    createdAt: row.createdAt.toISOString(),
    completedAt: row.completedAt?.toISOString() ?? null,
    expiresAt: row.expiresAt?.toISOString() ?? null,
  };
}
