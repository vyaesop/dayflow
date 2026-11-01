import { join, resolve } from 'node:path';
import type { Env } from '../../../config/env';
import { LocalStorageDriver } from './local-storage.driver';
import { S3StorageDriver, type S3Sdk } from './s3-storage.driver';
import type { StorageDriver } from './storage-driver';

/** `<repo>/.uploads` — the historical default, kept so existing dev uploads still resolve. */
export const DEFAULT_UPLOAD_DIR = resolve(join(__dirname, '..', '..', '..', '..', '..', '..', '.uploads'));

export type StorageEnv = Pick<
  Env,
  | 'STORAGE_DRIVER'
  | 'UPLOAD_DIR'
  | 'S3_BUCKET'
  | 'S3_REGION'
  | 'S3_ENDPOINT'
  | 'S3_ACCESS_KEY_ID'
  | 'S3_SECRET_ACCESS_KEY'
  | 'S3_FORCE_PATH_STYLE'
  | 'S3_KEY_PREFIX'
  | 'S3_PRESIGN_TTL_SEC'
>;

/**
 * Picks the storage driver from the environment. The env schema has already
 * guaranteed S3_BUCKET when STORAGE_DRIVER=s3; the check here only protects
 * callers that build a StorageEnv by hand.
 */
export function createStorageDriver(env: StorageEnv, options: { s3Sdk?: S3Sdk } = {}): StorageDriver {
  if (env.STORAGE_DRIVER === 's3') {
    if (!env.S3_BUCKET) throw new Error('STORAGE_DRIVER=s3 requires S3_BUCKET');
    return new S3StorageDriver(
      {
        bucket: env.S3_BUCKET,
        region: env.S3_REGION,
        endpoint: env.S3_ENDPOINT,
        accessKeyId: env.S3_ACCESS_KEY_ID,
        secretAccessKey: env.S3_SECRET_ACCESS_KEY,
        forcePathStyle: env.S3_FORCE_PATH_STYLE,
        keyPrefix: env.S3_KEY_PREFIX,
        presignTtlSec: env.S3_PRESIGN_TTL_SEC,
      },
      options.s3Sdk,
    );
  }
  return new LocalStorageDriver(resolve(env.UPLOAD_DIR ?? DEFAULT_UPLOAD_DIR));
}
