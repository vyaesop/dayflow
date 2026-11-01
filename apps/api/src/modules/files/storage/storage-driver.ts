import type { Readable } from 'node:stream';

/** DI token for the active {@link StorageDriver}. */
export const STORAGE_DRIVER = Symbol('STORAGE_DRIVER');

export interface StoredObject {
  sizeBytes: number;
  /** As recorded by the store; null when it keeps none (local disk). */
  contentType: string | null;
}

/** Response headers a presigned download must force, whatever the object was stored with. */
export interface DownloadHeaders {
  contentType: string;
  contentDisposition: string;
  cacheControl: string;
}

export interface PresignedUpload {
  url: string;
  method: 'PUT';
  /** Headers the client must send verbatim — they are part of the signature. */
  headers: Record<string, string>;
  expiresAt: Date;
}

/**
 * Where file bytes live. Keys are always `/`-separated and relative to the
 * store's root (bucket prefix or upload directory); the database keeps the
 * key, never an absolute location, so a deployment can switch drivers by
 * copying objects across without rewriting rows.
 *
 * Drivers only move bytes. Authorization, size limits and the serving policy
 * (inline vs attachment) stay in FilesService/files.policy so they cannot
 * drift between drivers.
 */
export interface StorageDriver {
  readonly kind: 'local' | 's3';

  put(key: string, body: Buffer, meta: { contentType: string }): Promise<void>;

  /** A byte stream, or null when the object does not exist. */
  read(key: string): Promise<Readable | null>;

  stat(key: string): Promise<StoredObject | null>;

  /** Idempotent: deleting a missing object is not an error. */
  delete(key: string): Promise<void>;

  /** Server-side move (used to promote a direct upload out of its staging key). */
  move(from: string, to: string): Promise<void>;

  /**
   * A short-lived URL the client can GET directly, with response headers
   * forced to `headers`. Null when the driver serves bytes through the API.
   */
  presignDownload(key: string, headers: DownloadHeaders): Promise<string | null>;

  /** A short-lived URL the client can PUT the bytes to. Null when unsupported. */
  presignUpload(key: string, meta: { contentType: string; sizeBytes: number }): Promise<PresignedUpload | null>;
}

/** Joins key segments with `/` regardless of platform (path.join would use `\` on Windows). */
export function objectKey(...segments: string[]): string {
  return segments
    .map((s) => s.replace(/\\/g, '/').replace(/^\/+|\/+$/g, ''))
    .filter(Boolean)
    .join('/');
}
