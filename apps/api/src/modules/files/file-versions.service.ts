import {
  BadRequestException,
  ForbiddenException,
  HttpException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { and, desc, eq, sql } from 'drizzle-orm';
import { randomUUID } from 'node:crypto';
import { Database, DRIZZLE, type Tx } from '../../db/db.module';
import { activityLog, boards, files, fileVersions, userProfiles } from '../../db/schema';
import type { AuthContext } from '../../common/auth-context';
import type { Env } from '../../config/env';
import { BoardAccessService } from '../access/board-access.service';
import { EventsService } from '../events/events.service';
import { AuditService } from '../security/audit.service';
import { downloadHeaders, MAX_UPLOAD_BYTES, normalizeMime } from './files.policy';
import { FilesService, type DirectUploadTicket, type FileContent, type FilePayload, type UploadTarget } from './files.service';
import {
  isLockActive,
  lockedByOther,
  lockExpiry,
  nextVersionNumber,
  normalizeChangeNote,
  sha256Hex,
  versionDeleteDenial,
  versionObjectKey,
} from './file-versions.logic';
import { objectKey, STORAGE_DRIVER, type StorageDriver } from './storage/storage-driver';

type FileRow = typeof files.$inferSelect;
type VersionRow = typeof fileVersions.$inferSelect;

export interface FileVersionPayload {
  id: string;
  fileId: string;
  versionNumber: number;
  fileName: string;
  mimeType: string;
  sizeBytes: number;
  checksumSha256: string | null;
  uploadedByUserId: string | null;
  uploadedByName: string;
  changeNote: string | null;
  restoredFromVersionNumber: number | null;
  isCurrent: boolean;
  /** Immutable capability URL for this version's bytes (same serving policy as the file URL). */
  url: string;
  createdAt: string;
}

export interface FileVersionsList {
  file: FilePayload;
  versions: FileVersionPayload[];
}

/** Claims of a direct upload that becomes a new version of `file`. */
interface VersionUploadClaims {
  typ: 'upload_version';
  sub: string;
  acc: string;
  file: string;
  vid: string;
  key: string;
  name: string;
  mime: string;
  size: number;
  note: string | null;
  sum?: string;
}

function locked(file: FileRow, lockerName = ''): HttpException {
  return new HttpException(
    {
      statusCode: 423,
      error: 'Locked',
      code: 'file_locked',
      message: `${lockerName || 'Someone'} has this file checked out until ${file.lockExpiresAt!.toISOString()}`,
      lockedByUserId: file.lockedByUserId,
      lockExpiresAt: file.lockExpiresAt!.toISOString(),
    },
    423,
  );
}

/**
 * Document version history on top of `files` (docs/api/file-versions.md).
 * The `files` row is the stable logical document every cell, update and
 * attachment references; each upload appends a `file_versions` row and moves
 * the file's current-version pointer (its storage key, name, type and size
 * mirror the current version, so every existing reader keeps working).
 *
 * Access follows the file: the board must be visible (and writable for
 * changes, under the board's permission mode), and a document in a Files
 * column the caller may not see does not exist for them.
 */
@Injectable()
export class FileVersionsService {
  private readonly logger = new Logger('FileVersions');
  private readonly lockTtlMinutes: number;
  private readonly presignTtlSec: number;
  private readonly directUploads: boolean;

  constructor(
    @Inject(DRIZZLE) private readonly db: Database,
    @Inject(STORAGE_DRIVER) private readonly storage: StorageDriver,
    private readonly files: FilesService,
    private readonly boardAccess: BoardAccessService,
    private readonly events: EventsService,
    private readonly audit: AuditService,
    private readonly jwt: JwtService,
    config: ConfigService<Env, true>,
  ) {
    this.lockTtlMinutes = config.get('FILE_LOCK_TTL_MINUTES', { infer: true }) ?? 240;
    this.presignTtlSec = config.get('S3_PRESIGN_TTL_SEC', { infer: true }) ?? 300;
    this.directUploads = config.get('S3_DIRECT_UPLOADS', { infer: true }) === true && storage.kind === 's3';
  }

  // ---------------------------------------------------------------- reads

  async list(auth: AuthContext, fileId: string): Promise<FileVersionsList> {
    const file = await this.visibleFile(auth, fileId);
    const rows = await this.db
      .select({ version: fileVersions, uploaderName: userProfiles.fullName })
      .from(fileVersions)
      .leftJoin(userProfiles, eq(fileVersions.uploadedByUserId, userProfiles.userId))
      .where(eq(fileVersions.fileId, file.id))
      .orderBy(desc(fileVersions.versionNumber));
    return {
      file: await this.presentFile(file),
      versions: rows.map((r) => this.presentVersion(r.version, r.uploaderName ?? '', file)),
    };
  }

  /** Unauthenticated capability URL, like GET /files/:id/content (both ids must match). */
  async content(fileId: string, versionId: string): Promise<FileContent> {
    const [row] = await this.db
      .select()
      .from(fileVersions)
      .where(and(eq(fileVersions.id, versionId), eq(fileVersions.fileId, fileId)))
      .limit(1);
    if (!row) throw new NotFoundException('File version not found');
    const headers = downloadHeaders(row.mimeType, row.fileName);
    const url = await this.storage.presignDownload(row.storageKey, headers);
    if (url) return { kind: 'redirect', url };
    const stream = await this.storage.read(row.storageKey);
    if (!stream) throw new NotFoundException('File content is missing');
    return { kind: 'stream', stream, headers };
  }

  /** Stored bytes per account (admins): every version counts, a restored version shares its source's object. */
  async storageUsage(auth: AuthContext): Promise<{ accountId: string; files: number; versions: number; storedBytes: number; versionBytes: number }> {
    if (auth.role !== 'admin') throw new ForbiddenException('Only admins can see storage usage');
    const result = await this.db.execute<{ files: string; versions: string; version_bytes: string | null; stored_bytes: string | null }>(sql`
      with v as (
        select v.file_id, v.storage_key, v.size_bytes
        from ${fileVersions} v
        join ${files} f on f.id = v.file_id
        join ${boards} b on b.id = f.board_id
        where b.account_id = ${auth.accountId}
      )
      select count(distinct file_id) as files,
             count(*) as versions,
             sum(size_bytes) as version_bytes,
             (select sum(size_bytes) from (select distinct on (storage_key) storage_key, size_bytes from v) d) as stored_bytes
      from v`);
    const r = result.rows[0];
    return {
      accountId: auth.accountId,
      files: Number(r?.files ?? 0),
      versions: Number(r?.versions ?? 0),
      storedBytes: Number(r?.stored_bytes ?? 0),
      versionBytes: Number(r?.version_bytes ?? 0),
    };
  }

  // ---------------------------------------------------------------- new versions

  async upload(
    auth: AuthContext,
    fileId: string,
    file: { originalname: string; mimetype: string; size: number; buffer: Buffer },
    changeNote?: string | null,
  ): Promise<FileVersionsList> {
    if (!file?.buffer?.length) throw new BadRequestException('No file received');
    if (file.size > MAX_UPLOAD_BYTES) throw new BadRequestException('Files are limited to 15MB');
    const note = this.note(changeNote);
    const current = await this.writableFile(auth, fileId);
    this.assertUnlocked(current, auth);

    const versionId = randomUUID();
    const fileName = file.originalname || current.fileName;
    const mimeType = file.mimetype || 'application/octet-stream';
    const storageKey = versionObjectKey(auth.accountId, current.id, versionId, fileName);
    await this.storage.put(storageKey, file.buffer, { contentType: mimeType });
    try {
      await this.append(auth, current.id, {
        id: versionId,
        storageKey,
        fileName,
        mimeType,
        sizeBytes: file.size,
        checksumSha256: sha256Hex(file.buffer),
        changeNote: note,
        restoredFromVersionNumber: null,
      });
    } catch (err) {
      await this.storage.delete(storageKey).catch(() => undefined);
      throw err;
    }
    return this.list(auth, current.id);
  }

  /** Step 1 of a direct-to-bucket new version (same verification as file direct uploads). */
  async createDirectUpload(
    auth: AuthContext,
    fileId: string,
    request: { fileName: string; mimeType: string; sizeBytes: number; changeNote?: string | null; sha256?: string },
  ): Promise<DirectUploadTicket> {
    if (!this.directUploads) throw new NotFoundException('Direct uploads are not enabled on this server');
    if (request.sizeBytes <= 0) throw new BadRequestException('The file is empty');
    if (request.sizeBytes > MAX_UPLOAD_BYTES) throw new BadRequestException('Files are limited to 15MB');
    const note = this.note(request.changeNote);
    const current = await this.writableFile(auth, fileId);
    this.assertUnlocked(current, auth);

    const versionId = randomUUID();
    const mimeType = normalizeMime(request.mimeType) || 'application/octet-stream';
    const stagingKey = objectKey('pending', auth.accountId, versionId);
    const presigned = await this.storage.presignUpload(stagingKey, { contentType: mimeType, sizeBytes: request.sizeBytes });
    if (!presigned) throw new NotFoundException('Direct uploads are not enabled on this server');
    const claims: VersionUploadClaims = {
      typ: 'upload_version',
      sub: auth.userId,
      acc: auth.accountId,
      file: current.id,
      vid: versionId,
      key: stagingKey,
      name: request.fileName,
      mime: mimeType,
      size: request.sizeBytes,
      note,
      sum: request.sha256?.toLowerCase(),
    };
    const uploadToken = await this.jwt.signAsync(claims, { expiresIn: this.presignTtlSec + 600 });
    return { ...presigned, fileId: current.id, uploadToken };
  }

  /** Step 2: verify size/type/checksum of what landed, re-check access and the lock, then append. Idempotent. */
  async finalizeDirectUpload(auth: AuthContext, fileId: string, uploadToken: string): Promise<FileVersionsList> {
    let claims: VersionUploadClaims;
    try {
      claims = await this.jwt.verifyAsync<VersionUploadClaims>(uploadToken);
    } catch {
      throw new BadRequestException('Upload token is invalid or expired');
    }
    if (claims.typ !== 'upload_version' || claims.file !== fileId) throw new BadRequestException('Upload token is invalid or expired');
    if (claims.sub !== auth.userId || claims.acc !== auth.accountId) throw new ForbiddenException('This upload belongs to someone else');

    const [existing] = await this.db.select({ id: fileVersions.id }).from(fileVersions).where(eq(fileVersions.id, claims.vid)).limit(1);
    if (existing) return this.list(auth, fileId);

    const { checksumSha256, sizeBytes } = await this.files.verifyStaged(claims);
    const current = await this.writableFile(auth, fileId);
    this.assertUnlocked(current, auth);
    const storageKey = versionObjectKey(auth.accountId, current.id, claims.vid, claims.name);
    await this.storage.move(claims.key, storageKey);
    try {
      await this.append(auth, current.id, {
        id: claims.vid,
        storageKey,
        fileName: claims.name || current.fileName,
        mimeType: claims.mime,
        sizeBytes,
        checksumSha256,
        changeNote: claims.note,
        restoredFromVersionNumber: null,
      });
    } catch (err) {
      await this.storage.delete(storageKey).catch(() => undefined);
      throw err;
    }
    return this.list(auth, fileId);
  }

  /** Restores `versionId` as a new current version (history is never rewritten; the object is shared). */
  async restore(auth: AuthContext, fileId: string, versionId: string, changeNote?: string | null): Promise<FileVersionsList> {
    const note = this.note(changeNote);
    const current = await this.writableFile(auth, fileId);
    this.assertUnlocked(current, auth);
    const source = await this.versionOf(current.id, versionId);
    if (source.id === current.currentVersionId) throw new BadRequestException('That version is already the current version');
    await this.append(auth, current.id, {
      id: randomUUID(),
      storageKey: source.storageKey,
      fileName: source.fileName,
      mimeType: source.mimeType,
      sizeBytes: source.sizeBytes,
      checksumSha256: source.checksumSha256,
      changeNote: note,
      restoredFromVersionNumber: source.versionNumber,
    });
    return this.list(auth, fileId);
  }

  // ---------------------------------------------------------------- notes, deletes

  async updateNote(auth: AuthContext, fileId: string, versionId: string, changeNote: string | null): Promise<FileVersionPayload> {
    const note = this.note(changeNote);
    const file = await this.visibleFile(auth, fileId);
    const version = await this.versionOf(file.id, versionId);
    const manager = file.boardId ? await this.boardAccess.isManager(auth, file.boardId) : false;
    if (!manager) {
      if (version.uploadedByUserId !== auth.userId) throw new ForbiddenException('Only the uploader of this version, a board owner or an admin can edit its note');
      await this.writableFile(auth, fileId);
    }
    const [updated] = await this.db.update(fileVersions).set({ changeNote: note }).where(eq(fileVersions.id, version.id)).returning();
    return this.presentVersion(updated, await this.files.uploaderName(updated.uploadedByUserId ?? ''), file);
  }

  async deleteVersion(auth: AuthContext, fileId: string, versionId: string): Promise<{ ok: true }> {
    const file = await this.visibleFile(auth, fileId);
    const version = await this.versionOf(file.id, versionId);
    const isManager = file.boardId ? await this.boardAccess.isManager(auth, file.boardId) : false;
    const isUploader = version.uploadedByUserId === auth.userId;
    const denial = versionDeleteDenial({ isCurrent: version.id === file.currentVersionId, isUploader, isManager });
    if (denial) {
      if (version.id === file.currentVersionId) throw new BadRequestException(denial);
      throw new ForbiddenException(denial);
    }
    if (!isManager) await this.writableFile(auth, fileId);

    await this.db.transaction(async (tx) => {
      // Re-check under the row lock: a concurrent restore may have made it current.
      const [locked] = await tx.select().from(files).where(eq(files.id, file.id)).for('update');
      if (!locked) throw new NotFoundException('File not found');
      if (locked.currentVersionId === version.id) throw new BadRequestException('The current version cannot be deleted — restore another version first');
      await tx.delete(fileVersions).where(eq(fileVersions.id, version.id));
      await this.audit.record(
        auth,
        {
          action: 'file.version_deleted',
          targetType: 'file',
          targetId: file.id,
          metadata: {
            versionId: version.id,
            versionNumber: version.versionNumber,
            fileName: version.fileName,
            sizeBytes: version.sizeBytes,
            uploadedByUserId: version.uploadedByUserId,
            boardId: file.boardId,
          },
        },
        tx,
      );
    });
    // Restored versions share objects: only delete bytes nothing references any more.
    const [shared] = await this.db
      .select({ n: sql<number>`count(*)::int` })
      .from(fileVersions)
      .where(eq(fileVersions.storageKey, version.storageKey));
    if (!shared?.n) {
      await this.storage.delete(version.storageKey).catch((err: unknown) => {
        this.logger.warn(`Could not delete stored object of version ${version.id}: ${String(err)}`);
      });
    }
    return { ok: true };
  }

  // ---------------------------------------------------------------- check-out lock

  async checkout(auth: AuthContext, fileId: string): Promise<FilePayload> {
    const file = await this.writableFile(auth, fileId);
    await this.db.transaction(async (tx) => {
      const [row] = await tx.select().from(files).where(eq(files.id, file.id)).for('update');
      if (!row) throw new NotFoundException('File not found');
      if (lockedByOther(row, auth.userId)) throw locked(row, await this.files.uploaderName(row.lockedByUserId!));
      const now = new Date();
      await tx
        .update(files)
        .set({
          lockedByUserId: auth.userId,
          // Re-checking out extends the lock but keeps when it was first taken.
          lockedAt: isLockActive(row, now) ? row.lockedAt : now,
          lockExpiresAt: lockExpiry(now, this.lockTtlMinutes),
        })
        .where(eq(files.id, file.id));
    });
    return this.presentFile(await this.fileRow(file.id));
  }

  /** The holder releases; a board owner or admin may break someone else's lock (audited). */
  async release(auth: AuthContext, fileId: string): Promise<FilePayload> {
    const file = await this.visibleFile(auth, fileId);
    if (isLockActive(file) && file.lockedByUserId !== auth.userId) {
      const isManager = file.boardId ? await this.boardAccess.isManager(auth, file.boardId) : false;
      if (!isManager) throw new ForbiddenException('Only the person who checked this file out, a board owner or an admin can release it');
      await this.db.transaction(async (tx) => {
        await tx.update(files).set({ lockedByUserId: null, lockedAt: null, lockExpiresAt: null }).where(eq(files.id, file.id));
        await this.audit.record(
          auth,
          {
            action: 'file.lock_broken',
            targetType: 'file',
            targetId: file.id,
            metadata: { lockedByUserId: file.lockedByUserId, lockedAt: file.lockedAt?.toISOString() ?? null, boardId: file.boardId },
          },
          tx,
        );
      });
    } else if (file.lockedByUserId) {
      await this.db.update(files).set({ lockedByUserId: null, lockedAt: null, lockExpiresAt: null }).where(eq(files.id, file.id));
    }
    return this.presentFile(await this.fileRow(file.id));
  }

  // ---------------------------------------------------------------- internals

  /**
   * Appends a version and makes it current, atomically: the file row is
   * locked so concurrent uploads get distinct numbers, and the check-out
   * lock is re-checked under that row lock.
   */
  private async append(
    auth: AuthContext,
    fileId: string,
    v: Omit<VersionRow, 'fileId' | 'versionNumber' | 'uploadedByUserId' | 'createdAt'>,
  ): Promise<void> {
    await this.events.transaction(async (tx: Tx) => {
      const [file] = await tx.select().from(files).where(eq(files.id, fileId)).for('update');
      if (!file) throw new NotFoundException('File not found');
      this.assertUnlocked(file, auth);
      const numbers = await tx.select({ n: fileVersions.versionNumber }).from(fileVersions).where(eq(fileVersions.fileId, fileId));
      const versionNumber = nextVersionNumber([...numbers.map((r) => r.n), file.currentVersionNumber]);
      await tx.insert(fileVersions).values({ ...v, fileId, versionNumber, uploadedByUserId: auth.userId });
      await tx
        .update(files)
        .set({
          currentVersionId: v.id,
          currentVersionNumber: versionNumber,
          storageKey: v.storageKey,
          fileName: v.fileName,
          mimeType: v.mimeType,
          sizeBytes: v.sizeBytes,
        })
        .where(eq(files.id, fileId));
      if (!file.boardId) return;
      const restored = v.restoredFromVersionNumber !== null;
      const base = {
        fileId,
        versionId: v.id,
        versionNumber,
        itemId: file.itemId,
        updateId: file.updateId,
        columnId: file.columnId,
        fileName: v.fileName,
        sizeBytes: v.sizeBytes,
        changeNote: v.changeNote,
      };
      await tx.insert(activityLog).values({
        boardId: file.boardId,
        itemId: file.itemId,
        actorUserId: auth.userId,
        event: restored ? 'file_version_restored' : 'file_version_added',
        payload: { ...base, ...(restored ? { restoredFromVersionNumber: v.restoredFromVersionNumber } : {}) },
      });
      if (restored) {
        await this.events.record(tx, auth, {
          type: 'file.version_restored',
          boardId: file.boardId,
          itemId: file.itemId,
          payload: { ...base, restoredFromVersionNumber: v.restoredFromVersionNumber! },
        });
      } else {
        await this.events.record(tx, auth, { type: 'file.version_added', boardId: file.boardId, itemId: file.itemId, payload: base });
      }
    });
  }

  private note(note: string | null | undefined): string | null {
    try {
      return normalizeChangeNote(note);
    } catch (err) {
      throw new BadRequestException((err as Error).message);
    }
  }

  private assertUnlocked(file: FileRow, auth: AuthContext): void {
    if (lockedByOther(file, auth.userId)) throw locked(file);
  }

  private async fileRow(fileId: string): Promise<FileRow> {
    const [row] = await this.db.select().from(files).where(eq(files.id, fileId)).limit(1);
    if (!row) throw new NotFoundException('File not found');
    return row;
  }

  /**
   * The file as the caller may see it: on a board they can see, not in a
   * Files column hidden from them. Profile assets (no board) have no shared
   * history: only their uploader sees them.
   */
  private async visibleFile(auth: AuthContext, fileId: string): Promise<FileRow> {
    const [row] = await this.db.select().from(files).where(eq(files.id, fileId)).limit(1);
    if (!row) throw new NotFoundException('File not found');
    if (!row.boardId) {
      if (row.uploadedByUserId !== auth.userId) throw new NotFoundException('File not found');
      return row;
    }
    const [board] = await this.db
      .select({ id: boards.id })
      .from(boards)
      .where(and(eq(boards.id, row.boardId), eq(boards.accountId, auth.accountId), this.boardAccess.visibleTo(auth)))
      .limit(1);
    if (!board) throw new NotFoundException('File not found');
    if (row.columnId && (await this.boardAccess.hiddenColumnIds(auth, row.boardId)).has(row.columnId)) {
      throw new NotFoundException('File not found');
    }
    return row;
  }

  /** Visible, and the caller may change it — the same checks as attaching it in the first place. */
  private async writableFile(auth: AuthContext, fileId: string): Promise<FileRow> {
    const row = await this.visibleFile(auth, fileId);
    if (!row.boardId) throw new BadRequestException('Profile photos have no version history');
    const target: UploadTarget = row.updateId
      ? { updateId: row.updateId }
      : { itemId: row.itemId ?? undefined, columnId: row.columnId ?? undefined };
    await this.files.resolveTarget(auth, target);
    return row;
  }

  private async versionOf(fileId: string, versionId: string): Promise<VersionRow> {
    const [version] = await this.db
      .select()
      .from(fileVersions)
      .where(and(eq(fileVersions.id, versionId), eq(fileVersions.fileId, fileId)))
      .limit(1);
    if (!version) throw new NotFoundException('File version not found');
    return version;
  }

  private async presentFile(row: FileRow): Promise<FilePayload> {
    const lockName = row.lockedByUserId && isLockActive(row) ? await this.files.uploaderName(row.lockedByUserId) : '';
    return this.files.present(row, await this.files.uploaderName(row.uploadedByUserId), lockName);
  }

  private presentVersion(v: VersionRow, uploadedByName: string, file: FileRow): FileVersionPayload {
    return {
      id: v.id,
      fileId: v.fileId,
      versionNumber: v.versionNumber,
      fileName: v.fileName,
      mimeType: v.mimeType,
      sizeBytes: v.sizeBytes,
      checksumSha256: v.checksumSha256,
      uploadedByUserId: v.uploadedByUserId,
      uploadedByName,
      changeNote: v.changeNote,
      restoredFromVersionNumber: v.restoredFromVersionNumber,
      isCurrent: v.id === file.currentVersionId,
      url: `/v1/files/${v.fileId}/versions/${v.id}/content`,
      createdAt: v.createdAt.toISOString(),
    };
  }
}
