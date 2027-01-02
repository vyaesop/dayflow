import {
  BadRequestException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
  PayloadTooLargeException,
} from '@nestjs/common';
import { and, asc, desc, eq, sql } from 'drizzle-orm';
import { randomUUID } from 'node:crypto';
import { extname } from 'node:path';
import type { Readable } from 'node:stream';
import { Database, DRIZZLE, type Executor } from '../../../db/db.module';
import {
  accountMembers,
  activityLog,
  boardImports,
  boardMembers,
  boards,
  boardViews,
  columns,
  groups,
  items,
  userProfiles,
  users,
  workspaces,
} from '../../../db/schema';
import type { AuthContext } from '../../../common/auth-context';
import { PlanLimitsService } from '../../billing/plan-limits.service';
import { BoardContextService } from '../../access/board-context.service';
import { normalizeColumnSettings, ratingMax, type ColumnSettings } from '../../boards/column-values';
import { presentColumn } from '../../boards/presenters';
import { ItemWritesService } from '../../boards/item-writes.service';
import { EventsService } from '../../events/events.service';
import { JobsService } from '../../events/jobs.service';
import { objectKey, STORAGE_DRIVER, type StorageDriver } from '../../files/storage/storage-driver';
import { memberAuth } from '../member-auth';
import { platformConfig } from '../platform-config';
import { coerceCell, labelsFor, normalizeKey, slug, type Member } from './coerce';
import { isJiraHeaders, jiraMapping } from './jira';
import {
  cellValue,
  lastNonEmpty,
  previewColumns,
  suggestGenericMapping,
  validateMapping,
  type ColumnMapping,
  type ImportMapping,
  type ImportPreview,
  type ImportSource,
} from './mapping';
import { firstRows, sampleStructure, structureOf, type FileFormat } from './source';
import { looksLikeMonday, type SourceRecord } from './structure';

export const IMPORT_QUEUE = 'imports.run';
const BATCH_SIZE = 500;
const MAX_STORED_ERRORS = 500;
const PREVIEW_RECORDS = 200;
const GROUP_COLORS = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo'];
const LIST_TYPES = new Set(['tags', 'dropdown', 'people']);

type ImportRow = typeof boardImports.$inferSelect;
type CellWrite = { columnId: string; value: Record<string, unknown>; title: string };

export interface RowError {
  row: number;
  column?: string;
  message: string;
}

export interface ImportStatus {
  id: string;
  source: ImportSource;
  fileName: string;
  sizeBytes: number;
  status: string;
  boardId: string | null;
  progress: {
    totalRows: number | null;
    processedRows: number;
    createdItems: number;
    createdSubitems: number;
    errorCount: number;
    percent: number | null;
  };
  errors: RowError[];
  failureReason: string | null;
  preview?: ImportPreview;
  mapping?: unknown;
  createdAt: string;
  startedAt: string | null;
  completedAt: string | null;
}

/** A resolved target column for one source column. */
interface ColumnPlan {
  mapping: ColumnMapping;
  columnId: string;
  title: string;
  type: string;
  labels: Map<string, string>;
  options: Map<string, string>;
  ratingMax: number;
}

/**
 * CSV / Excel / Jira / monday.com imports:
 *
 * 1. `upload` stores the file through the storage driver and returns a
 *    preview (headers, samples, suggested types and mapping).
 * 2. `start` validates the confirmed mapping and enqueues `imports.run`.
 * 3. The job streams the file three times — scan (row count, label values,
 *    parent keys), items, subitems — inserting in batches of 500 and
 *    publishing progress on the import row (poll `GET /imports/:id`) and as
 *    `board.updated` realtime events on the target board.
 *
 * Imports do not emit per-item `item.created` events (or webhooks): one
 * `board.updated` per batch tells open boards to refetch.
 */
