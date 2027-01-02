import { createReadStream } from 'node:fs';
import { mkdir, rename, stat, unlink, writeFile } from 'node:fs/promises';
import { dirname, isAbsolute, relative, resolve } from 'node:path';
import type { Readable } from 'node:stream';
import type { PresignedUpload, StorageDriver, StoredObject } from './storage-driver';

/**
 * Today's behaviour: bytes on local disk under one root directory, streamed
 * back through the API. Right for development and a single long-running host
 * with a persistent volume; wrong for serverless (ephemeral /tmp) or more
 * than one instance (each would see only its own uploads).
 */
export class LocalStorageDriver implements StorageDriver {
  readonly kind = 'local' as const;

  constructor(readonly root: string) {}

  /** The content type is not kept on disk — the `files` row is the record of it. */
  async put(key: string, body: Buffer, _meta?: { contentType: string }): Promise<void> {
    const absolute = this.resolveKey(key);
    await mkdir(dirname(absolute), { recursive: true });
    await writeFile(absolute, body);
  }

  async read(key: string): Promise<Readable | null> {
    const absolute = this.resolveKey(key);
    if (!(await this.stat(key))) return null;
    return createReadStream(absolute);
  }

  async stat(key: string): Promise<StoredObject | null> {
    try {
      const info = await stat(this.resolveKey(key));
      return info.isFile() ? { sizeBytes: info.size, contentType: null } : null;
    } catch {
      return null;
    }
  }

  async delete(key: string): Promise<void> {
    await unlink(this.resolveKey(key)).catch(() => undefined);
  }

  async move(from: string, to: string): Promise<void> {
    const target = this.resolveKey(to);
    await mkdir(dirname(target), { recursive: true });
    await rename(this.resolveKey(from), target);
  }

  async presignDownload(): Promise<null> {
    return null;
  }

  async presignUpload(): Promise<PresignedUpload | null> {
    return null;
  }

  /**
   * Keys come from the database, but a key that climbs out of the root
   * (`../`) must never reach the filesystem — defence in depth against a
   * tampered row.
   */
  private resolveKey(key: string): string {
    const absolute = resolve(this.root, key);
    const rel = relative(this.root, absolute);
    if (!rel || rel.startsWith('..') || isAbsolute(rel)) {
      throw new Error(`Storage key escapes the upload root: ${key}`);
    }
    return absolute;
  }
}
