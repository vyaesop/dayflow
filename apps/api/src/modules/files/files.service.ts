import { BadRequestException, ForbiddenException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { and, desc, eq, inArray, sql } from 'drizzle-orm';
import { createReadStream, existsSync } from 'node:fs';
import { mkdir, unlink, writeFile } from 'node:fs/promises';
import { dirname, extname, join, resolve } from 'node:path';
import { randomUUID } from 'node:crypto';
import type { ReadStream } from 'node:fs';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { boards, columns, columnValues, files, items, updates, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { BoardAccessService } from '../access/board-access.service';
import { EventsService } from '../events/events.service';
import { INLINE_IMAGE_TYPES, normalizeMime } from './files.policy';

export const MAX_UPLOAD_BYTES = 15 * 1024 * 1024; // 15MB

/** Extensions rendered as image previews by the client. */
const IMAGE_EXT = new Set(['.png', '.jpg', '.jpeg', '.gif', '.webp', '.bmp']);

export interface FilePayload {
  id: string;
  fileName: string;
  mimeType: string;
  sizeBytes: number;
  isImage: boolean;
  /** Client resolves this against its API origin. */
  url: string;
  uploadedByName: string;
  createdAt: string;
}

/**
 * Attachment storage on local disk under `<repo>/.uploads`.
 *
 * Dev-grade by design: content is served without auth, relying on the
 * unguessable UUID in the URL (like an unlisted link) because `Image.network`
 * cannot attach a bearer token. Production would swap this for R2/S3 with
 * presigned URLs — the call sites would not change shape.
 */
@Injectable()
export class FilesService {
  /** Override with UPLOAD_DIR where the checkout is read-only (e.g. serverless → /tmp). */
  private readonly root: string;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    private readonly boardAccess: BoardAccessService,
    config: ConfigService<Env, true>,
    private readonly events: EventsService,
  ) {
    this.root = resolve(
      config.get('UPLOAD_DIR', { infer: true }) ?? join(__dirname, '..', '..', '..', '..', '..', '.uploads'),
    );
  }

  async upload(
    auth: AuthContext,
    file: { originalname: string; mimetype: string; size: number; buffer: Buffer },
    target: { itemId?: string; updateId?: string; columnId?: string },
    options?: { imageOnly?: boolean },
  ): Promise<FilePayload> {
    if (!file?.buffer?.length) throw new BadRequestException('No file received');
    if (file.size > MAX_UPLOAD_BYTES) throw new BadRequestException('Files are limited to 15MB');
    if (options?.imageOnly && !INLINE_IMAGE_TYPES.has(normalizeMime(file.mimetype))) {
      throw new BadRequestException('Profile photos must be a PNG, JPEG, GIF, or WebP image');
    }

    // Resolve the board through the target so tenancy is enforced.
    let boardId: string | null = null;
    let itemId: string | null = null;
    let updateId: string | null = null;

    if (target.itemId) {
      const [item] = await this.db
        .select({ id: items.id, boardId: items.boardId })
        .from(items)
        .innerJoin(boards, eq(items.boardId, boards.id))
        .where(
          and(
            eq(items.id, target.itemId),
            eq(boards.accountId, auth.accountId),
            itemIsLive(),
            this.boardAccess.visibleTo(auth),
          ),
        )
        .limit(1);
      if (!item) throw new NotFoundException('Item not found');
      boardId = item.boardId;
      itemId = item.id;
    } else if (target.updateId) {
      const [update] = await this.db
        .select({ id: updates.id, boardId: updates.boardId, itemId: updates.itemId })
        .from(updates)
        .innerJoin(boards, eq(updates.boardId, boards.id))
        .where(
          and(
            eq(updates.id, target.updateId),
            eq(boards.accountId, auth.accountId),
            this.boardAccess.visibleTo(auth),
          ),
        )
        .limit(1);
      if (!update) throw new NotFoundException('Update not found');
      boardId = update.boardId;
      itemId = update.itemId;
      updateId = update.id;
    }
    // No target at all → a profile asset (avatar); stored account-less.

    if (boardId) {
      if (auth.role === 'viewer' || auth.role === 'guest') {
        throw new ForbiddenException('Your role cannot upload files');
      }
      await this.boardAccess.assertBoardEditable(auth, boardId);
    }

    // A Files column cell: the column must be a files column on the item's
    // board and match the item's level; the cell mirrors the file rows.
    let columnId: string | null = null;
    if (target.columnId) {
      if (!itemId || !boardId) throw new BadRequestException('columnId requires an itemId');
      const [column] = await this.db
        .select({ id: columns.id, type: columns.type, scope: columns.scope })
        .from(columns)
        .where(and(eq(columns.id, target.columnId), eq(columns.boardId, boardId)))
        .limit(1);
      if (!column || column.type !== 'files') throw new NotFoundException('Files column not found on this board');
      const [owner] = await this.db.select({ parentItemId: items.parentItemId }).from(items).where(eq(items.id, itemId)).limit(1);
      const level = owner?.parentItemId ? 'subitems' : 'items';
      if (column.scope !== level) throw new BadRequestException(`That column belongs to the board's ${column.scope}`);
      columnId = column.id;
    }

    const id = randomUUID();
    const safeExt = extname(file.originalname).slice(0, 10);
    const storageKey = join(auth.accountId, `${id}${safeExt}`);
    const absolute = join(this.root, storageKey);
    await mkdir(dirname(absolute), { recursive: true });
    await writeFile(absolute, file.buffer);

    const row = await this.events.transaction(async (tx) => {
      const [inserted] = await tx
        .insert(files)
        .values({
          id,
          boardId,
          itemId,
          updateId,
          columnId,
          uploadedByUserId: auth.userId,
          storageKey,
          fileName: file.originalname || 'file',
          mimeType: file.mimetype || 'application/octet-stream',
          sizeBytes: file.size,
        })
        .returning();
      if (boardId) {
        if (columnId && itemId) await this.syncFilesCell(tx, auth, boardId, itemId, columnId);
        await this.events.record(tx, auth, {
          type: 'file.added',
          boardId,
          itemId,
          payload: { fileId: inserted.id, itemId, updateId, columnId, fileName: inserted.fileName },
        });
      }
      return inserted;
    });

    const [profile] = await this.db
      .select({ fullName: userProfiles.fullName })
      .from(userProfiles)
      .where(eq(userProfiles.userId, auth.userId))
      .limit(1);

    return this.present(row, profile?.fullName ?? '');
  }

  /** Files attached to many updates at once, for update payloads. */
  async listForUpdates(updateIds: string[]): Promise<Map<string, FilePayload[]>> {
    const out = new Map<string, FilePayload[]>();
    if (updateIds.length === 0) return out;
    const rows = await this.db
      .select({ file: files, uploaderName: userProfiles.fullName })
      .from(files)
      .leftJoin(userProfiles, eq(files.uploadedByUserId, userProfiles.userId))
      .where(inArray(files.updateId, updateIds))
      .orderBy(desc(files.createdAt));
    for (const r of rows) {
      const list = out.get(r.file.updateId!) ?? [];
      list.push(this.present(r.file, r.uploaderName ?? ''));
      out.set(r.file.updateId!, list);
    }
    return out;
  }

  /**
   * Rewrites a Files cell from the file rows that reference the column, bumps
   * the item's version and records the `cell.changed` board viewers apply.
   */
  private async syncFilesCell(exec: Executor, auth: AuthContext, boardId: string, itemId: string, columnId: string): Promise<void> {
    const [stamped] = await exec
      .update(items)
      .set({ updatedAt: sql`now()`, updatedByUserId: auth.userId, version: sql`${items.version} + 1` })
      .where(eq(items.id, itemId))
      .returning({ version: items.version });
    const [previous] = await exec
      .select({ value: columnValues.value })
      .from(columnValues)
      .where(and(eq(columnValues.itemId, itemId), eq(columnValues.columnId, columnId)))
      .limit(1);
    const rows = await exec
      .select({ id: files.id })
      .from(files)
      .where(and(eq(files.itemId, itemId), eq(files.columnId, columnId)))
      .orderBy(files.createdAt);
    const value = rows.length ? { fileIds: rows.map((r) => r.id) } : null;
    if (value === null) {
      await exec.delete(columnValues).where(and(eq(columnValues.itemId, itemId), eq(columnValues.columnId, columnId)));
    } else {
      await exec
        .insert(columnValues)
        .values({ itemId, columnId, value, updatedByUserId: auth.userId })
        .onConflictDoUpdate({
          target: [columnValues.itemId, columnValues.columnId],
          set: { value, updatedByUserId: auth.userId, updatedAt: new Date() },
        });
    }
    if (!stamped) return;
    await this.events.record(exec, auth, {
      type: 'cell.changed',
      boardId,
      itemId,
      payload: {
        itemId,
        columnId,
        columnType: 'files',
        value,
        previous: (previous?.value ?? null) as Record<string, unknown> | null,
        version: stamped.version,
      },
    });
  }

  async listForItem(auth: AuthContext, itemId: string): Promise<FilePayload[]> {
    const rows = await this.db
      .select({
        file: files,
        uploaderName: userProfiles.fullName,
      })
      .from(files)
      .innerJoin(boards, eq(files.boardId, boards.id))
      .leftJoin(userProfiles, eq(files.uploadedByUserId, userProfiles.userId))
      .where(and(eq(files.itemId, itemId), eq(boards.accountId, auth.accountId), this.boardAccess.visibleTo(auth)))
      .orderBy(desc(files.createdAt));
    return rows.map((r) => this.present(r.file, r.uploaderName ?? ''));
  }

  async remove(auth: AuthContext, fileId: string): Promise<{ ok: true }> {
    const [row] = await this.db.select().from(files).where(eq(files.id, fileId)).limit(1);
    if (!row) throw new NotFoundException('File not found');

    // Only the uploader or an account admin may delete.
    if (row.uploadedByUserId !== auth.userId && auth.role !== 'admin') {
      throw new BadRequestException('You can only delete files you uploaded');
    }
    if (row.boardId) {
      const [board] = await this.db
        .select({ id: boards.id })
        .from(boards)
        .where(and(eq(boards.id, row.boardId), eq(boards.accountId, auth.accountId)))
        .limit(1);
      if (!board) throw new NotFoundException('File not found');
    }

    const boardId = row.boardId;
    await this.events.transaction(async (tx) => {
      await tx.delete(files).where(eq(files.id, fileId));
      if (!boardId) return;
      if (row.columnId && row.itemId) await this.syncFilesCell(tx, auth, boardId, row.itemId, row.columnId);
      await this.events.record(tx, auth, {
        type: 'file.removed',
        boardId,
        itemId: row.itemId,
        payload: { fileId, itemId: row.itemId, updateId: row.updateId, columnId: row.columnId },
      });
    });
    await unlink(join(this.root, row.storageKey)).catch(() => undefined);
    return { ok: true };
  }

  /** Unauthenticated by design — see the class comment. */
  async openStream(fileId: string): Promise<{ stream: ReadStream; mimeType: string; fileName: string }> {
    const [row] = await this.db.select().from(files).where(eq(files.id, fileId)).limit(1);
    if (!row) throw new NotFoundException('File not found');
    const absolute = join(this.root, row.storageKey);
    if (!existsSync(absolute)) throw new NotFoundException('File content is missing');
    return { stream: createReadStream(absolute), mimeType: row.mimeType, fileName: row.fileName };
  }

  private present(row: typeof files.$inferSelect, uploadedByName: string): FilePayload {
    return {
      id: row.id,
      fileName: row.fileName,
      mimeType: row.mimeType,
      sizeBytes: row.sizeBytes,
      isImage: row.mimeType.startsWith('image/') || IMAGE_EXT.has(extname(row.fileName).toLowerCase()),
      url: `/v1/files/${row.id}/content`,
      uploadedByName,
      createdAt: row.createdAt.toISOString(),
    };
  }
}