@Injectable()
export class ImportsService implements OnModuleInit {
  private readonly logger = new Logger('Imports');

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    @Inject(STORAGE_DRIVER) private readonly storage: StorageDriver,
    private readonly ctx: BoardContextService,
    private readonly events: EventsService,
    private readonly jobs: JobsService,
    private readonly itemWrites: ItemWritesService,
    private readonly limits: PlanLimitsService,
  ) {}

  onModuleInit(): void {
    // One attempt: a partial import is not safely retryable (it would duplicate rows).
    this.jobs.register<{ importId: string }>(IMPORT_QUEUE, ({ importId }) => this.run(importId), { maxAttempts: 1 });
  }

  // ------------------------------------------------------------------ upload

  async upload(
    auth: AuthContext,
    file: { originalname: string; size: number; buffer: Buffer; mimetype?: string } | undefined,
    hint?: string,
  ): Promise<ImportStatus> {
    this.ctx.assertEditorRole(auth);
    if (!file?.buffer) throw new BadRequestException('Attach the file as multipart field "file"');
    const cfg = platformConfig();
    if (file.size > cfg.IMPORT_MAX_BYTES) {
      throw new PayloadTooLargeException(`Import files are limited to ${Math.round(cfg.IMPORT_MAX_BYTES / 1024 / 1024)} MB`);
    }
    const ext = extname(file.originalname).toLowerCase();
    let format: FileFormat;
    if (ext === '.xlsx') format = 'xlsx';
    else if (['.csv', '.tsv', '.txt'].includes(ext)) format = 'csv';
    else if (ext === '.xls') throw new BadRequestException('Legacy .xls files are not supported; save the sheet as .xlsx');
    else throw new BadRequestException('Upload a .csv or .xlsx file');
    if (format === 'xlsx' && file.buffer.subarray(0, 2).toString('latin1') !== 'PK') {
      throw new BadRequestException('This is not a valid .xlsx file');
    }

    let source: ImportSource;
    try {
      source = await this.detectSource(format, file.buffer, hint);
    } catch (err) {
      throw new BadRequestException(`Could not read the file: ${err instanceof Error ? err.message : String(err)}`);
    }
    const preview = await this.buildPreview(auth, source, file.buffer);

    const id = randomUUID();
    const key = objectKey('imports', auth.accountId, id, safeName(file.originalname));
    await this.storage.put(key, file.buffer, {
      contentType: format === 'xlsx' ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' : 'text/csv',
    });
    const [row] = await this.db
      .insert(boardImports)
      .values({
        id,
        accountId: auth.accountId,
        userId: auth.userId,
        source,
        fileName: file.originalname.slice(0, 255),
        storageKey: key,
        sizeBytes: file.size,
        preview,
      })
      .returning();
    return present(row, true);
  }

  private async detectSource(format: FileFormat, buffer: Buffer, hint?: string): Promise<ImportSource> {
    const allowed: ImportSource[] = format === 'xlsx' ? ['xlsx', 'monday'] : ['csv', 'jira'];
    if (hint && hint !== 'auto') {
      if (!allowed.includes(hint as ImportSource)) throw new Error(`source "${hint}" does not fit a .${format} file`);
      return hint as ImportSource;
    }
    const rows = await firstRows(format, buffer, 40);
    if (format === 'xlsx') return looksLikeMonday(rows) ? 'monday' : 'xlsx';
    const header = rows.find((r) => r.some((c) => c.trim()));
    return header && isJiraHeaders(header) ? 'jira' : 'csv';
  }

  private async buildPreview(auth: AuthContext, source: ImportSource, buffer: Buffer): Promise<ImportPreview> {
    let sampled;
    try {
      sampled = await sampleStructure(structureOf(source, buffer), PREVIEW_RECORDS);
    } catch (err) {
      throw new BadRequestException(`Could not read the file: ${err instanceof Error ? err.message : String(err)}`);
    }
    if (sampled.headers.length === 0) throw new BadRequestException('The file has no header row');
    const members = await this.members(auth.accountId);
    const itemRecords = sampled.records.filter((r) => r.kind !== 'subitem');
    const subRecords = sampled.records.filter((r) => r.kind === 'subitem');
    const cols = previewColumns(sampled.headers, itemRecords, members);
    const subCols = previewColumns(sampled.subHeaders, subRecords, members);
    const suggestedMapping =
      source === 'jira' ? jiraMapping(sampled.headers, cols) : suggestGenericMapping(source, sampled.headers, cols, subCols);
    return {
      source,
      boardName: sampled.boardName,
      headers: sampled.headers,
      subitemHeaders: sampled.subHeaders,
      sampleRows: sampled.records.slice(0, 20).map((r) => ({ line: r.line, kind: r.kind, group: r.group, cells: r.cells })),
      sampledRows: sampled.records.length,
      columns: cols,
      subitemColumns: subCols,
      suggestedMapping,
      warnings: sampled.warnings,
    };
  }

  // ------------------------------------------------------------- start/read

  async start(auth: AuthContext, importId: string, mapping: ImportMapping): Promise<ImportStatus> {
    const row = await this.owned(auth, importId);
    if (row.status !== 'uploaded') throw new BadRequestException(`This import is already ${row.status}`);
    const preview = row.preview as ImportPreview;
    const errors = validateMapping(mapping, preview.headers, preview.subitemHeaders ?? []);
    if (errors.length) throw new BadRequestException({ statusCode: 400, message: 'Invalid mapping', errors });

    let boardId: string | null = null;
    if ('boardId' in mapping.target) {
      boardId = mapping.target.boardId;
      await this.ctx.writableBoard(auth, boardId);
      const mappedIds = [...mapping.columns, ...(mapping.subitemColumns ?? [])].filter((c) => c.action === 'map').map((c) => c.columnId!);
      if (mappedIds.length) {
        const existing = await this.db.select({ id: columns.id, type: columns.type }).from(columns).where(eq(columns.boardId, boardId));
        const byId = new Map(existing.map((c) => [c.id, c.type]));
        for (const id of mappedIds) {
          const type = byId.get(id);
          if (!type) throw new BadRequestException(`Column ${id} is not on the target board`);
          if (['files', 'vote', 'item_id', 'creation_log', 'last_updated', 'auto_number'].includes(type)) {
            throw new BadRequestException(`Cannot import into a ${type} column`);
          }
        }
      }
    } else if ('newBoard' in mapping.target) {
      this.ctx.assertEditorRole(auth);
      const name = mapping.target.newBoard?.name?.trim();
      if (!name) throw new BadRequestException('newBoard.name is required');
      if (mapping.target.newBoard.workspaceId) {
        const [ws] = await this.db
          .select({ id: workspaces.id })
          .from(workspaces)
          .where(and(eq(workspaces.id, mapping.target.newBoard.workspaceId), eq(workspaces.accountId, auth.accountId)))
          .limit(1);
        if (!ws) throw new NotFoundException('Workspace not found');
      }
    } else {
      throw new BadRequestException('target must be { boardId } or { newBoard: { name } }');
    }

    const updated = await this.events.transaction(async (tx) => {
      const [u] = await tx
        .update(boardImports)
        .set({ status: 'queued', mapping, boardId })
        .where(and(eq(boardImports.id, importId), eq(boardImports.status, 'uploaded')))
        .returning();
      if (!u) throw new BadRequestException('This import was already started');
      await this.events.record(tx, auth, {
        type: 'account.import_started',
        payload: { importId, source: u.source, fileName: u.fileName, boardId },
      });
      await this.jobs.enqueue(tx, IMPORT_QUEUE, { importId }, { dedupeKey: `import:${importId}`, maxAttempts: 1 });
      return u;
    });
    return present(updated);
  }

  async get(auth: AuthContext, importId: string, withPreview = false): Promise<ImportStatus> {
    return present(await this.owned(auth, importId), withPreview);
  }

  async list(auth: AuthContext): Promise<ImportStatus[]> {
    const rows = await this.db
      .select()
      .from(boardImports)
      .where(and(eq(boardImports.accountId, auth.accountId), eq(boardImports.userId, auth.userId)))
      .orderBy(desc(boardImports.createdAt))
      .limit(50);
    return rows.map((r) => present(r));
  }

  /** Discards an import that has not started (and its stored file). */
  async cancel(auth: AuthContext, importId: string): Promise<{ ok: true }> {
    const row = await this.owned(auth, importId);
    if (row.status === 'queued' || row.status === 'running') throw new BadRequestException('A running import cannot be cancelled');
    await this.storage.delete(row.storageKey).catch(() => undefined);
    await this.db.delete(boardImports).where(eq(boardImports.id, importId));
    return { ok: true };
  }

  private async owned(auth: AuthContext, importId: string): Promise<ImportRow> {
    const [row] = await this.db
      .select()
      .from(boardImports)
      .where(and(eq(boardImports.id, importId), eq(boardImports.accountId, auth.accountId), eq(boardImports.userId, auth.userId)))
      .limit(1);
    if (!row) throw new NotFoundException('Import not found');
    return row;
  }

  private async members(accountId: string): Promise<Member[]> {
    const rows = await this.db
      .select({ userId: accountMembers.userId, email: users.email, fullName: userProfiles.fullName })
      .from(accountMembers)
      .innerJoin(users, eq(users.id, accountMembers.userId))
      .leftJoin(userProfiles, eq(userProfiles.userId, accountMembers.userId))
      .where(and(eq(accountMembers.accountId, accountId), eq(accountMembers.status, 'active')));
    return rows.map((r) => ({ userId: r.userId, email: r.email, fullName: r.fullName ?? '' }));
  }

  // --------------------------------------------------------------------- job

  /** Job handler. Never throws for data problems — they end up on the import row. */
  async run(importId: string): Promise<void> {
    const [claimed] = await this.db
      .update(boardImports)
      .set({ status: 'running', startedAt: new Date() })
      .where(and(eq(boardImports.id, importId), eq(boardImports.status, 'queued')))
      .returning();
    if (!claimed) {
      // A worker died mid-run and the job was reclaimed: re-running would duplicate rows.
      await this.db
        .update(boardImports)
        .set({ status: 'failed', failureReason: 'The import was interrupted; check the board and re-import the remaining rows', completedAt: new Date() })
        .where(and(eq(boardImports.id, importId), eq(boardImports.status, 'running')));
      return;
    }
    const auth = await memberAuth(this.db, claimed.accountId, claimed.userId);
    let outcome: { status: string; createdItems: number; errorCount: number; boardId: string | null };
    try {
      if (!auth) throw new ImportFailure('The person who started this import is no longer an active member');
      outcome = await this.execute(claimed, auth);
    } catch (err) {
      const reason = err instanceof ImportFailure ? err.message : `Import failed: ${err instanceof Error ? err.message : String(err)}`;
      if (!(err instanceof ImportFailure)) this.logger.error(`Import ${importId} crashed`, err instanceof Error ? err.stack : undefined);
      const [failed] = await this.db
        .update(boardImports)
        .set({ status: 'failed', failureReason: reason.slice(0, 1000), completedAt: new Date() })
        .where(eq(boardImports.id, importId))
        .returning();
      outcome = { status: 'failed', createdItems: failed?.createdItems ?? 0, errorCount: failed?.errorCount ?? 0, boardId: failed?.boardId ?? null };
    }
    await this.events.transaction(async (tx) => {
      await this.events.record(tx, { accountId: claimed.accountId, userId: claimed.userId }, {
        type: 'account.import_finished',
        payload: { importId, boardId: outcome.boardId, status: outcome.status, createdItems: outcome.createdItems, errorCount: outcome.errorCount },
      });
      if (outcome.boardId) {
        await this.events.record(tx, { accountId: claimed.accountId, userId: claimed.userId }, {
          type: 'board.updated',
          boardId: outcome.boardId,
          payload: { patch: { import: { importId, status: outcome.status, createdItems: outcome.createdItems } } },
        });
      }
    });
  }

  private open(row: ImportRow): Promise<Readable> {
    return this.storage.read(row.storageKey).then((stream) => {
      if (!stream) throw new ImportFailure('The uploaded file is no longer available; upload it again');
      return stream;
    });
  }

  private async *records(row: ImportRow): AsyncGenerator<{ record: SourceRecord; headers: string[]; subHeaders: string[] }> {
    const source = row.source as ImportSource;
    let headers: string[] = [];
    let subHeaders: string[] = [];
    for await (const event of structureOf(source, await this.open(row))) {
      if (event.type === 'headers') headers = event.headers;
      else if (event.type === 'subheaders') subHeaders = event.headers;
      else if (event.type === 'record') yield { record: event.record, headers, subHeaders };
    }
  }

  private async execute(
    row: ImportRow,
    auth: AuthContext,
  ): Promise<{ status: string; createdItems: number; errorCount: number; boardId: string | null }> {
    const cfg = platformConfig();
    const mapping = row.mapping as ImportMapping;
    const preview = row.preview as ImportPreview;
    const explicit = row.source === 'monday';
    const members = await this.members(auth.accountId);
    const errors: RowError[] = [];
    let errorCount = 0;
    const addError = (e: RowError) => {
      errorCount += 1;
      if (errors.length < MAX_STORED_ERRORS) errors.push(e);
    };

    // ---- pass 0: scan ------------------------------------------------------
    const itemCols = mapping.columns.filter((c) => c.action !== 'skip');
    const subCols = explicit
      ? (mapping.subitemColumns ?? []).filter((c) => c.action !== 'skip')
      : itemCols; // generic sources: subitems share the item header
    const distinct = new Map<string, Map<string, string>>(); // `${scope}:${index}` → normalized → original
    // A mapped column's type is the existing column's.
    const existingTypes = new Map<string, string>();
    if ('boardId' in mapping.target) {
      const rows = await this.db.select({ id: columns.id, type: columns.type }).from(columns).where(eq(columns.boardId, mapping.target.boardId));
      for (const c of rows) existingTypes.set(c.id, c.type);
    }
    const typeOf = (c: ColumnMapping) => (c.action === 'map' ? (existingTypes.get(c.columnId ?? '') ?? '') : (c.type ?? ''));
    const wantsChoices = (c: ColumnMapping) => ['status', 'dropdown', 'tags'].includes(typeOf(c));
    const keyColumn = mapping.keyColumn ?? mapping.nameColumn;
    const keys = new Map<string, number>(); // key → line (first wins)
    const candidates = new Map<number, string>(); // line → parent ref
    let total = 0;
    let explicitSubitems = 0;

    for await (const { record } of this.records(row)) {
      total += 1;
      if (total > cfg.IMPORT_MAX_ROWS) throw new ImportFailure(`The file has more than ${cfg.IMPORT_MAX_ROWS} rows; split it into smaller files`);
      const isSub = explicit ? record.kind === 'subitem' : false;
      if (isSub) explicitSubitems += 1;
      const cols = isSub ? subCols : itemCols;
      const scope = isSub ? 'sub' : 'item';
      for (const c of cols) {
        if (!wantsChoices(c)) continue;
        const raw = cellValue(record, c.index, c.mergeIndexes, LIST_TYPES.has(typeOf(c)), c.valueMap);
        if (!raw) continue;
        const bag = distinct.get(`${scope}:${c.index}`) ?? new Map<string, string>();
        const parts = typeOf(c) === 'status' ? [raw] : raw.split(/[,;\n]/).map((p) => p.trim()).filter(Boolean);
        for (const p of parts) if (bag.size < 500 && !bag.has(normalizeKey(p))) bag.set(normalizeKey(p), p);
        distinct.set(`${scope}:${c.index}`, bag);
      }
      if (!explicit) {
        const key = (record.cells[keyColumn] ?? '').trim();
        if (key && !keys.has(normalizeKey(key))) keys.set(normalizeKey(key), record.line);
        if (mapping.parentColumn !== null && mapping.parentColumn !== undefined) {
          const ref = (record.cells[mapping.parentColumn] ?? '').trim();
          const filter = mapping.subitemFilter;
          const eligible =
            !filter || filter.values.some((v) => normalizeKey(v) === normalizeKey(record.cells[filter.column] ?? ''));
          if (ref && eligible) candidates.set(record.line, normalizeKey(ref));
        }
      }
    }
    if (total === 0) throw new ImportFailure('The file has no data rows');

    // Resolve generic parent references: one level only.
    const parentOf = new Map<number, number>();
    for (const [line, ref] of candidates) {
      const parentLine = keys.get(ref);
      if (parentLine === undefined) continue; // unknown parent → stays a top-level item
      if (parentLine === line) continue;
      parentOf.set(line, parentLine);
    }
    for (const [line, parentLine] of [...parentOf]) {
      if (parentOf.has(parentLine)) {
        parentOf.delete(line);
        addError({ row: line, message: 'Its parent is itself a subitem; imported as a top-level item (subitems are one level deep)' });
      }
    }
    const subitemTotal = explicit ? explicitSubitems : parentOf.size;

    await this.db.update(boardImports).set({ totalRows: total }).where(eq(boardImports.id, row.id));

    // ---- board, columns, groups -------------------------------------------
    const boardId = 'boardId' in mapping.target ? mapping.target.boardId : await this.createBoard(auth, mapping, preview, row);
    if ('boardId' in mapping.target) await this.ctx.writableBoard(auth, boardId);
    await this.db.update(boardImports).set({ boardId }).where(eq(boardImports.id, row.id));

    const itemPlans = await this.planColumns(auth, boardId, 'items', itemCols, preview.headers, distinct, 'item');
    const subPlans =
      subitemTotal > 0
        ? await this.planColumns(auth, boardId, 'subitems', subCols, explicit ? preview.subitemHeaders : preview.headers, distinct, 'sub')
        : [];
    const groupIds = await this.groupResolver(auth, boardId);
    const coerceCtx = (plan: ColumnPlan) => ({
      labels: plan.labels,
      options: plan.options,
      members,
      dateOrder: mapping.dateOrder ?? 'auto',
      ratingMax: plan.ratingMax,
    });

    const lineToItem = new Map<number, { id: string; groupId: string }>();
    let processed = 0;
    let createdItems = 0;
    let createdSubitems = 0;

    const flushProgress = async () => {
      await this.db
        .update(boardImports)
        .set({ processedRows: processed, createdItems, createdSubitems, errorCount, errors })
        .where(eq(boardImports.id, row.id));
    };

    // ---- pass 1: items -----------------------------------------------------
    let batch: Array<{ record: SourceRecord; groupTitle: string }> = [];
    const writeItems = async () => {
      if (batch.length === 0) return;
      const pending = batch;
      batch = [];
      const rowsToInsert: Array<{ id: string; line: number; name: string; groupId: string; cells: CellWrite[] }> = [];
      for (const { record, groupTitle } of pending) {
        const name = (record.cells[mapping.nameColumn] ?? '').trim();
        if (!name) {
          addError({ row: record.line, message: 'Empty name; row skipped' });
          continue;
        }
        const groupId = await groupIds(groupTitle);
        const cells = this.cellsFor(record, itemPlans, coerceCtx, addError);
        rowsToInsert.push({ id: randomUUID(), line: record.line, name: name.slice(0, 500), groupId, cells });
      }
      await this.insertItems(auth, boardId, row.id, rowsToInsert, null, { processed: processed + pending.length, total }, addError);
      for (const r of rowsToInsert) lineToItem.set(r.line, { id: r.id, groupId: r.groupId });
      createdItems += rowsToInsert.length;
      processed += pending.length;
      await flushProgress();
    };

    for await (const { record } of this.records(row)) {
      const isSub = explicit ? record.kind === 'subitem' : parentOf.has(record.line);
      if (isSub) continue;
      const groupTitle = explicit
        ? (record.group ?? mapping.defaultGroup ?? 'Imported items')
        : lastNonEmpty(record, mapping.groupColumns ?? []) || mapping.defaultGroup || 'Imported items';
      batch.push({ record, groupTitle });
      if (batch.length >= BATCH_SIZE) await writeItems();
    }
    await writeItems();

    // ---- pass 2: subitems --------------------------------------------------
    if (subitemTotal > 0) {
      const subNameColumn = explicit ? (mapping.subitemNameColumn ?? 0) : mapping.nameColumn;
      let subBatch: SourceRecord[] = [];
      const positions = new Map<string, number>();
      const writeSubs = async () => {
        if (subBatch.length === 0) return;
        const pending = subBatch;
        subBatch = [];
        const byParent = new Map<string, Array<{ id: string; line: number; name: string; groupId: string; cells: CellWrite[] }>>();
        for (const record of pending) {
          const parentLine = explicit ? record.parentLine : parentOf.get(record.line);
          const parent = parentLine !== undefined ? lineToItem.get(parentLine) : undefined;
          const name = (record.cells[subNameColumn] ?? '').trim();
          if (!parent) {
            addError({ row: record.line, message: 'Subitem without an imported parent; row skipped' });
            continue;
          }
          if (!name) {
            addError({ row: record.line, message: 'Empty subitem name; row skipped' });
            continue;
          }
          const list = byParent.get(parent.id) ?? [];
          list.push({ id: randomUUID(), line: record.line, name: name.slice(0, 500), groupId: parent.groupId, cells: this.cellsFor(record, subPlans, coerceCtx, addError) });
          byParent.set(parent.id, list);
        }
        for (const [parentId, list] of byParent) {
          const start = positions.get(parentId) ?? 0;
          positions.set(parentId, start + list.length);
          await this.insertItems(auth, boardId, row.id, list, { parentId, positionStart: start }, { processed: processed + list.length, total }, addError);
          createdSubitems += list.length;
        }
        processed += pending.length;
        await flushProgress();
      };
      for await (const { record } of this.records(row)) {
        const isSub = explicit ? record.kind === 'subitem' : parentOf.has(record.line);
        if (!isSub) continue;
        subBatch.push(record);
        if (subBatch.length >= BATCH_SIZE) await writeSubs();
      }
      await writeSubs();
    }

    processed = total;
    await this.db
      .update(boardImports)
      .set({ status: 'completed', processedRows: processed, createdItems, createdSubitems, errorCount, errors, completedAt: new Date() })
      .where(eq(boardImports.id, row.id));
    await this.db.update(boards).set({ updatedAt: new Date() }).where(eq(boards.id, boardId));
    return { status: 'completed', createdItems: createdItems + createdSubitems, errorCount, boardId };
  }

  private cellsFor(
    record: SourceRecord,
    plans: ColumnPlan[],
    ctxFor: (plan: ColumnPlan) => Parameters<typeof coerceCell>[2],
    addError: (e: RowError) => void,
  ): CellWrite[] {
    const out: CellWrite[] = [];
    for (const plan of plans) {
      const raw = cellValue(record, plan.mapping.index, plan.mapping.mergeIndexes, LIST_TYPES.has(plan.type), plan.mapping.valueMap);
      if (!raw) continue;
      const { value, error } = coerceCell(plan.type, raw, ctxFor(plan));
      if (error) addError({ row: record.line, column: plan.title, message: error });
      if (value) out.push({ columnId: plan.columnId, value, title: plan.title });
    }
    return out;
  }

  /** One batch: items (or subitems of one parent) + their values + a progress event, in one transaction. */
  private async insertItems(
    auth: AuthContext,
    boardId: string,
    importId: string,
    rows: Array<{ id: string; line: number; name: string; groupId: string; cells: CellWrite[] }>,
    parent: { parentId: string; positionStart: number } | null,
    progress: { processed: number; total: number },
    addError: (e: RowError) => void,
  ): Promise<void> {
    if (rows.length === 0) return;
    await this.events.transaction(async (tx) => {
      // Serials and positions are allocated under the board row lock.
      await tx.execute(sql`select 1 from ${boards} where id = ${boardId} for update`);
      const [{ maxSerial }] = await tx
        .select({ maxSerial: sql<number>`coalesce(max(${items.serial}), 0)` })
        .from(items)
        .where(eq(items.boardId, boardId));
      let serial = Number(maxSerial);
      const groupMax = new Map<string, number>();
      if (!parent) {
        const groupIdList = [...new Set(rows.map((r) => r.groupId))];
        for (const groupId of groupIdList) {
          const [{ maxPos }] = await tx
            .select({ maxPos: sql<number>`coalesce(max(${items.position}), 0)` })
            .from(items)
            .where(and(eq(items.groupId, groupId), sql`${items.parentItemId} is null`));
          groupMax.set(groupId, Number(maxPos));
        }
      }
      const now = new Date();
      await tx.insert(items).values(
        rows.map((r, i) => {
          serial += 1;
          let position: number;
          if (parent) position = parent.positionStart + i + 1;
          else {
            position = (groupMax.get(r.groupId) ?? 0) + 1;
            groupMax.set(r.groupId, position);
          }
          return {
            id: r.id,
            boardId,
            groupId: r.groupId,
            parentItemId: parent?.parentId ?? null,
            name: r.name,
            position,
            serial,
            createdByUserId: auth.userId,
            updatedByUserId: auth.userId,
            createdAt: now,
            updatedAt: now,
          };
        }),
      );
      // Cells go through the regular write path so validation, agile workflows
      // (allowed status transitions), status history and notifications apply.
      // Each item writes in a savepoint; a rejected item is retried cell by cell
      // so one invalid value only costs that cell (reported as a row error).
      for (const r of rows) {
        if (r.cells.length === 0) continue;
        const writes = r.cells.map((c) => ({ itemId: r.id, columnId: c.columnId, value: c.value }));
        try {
          await tx.transaction((sp) => this.itemWrites.writeCellsInTx(sp, auth, boardId, writes));
        } catch {
          for (const w of writes) {
            try {
              await tx.transaction((sp) => this.itemWrites.writeCellsInTx(sp, auth, boardId, [w]));
            } catch (err) {
              const title = r.cells.find((c) => c.columnId === w.columnId)?.title;
              addError({ row: r.line, column: title, message: err instanceof Error ? err.message : String(err) });
            }
          }
        }
      }
      await this.events.record(tx, auth, {
        type: 'board.updated',
        boardId,
        payload: { patch: { import: { importId, status: 'running', processedRows: progress.processed, totalRows: progress.total } } },
      });
    });
  }

  private async createBoard(auth: AuthContext, mapping: ImportMapping, preview: ImportPreview, row: ImportRow): Promise<string> {
    if (!('newBoard' in mapping.target)) throw new Error('unreachable');
    const target = mapping.target.newBoard;
    this.ctx.assertEditorRole(auth);
    let workspaceId = target.workspaceId;
    if (!workspaceId) {
      const [ws] = await this.db
        .select({ id: workspaces.id })
        .from(workspaces)
        .where(eq(workspaces.accountId, auth.accountId))
        .orderBy(asc(workspaces.createdAt))
        .limit(1);
      if (!ws) throw new ImportFailure('This account has no workspace');
      workspaceId = ws.id;
    }
    const name = (target.name || preview.boardName || row.fileName).trim().slice(0, 200);
    return this.events.transaction(async (tx) => {
      await this.limits.assertBoards(tx, auth.accountId);
      const [board] = await tx
        .insert(boards)
        .values({ accountId: auth.accountId, workspaceId: workspaceId!, name, type: target.type ?? 'main', createdByUserId: auth.userId })
        .returning();
      await tx.insert(boardMembers).values({ boardId: board.id, userId: auth.userId, role: 'owner' });
      await tx.insert(boardViews).values({ boardId: board.id, type: 'table', name: 'Main Table', isDefault: true, position: 1, createdByUserId: auth.userId });
      await tx.insert(activityLog).values({
        boardId: board.id,
        actorUserId: auth.userId,
        event: 'board_created',
        payload: { name, import: { importId: row.id, source: row.source, fileName: row.fileName } },
      });
      await this.events.record(tx, auth, { type: 'board.created', boardId: board.id, payload: { name, workspaceId: workspaceId! } });
      return board.id;
    });
  }

  /** Creates or extends the target columns for a scope; returns one plan per mapped source column. */
  private async planColumns(
    auth: AuthContext,
    boardId: string,
    scope: 'items' | 'subitems',
    mappings: ColumnMapping[],
    headers: string[],
    distinct: Map<string, Map<string, string>>,
    distinctScope: 'item' | 'sub',
  ): Promise<ColumnPlan[]> {
    const existing = await this.db.select().from(columns).where(eq(columns.boardId, boardId));
    const inScope = existing.filter((c) => c.scope === scope);
    let position = inScope.reduce((max, c) => Math.max(max, c.position), 0);
    const plans: ColumnPlan[] = [];

    for (const m of mappings) {
      const values = [...(distinct.get(`${distinctScope}:${m.index}`)?.values() ?? [])];
      let column: typeof columns.$inferSelect | undefined;
      if (m.action === 'map') {
        column = existing.find((c) => c.id === m.columnId);
        // For subitems, a mapped item column has a same-titled subitem twin.
        if (column && column.scope !== scope) {
          const twin: typeof columns.$inferSelect | undefined = inScope.find((c) => c.title === column!.title && c.type === column!.type);
          column = twin ?? (await this.createColumn(auth, boardId, scope, column.type, column.title, column.settings as ColumnSettings, ++position));
        }
        if (!column) continue;
      } else {
        const title = (m.title ?? headers[m.index] ?? `Column ${m.index + 1}`).trim().slice(0, 255);
        const type = m.type ?? 'text';
        // Subitem twins of the same import reuse a column with the same title and type.
        const reuse = scope === 'subitems' ? inScope.find((c) => c.title === title && c.type === type) : undefined;
        column =
          reuse ??
          (await this.createColumn(auth, boardId, scope, type, title, this.initialSettings(type, values), ++position));
      }

      const settings = (column.settings ?? {}) as ColumnSettings;
      const labels = new Map((settings.labels ?? []).map((l) => [normalizeKey(l.label), l.id]));
      const options = new Map((settings.options ?? []).map((o) => [normalizeKey(o.label), o.id]));
      // Extend an existing status/dropdown/tags column with the imported values it lacks.
      if (column.type === 'status' || column.type === 'dropdown' || column.type === 'tags') {
        const missing = values.filter((v) => !(column!.type === 'status' ? labels : options).has(normalizeKey(v)));
        if (missing.length) column = await this.extendChoices(auth, column, missing, labels, options);
      }
      plans.push({
        mapping: m,
        columnId: column.id,
        title: column.title,
        type: column.type,
        labels,
        options,
        ratingMax: ratingMax(settings),
      });
    }
    return plans;
  }

  private initialSettings(type: string, values: string[]): ColumnSettings {
    if (type === 'status') {
      const labels = labelsFor(values);
      return { labels: labels.length ? labels : labelsFor(['Working on it', 'Done', 'Stuck']) };
    }
    if (type === 'dropdown' || type === 'tags') {
      return { options: values.slice(0, 100).map((v, i) => ({ id: `opt_${i + 1}_${slug(v)}`, label: v.trim().slice(0, 80) })) };
    }
    return {};
  }

  private async extendChoices(
    auth: AuthContext,
    column: typeof columns.$inferSelect,
    missing: string[],
    labels: Map<string, string>,
    options: Map<string, string>,
  ): Promise<typeof columns.$inferSelect> {
    const settings = { ...((column.settings ?? {}) as ColumnSettings) };
    if (column.type === 'status') {
      const current = [...(settings.labels ?? [])];
      const ids = new Set(current.map((l) => l.id));
      for (const extra of labelsFor(missing)) {
        if (current.length >= 40) break;
        let id = extra.id;
        for (let n = 2; ids.has(id); n++) id = `${extra.id}_${n}`;
        ids.add(id);
        current.push({ ...extra, id });
        labels.set(normalizeKey(extra.label), id);
      }
      settings.labels = current;
    } else {
      const current = [...(settings.options ?? [])];
      const ids = new Set(current.map((o) => o.id));
      for (const value of missing) {
        if (current.length >= 100) break;
        let id = `opt_${current.length + 1}_${slug(value)}`;
        for (let n = 2; ids.has(id); n++) id = `opt_${current.length + 1}_${slug(value)}_${n}`;
        ids.add(id);
        current.push({ id, label: value.trim().slice(0, 80) });
        options.set(normalizeKey(value), id);
      }
      settings.options = current;
    }
    const normalized = normalizeColumnSettings(column.type, settings as Record<string, unknown>);
    return this.events.transaction(async (tx) => {
      const [updated] = await tx.update(columns).set({ settings: normalized }).where(eq(columns.id, column.id)).returning();
      await this.events.record(tx, auth, {
        type: 'column.updated',
        boardId: column.boardId,
        payload: { columnId: column.id, patch: { settings: normalized } },
      });
      return updated;
    });
  }

  private async createColumn(
    auth: AuthContext,
    boardId: string,
    scope: 'items' | 'subitems',
    type: string,
    title: string,
    settings: ColumnSettings,
    position: number,
  ): Promise<typeof columns.$inferSelect> {
    const normalized = normalizeColumnSettings(type, settings as Record<string, unknown>);
    return this.events.transaction(async (tx) => {
      const [column] = await tx
        .insert(columns)
        .values({ boardId, type: type as typeof columns.$inferInsert.type, scope, title, settings: normalized, position })
        .returning();
      await tx.insert(activityLog).values({
        boardId,
        actorUserId: auth.userId,
        event: 'column_created',
        payload: { columnId: column.id, type: column.type, title: column.title, scope },
      });
      await this.events.record(tx, auth, { type: 'column.created', boardId, payload: { column: presentColumn(column) } });
      return column;
    });
  }

  /** title → group id, creating groups (and a group.created event) on first use. */
  private async groupResolver(auth: AuthContext, boardId: string): Promise<(title: string) => Promise<string>> {
    const existing = await this.db.select().from(groups).where(eq(groups.boardId, boardId)).orderBy(asc(groups.position));
    const byTitle = new Map(existing.map((g) => [normalizeKey(g.title), g.id]));
    let position = existing.reduce((max, g) => Math.max(max, g.position), 0);
    let colorIndex = existing.length;
    return async (rawTitle: string) => {
      const title = rawTitle.trim().slice(0, 255) || 'Imported items';
      const key = normalizeKey(title);
      const found = byTitle.get(key);
      if (found) return found;
      const id = await this.events.transaction(async (tx: Executor) => {
        const [group] = await tx
          .insert(groups)
          .values({ boardId, title, color: GROUP_COLORS[colorIndex++ % GROUP_COLORS.length], position: ++position })
          .returning();
        await this.events.record(tx, auth, {
          type: 'group.created',
          boardId,
          payload: { group: { id: group.id, title: group.title, color: group.color, position: group.position, collapsed: false, items: [] } },
        });
        return group.id;
      });
      byTitle.set(key, id);
      return id;
    };
  }
}

class ImportFailure extends Error {}

function safeName(name: string): string {
  return name.replace(/[^\w.-]+/g, '_').slice(-120) || 'upload';
}

function present(row: ImportRow, withPreview = false): ImportStatus {
  const total = row.totalRows;
  return {
    id: row.id,
    source: row.source as ImportSource,
    fileName: row.fileName,
    sizeBytes: row.sizeBytes,
    status: row.status,
    boardId: row.boardId,
    progress: {
      totalRows: total,
      processedRows: row.processedRows,
      createdItems: row.createdItems,
      createdSubitems: row.createdSubitems,
      errorCount: row.errorCount,
      percent: total ? Math.min(100, Math.round((row.processedRows / total) * 100)) : row.status === 'completed' ? 100 : null,
    },
    errors: (row.errors as RowError[]) ?? [],
    failureReason: row.failureReason,
    ...(withPreview ? { preview: row.preview as ImportPreview, mapping: row.mapping ?? undefined } : {}),
    createdAt: row.createdAt.toISOString(),
    startedAt: row.startedAt?.toISOString() ?? null,
    completedAt: row.completedAt?.toISOString() ?? null,
  };
}
