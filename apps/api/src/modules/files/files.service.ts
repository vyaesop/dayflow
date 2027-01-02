import {
  BadRequestException,
  ForbiddenException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { and, desc, eq, inArray, sql } from 'drizzle-orm';
import { extname } from 'node:path';
import { randomUUID } from 'node:crypto';
import type { Readable } from 'node:stream';
import { Database, DRIZZLE, type Executor } from '../../db/db.module';
import { itemIsLive } from '../../db/live';
import { alias } from 'drizzle-orm/pg-core';
import { boards, columns, columnValues, files, fileVersions, items, updates, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { BoardAccessService } from '../access/board-access.service';
import { BoardContextService } from '../access/board-context.service';
import { EventsService } from '../events/events.service';
import {
  downloadHeaders,
  INLINE_IMAGE_TYPES,
  MAX_UPLOAD_BYTES,
  normalizeMime,
  verifyDirectUpload,
} from './files.policy';
import { objectKey, STORAGE_DRIVER, type PresignedUpload, type StorageDriver } from './storage/storage-driver';
import { isLockActive, sha256Hex, sha256OfStream } from './file-versions.logic';

export { MAX_UPLOAD_BYTES } from './files.policy';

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
  /** Current version number (1 for a file never revised). */
  versionNumber: number;
  currentVersionId: string | null;
  /** Live check-out lock, or null (expired locks are reported as null). */
  lock: { userId: string; userName: string; lockedAt: string; expiresAt: string } | null;
}

export interface UploadTarget {
  itemId?: string;
  updateId?: string;
  columnId?: string;
}

/** What GET /files/:id/content should do: redirect to the bucket, or stream bytes itself. */
export type FileContent =
  | { kind: 'redirect'; url: string }
  | { kind: 'stream'; stream: Readable; headers: ReturnType<typeof downloadHeaders> };

export interface DirectUploadTicket extends PresignedUpload {
  fileId: string;
  /** Opaque; hand it back to POST /files/uploads/finalize once the PUT succeeded. */
  uploadToken: string;
}

/** Claims carried by a direct-upload token between "presign" and "finalize". */
export interface UploadTokenPayload {
  typ: 'upload';
  sub: string;
  acc: string;
  fid: string;
  key: string;
  name: string;
  mime: string;
  size: number;
  itemId?: string;
  updateId?: string;
  columnId?: string;
  /** Declared SHA-256 (hex), checked against the bytes on finalize. */
  sum?: string;
}

export interface ResolvedTarget {
  boardId: string | null;
  itemId: string | null;
  updateId: string | null;
  columnId: string | null;
}

/**
 * File attachments and avatars. Bytes live behind a {@link StorageDriver}
 * (local disk by default, S3/R2 when STORAGE_DRIVER=s3); rows in `files`
 * hold the metadata and the driver-relative storage key.
 *
 * Content is served without auth, relying on the unguessable UUID in the URL
 * (like an unlisted link) because `Image.network` cannot attach a bearer
 * token. With S3 the API answers that URL with a 302 to a presigned GET that
 * expires in minutes, so a copied bucket link stops working quickly while the
 * stable `/v1/files/:id/content` URL keeps working for the app.
 */
@Injectable()
export class FilesService {
  private readonly logger = new Logger('Files');
  private readonly directUploads: boolean;
  private readonly presignTtlSec: number;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    @Inject(STORAGE_DRIVER) private readonly storage: StorageDriver,
    private readonly boardAccess: BoardAccessService,
    private readonly jwt: JwtService,
    config: ConfigService<Env, true>,
    private readonly events: EventsService,
    private readonly ctx: BoardContextService,
  ) {
    this.directUploads = config.get('S3_DIRECT_UPLOADS', { infer: true }) === true && storage.kind === 's3';
    this.presignTtlSec = config.get('S3_PRESIGN_TTL_SEC', { infer: true }) ?? 300;
  }

  async upload(
    auth: AuthContext,
    file: { originalname: string; mimetype: string; size: number; buffer: Buffer },
    target: UploadTarget,
    options?: { imageOnly?: boolean },
  ): Promise<FilePayload> {
    if (!file?.buffer?.length) throw new BadRequestException('No file received');
    if (file.size > MAX_UPLOAD_BYTES) throw new BadRequestException('Files are limited to 15MB');
    if (options?.imageOnly && !INLINE_IMAGE_TYPES.has(normalizeMime(file.mimetype))) {
      throw new BadRequestException('Profile photos must be a PNG, JPEG, GIF, or WebP image');
    }

    const resolved = await this.resolveTarget(auth, target);
    const id = randomUUID();
    const storageKey = this.finalKey(auth.accountId, id, file.originalname);
    const mimeType = file.mimetype || 'application/octet-stream';
    // Memory-bounded by multer's 15MB limit; the bytes go straight to the
    // driver (disk or bucket) without a temp file in between.
    await this.storage.put(storageKey, file.buffer, { contentType: mimeType });

    return this.insertRow(auth, resolved, {
      id,
      storageKey,
      fileName: file.originalname || 'file',
      mimeType,
      sizeBytes: file.size,
      checksumSha256: sha256Hex(file.buffer),
    });
  }

  /**
   * Stores a file for a system writer that already authorised the target
   * (public form submissions attach uploads to the item they just created).
   * `actor.userId` is recorded as the uploader (the form's owner); its `via`
   * attributes the `file.added` / `cell.changed` events.
   */
  async uploadAsSystem(
    actor: AuthContext,
    file: { originalname: string; mimetype: string; size: number; buffer: Buffer },
    target: { boardId: string; itemId: string; columnId: string },
  ): Promise<FilePayload> {
    if (!file?.buffer?.length) throw new BadRequestException('No file received');
    if (file.size > MAX_UPLOAD_BYTES) throw new BadRequestException('Files are limited to 15MB');
    const id = randomUUID();
    const storageKey = this.finalKey(actor.accountId, id, file.originalname);
    const mimeType = file.mimetype || 'application/octet-stream';
    await this.storage.put(storageKey, file.buffer, { contentType: mimeType });
    return this.insertRow(actor, { ...target, updateId: null }, {
      id,
      storageKey,
      fileName: file.originalname || 'file',
      mimeType,
      sizeBytes: file.size,
      checksumSha256: sha256Hex(file.buffer),
    });
  }

  /** True when clients may PUT straight to the bucket (S3 driver + S3_DIRECT_UPLOADS=true). */
  get directUploadsEnabled(): boolean {
    return this.directUploads;
  }

  /**
   * Step 1 of a direct upload: authorize the target now (so a client cannot
   * upload first and ask permission later), then hand out a presigned PUT to
   * a staging key plus a signed token describing what was promised.
   */
  async createDirectUpload(
    auth: AuthContext,
    request: UploadTarget & { fileName: string; mimeType: string; sizeBytes: number; sha256?: string },
  ): Promise<DirectUploadTicket> {
    if (!this.directUploads) throw new NotFoundException('Direct uploads are not enabled on this server');
    if (request.sizeBytes <= 0) throw new BadRequestException('The file is empty');
    if (request.sizeBytes > MAX_UPLOAD_BYTES) throw new BadRequestException('Files are limited to 15MB');
    await this.resolveTarget(auth, request);

    const fileId = randomUUID();
    const mimeType = normalizeMime(request.mimeType) || 'application/octet-stream';
    const stagingKey = objectKey('pending', auth.accountId, fileId);
    const presigned = await this.storage.presignUpload(stagingKey, { contentType: mimeType, sizeBytes: request.sizeBytes });
    if (!presigned) throw new NotFoundException('Direct uploads are not enabled on this server');

    const claims: UploadTokenPayload = {
      typ: 'upload',
      sub: auth.userId,
      acc: auth.accountId,
      fid: fileId,
      key: stagingKey,
      name: request.fileName,
      mime: mimeType,
      size: request.sizeBytes,
      itemId: request.itemId,
      updateId: request.updateId,
      columnId: request.columnId,
      sum: request.sha256?.toLowerCase(),
    };
    // A little longer than the PUT URL so a slow upload can still be finalized.
    const uploadToken = await this.jwt.signAsync(claims, { expiresIn: this.presignTtlSec + 600 });
    return { ...presigned, fileId, uploadToken };
  }

  /**
   * Step 2: check what actually landed in the bucket against the promise,
   * re-check permissions (they may have changed during the upload), then move
   * the object out of staging and record it. Idempotent per token.
   */
  async finalizeDirectUpload(auth: AuthContext, uploadToken: string): Promise<FilePayload> {
    let claims: UploadTokenPayload;
    try {
      claims = await this.jwt.verifyAsync<UploadTokenPayload>(uploadToken);
    } catch {
      throw new BadRequestException('Upload token is invalid or expired');
    }
    if (claims.typ !== 'upload' || claims.sub !== auth.userId || claims.acc !== auth.accountId) {
      throw new ForbiddenException('This upload belongs to someone else');
    }

    const [existing] = await this.db.select().from(files).where(eq(files.id, claims.fid)).limit(1);
    if (existing) return this.present(existing, await this.uploaderName(auth.userId));

    const { checksumSha256, sizeBytes } = await this.verifyStaged(claims);

    const resolved = await this.resolveTarget(auth, claims);
    const storageKey = this.finalKey(auth.accountId, claims.fid, claims.name);
    await this.storage.move(claims.key, storageKey);
    return this.insertRow(auth, resolved, {
      id: claims.fid,
      storageKey,
      fileName: claims.name || 'file',
      mimeType: claims.mime,
      sizeBytes,
      checksumSha256,
    });
  }

  /**
   * Checks a staged direct upload against its claims (size, type, and the
   * declared SHA-256 when one was given) and hashes it. Rejected bytes are
   * discarded. Shared with new-version direct uploads.
   */
  async verifyStaged(claims: { key: string; size: number; mime: string; sum?: string }): Promise<{ checksumSha256: string; sizeBytes: number }> {
    const stored = await this.storage.stat(claims.key);
    const problem = verifyDirectUpload({ sizeBytes: claims.size, mimeType: claims.mime }, stored);
    if (problem) {
      if (stored) await this.storage.delete(claims.key);
      throw new BadRequestException(problem);
    }
    const stream = await this.storage.read(claims.key);
    if (!stream) throw new BadRequestException('Upload not found — PUT the file to the upload URL before finalizing');
    const hashed = await sha256OfStream(stream);
    if (claims.sum && claims.sum !== hashed.sha256) {
      await this.storage.delete(claims.key);
      throw new BadRequestException('The uploaded bytes do not match the declared SHA-256 checksum');
    }
    return { checksumSha256: hashed.sha256, sizeBytes: stored!.sizeBytes };
  }

  /** Files attached to many updates at once, for update payloads. */
  async listForUpdates(updateIds: string[]): Promise<Map<string, FilePayload[]>> {
    const out = new Map<string, FilePayload[]>();
    if (updateIds.length === 0) return out;
    const locker = alias(userProfiles, 'locker');
    const rows = await this.db
      .select({ file: files, uploaderName: userProfiles.fullName, lockerName: locker.fullName })
      .from(files)
      .leftJoin(userProfiles, eq(files.uploadedByUserId, userProfiles.userId))
      .leftJoin(locker, eq(files.lockedByUserId, locker.userId))
      .where(inArray(files.updateId, updateIds))
      .orderBy(desc(files.createdAt));
    for (const r of rows) {
      const list = out.get(r.file.updateId!) ?? [];
      list.push(this.present(r.file, r.uploaderName ?? '', r.lockerName ?? ''));
      out.set(r.file.updateId!, list);
    }
    return out;
  }

  async listForItem(auth: AuthContext, itemId: string): Promise<FilePayload[]> {
    const locker = alias(userProfiles, 'locker');
    const rows = await this.db
      .select({
        file: files,
        uploaderName: userProfiles.fullName,
        lockerName: locker.fullName,
      })
      .from(files)
      .innerJoin(boards, eq(files.boardId, boards.id))
      .leftJoin(userProfiles, eq(files.uploadedByUserId, userProfiles.userId))
      .leftJoin(locker, eq(files.lockedByUserId, locker.userId))
      .where(and(eq(files.itemId, itemId), eq(boards.accountId, auth.accountId), this.boardAccess.visibleTo(auth)))
      .orderBy(desc(files.createdAt));
    // Documents in a Files column the caller may not see are hidden with the column.
    const boardId = rows[0]?.file.boardId;
    const hidden = boardId && rows.some((r) => r.file.columnId) ? await this.boardAccess.hiddenColumnIds(auth, boardId) : new Set<string>();
    return rows
      .filter((r) => !r.file.columnId || !hidden.has(r.file.columnId))
      .map((r) => this.present(r.file, r.uploaderName ?? '', r.lockerName ?? ''));
  }

  async remove(auth: AuthContext, fileId: string): Promise<{ ok: true }> {
    const [row] = await this.db.select().from(files).where(eq(files.id, fileId)).limit(1);
    if (!row) throw new NotFoundException('File not found');

    // Only the uploader or an account admin may delete — and an admin only
    // within their own account (profile assets have no board: uploader only).
    if (row.uploadedByUserId !== auth.userId && (auth.role !== 'admin' || !row.boardId)) {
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
    const versionKeys = await this.db
      .selectDistinct({ key: fileVersions.storageKey })
      .from(fileVersions)
      .where(eq(fileVersions.fileId, fileId));
    const keys = [...new Set([row.storageKey, ...versionKeys.map((v) => v.key)])];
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
    // The rows are gone either way (versions cascade); a failed blob delete only leaves an orphan.
    for (const key of keys) {
      await this.storage.delete(key).catch((err: unknown) => {
        this.logger.warn(`Could not delete stored object ${key} of file ${fileId}: ${String(err)}`);
      });
    }
    return { ok: true };
  }

  /** Unauthenticated by design — see the class comment. */
  async content(fileId: string): Promise<FileContent> {
    const [row] = await this.db.select().from(files).where(eq(files.id, fileId)).limit(1);
    if (!row) throw new NotFoundException('File not found');
    const headers = downloadHeaders(row.mimeType, row.fileName);

    const url = await this.storage.presignDownload(row.storageKey, headers);
    if (url) return { kind: 'redirect', url };

    const stream = await this.storage.read(row.storageKey);
    if (!stream) throw new NotFoundException('File content is missing');
    return { kind: 'stream', stream, headers };
  }

  /**
   * Resolves the board through the target so tenancy is enforced, and checks
   * the caller may write there. No target at all → a profile asset (avatar),
   * stored account-less.
   */
  async resolveTarget(auth: AuthContext, target: UploadTarget): Promise<ResolvedTarget> {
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

    if (boardId) {
      if (auth.role === 'viewer' || auth.role === 'guest') {
        throw new ForbiddenException('Your role cannot upload files');
      }
      // Attaching to an update is commenting (allowed in every permission
      // mode); attaching to an item edits it (assigned rows only, etc.).
      if (updateId) await this.boardAccess.assertWrite(auth, boardId, 'post_update');
      else await this.boardAccess.assertWrite(auth, boardId, 'edit_item', { itemId: itemId ?? undefined });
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
      const [full] = await this.db.select().from(columns).where(eq(columns.id, column.id)).limit(1);
      await this.ctx.assertColumnEditable(auth, full);
      const [owner] = await this.db.select({ parentItemId: items.parentItemId }).from(items).where(eq(items.id, itemId)).limit(1);
      const level = owner?.parentItemId ? 'subitems' : 'items';
      if (column.scope !== level) throw new BadRequestException(`That column belongs to the board's ${column.scope}`);
      columnId = column.id;
    }

    return { boardId, itemId, updateId, columnId };
  }

  /** `<accountId>/<fileId><ext>` — the extension only helps humans browsing the bucket, so it is sanitized hard. */
  private finalKey(accountId: string, fileId: string, originalName: string): string {
    const safeExt = extname(originalName ?? '')
      .replace(/[^A-Za-z0-9.]/g, '')
      .slice(0, 10);
    return objectKey(accountId, `${fileId}${safeExt}`);
  }

  private async insertRow(
    auth: AuthContext,
    target: ResolvedTarget,
    meta: { id: string; storageKey: string; fileName: string; mimeType: string; sizeBytes: number; checksumSha256: string },
  ): Promise<FilePayload> {
    let row: typeof files.$inferSelect;
    const versionId = randomUUID();
    try {
      row = await this.events.transaction(async (tx) => {
        const [inserted] = await tx
          .insert(files)
          .values({
            id: meta.id,
            boardId: target.boardId,
            itemId: target.itemId,
            updateId: target.updateId,
            columnId: target.columnId,
            uploadedByUserId: auth.userId,
            storageKey: meta.storageKey,
            fileName: meta.fileName,
            mimeType: meta.mimeType,
            sizeBytes: meta.sizeBytes,
            currentVersionId: versionId,
            currentVersionNumber: 1,
          })
          .returning();
        await tx.insert(fileVersions).values({
          id: versionId,
          fileId: inserted.id,
          versionNumber: 1,
          storageKey: meta.storageKey,
          fileName: meta.fileName,
          mimeType: meta.mimeType,
          sizeBytes: meta.sizeBytes,
          checksumSha256: meta.checksumSha256,
          uploadedByUserId: auth.userId,
        });
        const { boardId, itemId, updateId, columnId } = target;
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
    } catch (err) {
      // No row means nothing will ever reference the bytes — do not leak them.
      await this.storage.delete(meta.storageKey).catch(() => undefined);
      throw err;
    }

    return this.present(row, await this.uploaderName(auth.userId));
  }

  async uploaderName(userId: string): Promise<string> {
    const [profile] = await this.db
      .select({ fullName: userProfiles.fullName })
      .from(userProfiles)
      .where(eq(userProfiles.userId, userId))
      .limit(1);
    return profile?.fullName ?? '';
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

  present(row: typeof files.$inferSelect, uploadedByName: string, lockedByName = ''): FilePayload {
    const n = row.currentVersionNumber ?? 1;
    return {
      id: row.id,
      fileName: row.fileName,
      mimeType: row.mimeType,
      sizeBytes: row.sizeBytes,
      isImage: row.mimeType.startsWith('image/') || IMAGE_EXT.has(extname(row.fileName).toLowerCase()),
      // The stable URL serves the current version; `?v=` keeps caches from serving an older one.
      url: n > 1 ? `/v1/files/${row.id}/content?v=${n}` : `/v1/files/${row.id}/content`,
      uploadedByName,
      createdAt: row.createdAt.toISOString(),
      versionNumber: n,
      currentVersionId: row.currentVersionId ?? null,
      lock:
        row.lockedByUserId && isLockActive(row)
          ? { userId: row.lockedByUserId, userName: lockedByName, lockedAt: row.lockedAt!.toISOString(), expiresAt: row.lockExpiresAt!.toISOString() }
          : null,
    };
  }
}
