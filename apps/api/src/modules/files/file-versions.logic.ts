import { createHash } from 'node:crypto';
import { extname } from 'node:path';
import type { Readable } from 'node:stream';
import { objectKey } from './storage/storage-driver';

/**
 * Pure rules of file version history (numbering, checksums, check-out locks,
 * who may delete what). FileVersionsService applies them to rows.
 */

export const MAX_CHANGE_NOTE = 1000;

/** The number the next version gets: one past the highest that ever survived (current is always the highest). */
export function nextVersionNumber(existing: ReadonlyArray<number>): number {
  return existing.reduce((max, n) => (n > max ? n : max), 0) + 1;
}

/** Trimmed change note; blank → null. Throws a user-facing message when too long. */
export function normalizeChangeNote(note: string | null | undefined): string | null {
  const trimmed = (note ?? '').trim();
  if (!trimmed) return null;
  if (trimmed.length > MAX_CHANGE_NOTE) throw new RangeError(`Change notes are limited to ${MAX_CHANGE_NOTE} characters`);
  return trimmed;
}

export function sha256Hex(bytes: Buffer): string {
  return createHash('sha256').update(bytes).digest('hex');
}

/** SHA-256 and byte count of a stream (direct uploads are hashed from the bucket on finalize). */
export async function sha256OfStream(stream: Readable): Promise<{ sha256: string; sizeBytes: number }> {
  const hash = createHash('sha256');
  let sizeBytes = 0;
  for await (const chunk of stream) {
    const buf = typeof chunk === 'string' ? Buffer.from(chunk) : (chunk as Buffer);
    sizeBytes += buf.length;
    hash.update(buf);
  }
  return { sha256: hash.digest('hex'), sizeBytes };
}

export const SHA256_HEX = /^[0-9a-f]{64}$/;

/** `<accountId>/<fileId>/v/<versionId><ext>` — version 1 keeps the file's original key. */
export function versionObjectKey(accountId: string, fileId: string, versionId: string, fileName: string): string {
  const safeExt = extname(fileName ?? '')
    .replace(/[^A-Za-z0-9.]/g, '')
    .slice(0, 10);
  return objectKey(accountId, fileId, 'v', `${versionId}${safeExt}`);
}

export interface LockFields {
  lockedByUserId: string | null;
  lockedAt: Date | null;
  lockExpiresAt: Date | null;
}

/** A lock counts only while it has not lapsed; expiry needs no job. */
export function isLockActive(lock: LockFields, now: Date = new Date()): boolean {
  return !!lock.lockedByUserId && !!lock.lockExpiresAt && lock.lockExpiresAt.getTime() > now.getTime();
}

/** True when someone other than `userId` holds a live lock. */
export function lockedByOther(lock: LockFields, userId: string, now: Date = new Date()): boolean {
  return isLockActive(lock, now) && lock.lockedByUserId !== userId;
}

export function lockExpiry(now: Date, ttlMinutes: number): Date {
  return new Date(now.getTime() + ttlMinutes * 60_000);
}

/**
 * Why `actor` may not delete a version (null = allowed). The current version
 * is never deletable — restore another one first; otherwise the version's
 * uploader, a board owner or an account admin may.
 */
export function versionDeleteDenial(input: { isCurrent: boolean; isUploader: boolean; isManager: boolean }): string | null {
  if (input.isCurrent) return 'The current version cannot be deleted — restore another version first';
  if (!input.isUploader && !input.isManager) return 'Only the uploader of this version, a board owner or an admin can delete it';
  return null;
}
