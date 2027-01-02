import type { Readable } from 'node:stream';
import type * as S3 from '@aws-sdk/client-s3';
import type { getSignedUrl as GetSignedUrl } from '@aws-sdk/s3-request-presigner';
import { objectKey, type DownloadHeaders, type PresignedUpload, type StorageDriver, type StoredObject } from './storage-driver';

export interface S3DriverConfig {
  bucket: string;
  region: string;
  endpoint?: string;
  accessKeyId?: string;
  secretAccessKey?: string;
  forcePathStyle: boolean;
  keyPrefix: string;
  presignTtlSec: number;
}

/** The slice of the AWS SDK the driver uses — injectable so tests can substitute a fake. */
export interface S3Sdk {
  client: Pick<S3.S3Client, 'send'>;
  commands: Pick<
    typeof S3,
    'PutObjectCommand' | 'GetObjectCommand' | 'HeadObjectCommand' | 'DeleteObjectCommand' | 'CopyObjectCommand'
  >;
  getSignedUrl: typeof GetSignedUrl;
}

/**
 * Loaded on first use so deployments on the local driver never pay for (or
 * need) the AWS SDK at runtime.
 */
export function loadS3Sdk(config: S3DriverConfig): S3Sdk {
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  const sdk = require('@aws-sdk/client-s3') as typeof S3;
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  const presigner = require('@aws-sdk/s3-request-presigner') as { getSignedUrl: typeof GetSignedUrl };
  const client = new sdk.S3Client({
    region: config.region,
    endpoint: config.endpoint,
    forcePathStyle: config.forcePathStyle,
    credentials:
      config.accessKeyId && config.secretAccessKey
        ? { accessKeyId: config.accessKeyId, secretAccessKey: config.secretAccessKey }
        : undefined,
    // Newer SDKs add CRC32 checksums to every request by default, which R2,
    // MinIO and presigned PUTs from plain HTTP clients do not all accept.
    requestChecksumCalculation: 'WHEN_REQUIRED',
    responseChecksumValidation: 'WHEN_REQUIRED',
  });
  return { client, commands: sdk, getSignedUrl: presigner.getSignedUrl };
}

function isNotFound(err: unknown): boolean {
  const e = err as { name?: string; $metadata?: { httpStatusCode?: number } };
  return e?.name === 'NotFound' || e?.name === 'NoSuchKey' || e?.$metadata?.httpStatusCode === 404;
}

/**
 * Any S3-compatible bucket — AWS S3, Cloudflare R2 (S3_ENDPOINT +
 * S3_REGION=auto), MinIO (S3_FORCE_PATH_STYLE=true).
 *
 * The bucket stays private. Downloads are short-lived presigned GETs whose
 * response headers (type, disposition, cache) are fixed by the API's serving
 * policy at signing time, so an object stored as `text/html` still downloads
 * as an opaque attachment. Uploads either pass through the API or go
 * straight to the bucket with a presigned PUT.
 */
export class S3StorageDriver implements StorageDriver {
  readonly kind = 's3' as const;
  private sdkInstance: S3Sdk | null;

  constructor(
    private readonly config: S3DriverConfig,
    sdk?: S3Sdk,
  ) {
    this.sdkInstance = sdk ?? null;
  }

  private get sdk(): S3Sdk {
    this.sdkInstance ??= loadS3Sdk(this.config);
    return this.sdkInstance;
  }

  /** The bucket key for a storage key — the configured prefix keeps environments apart in one bucket. */
  bucketKey(key: string): string {
    return objectKey(this.config.keyPrefix, key);
  }

  async put(key: string, body: Buffer, meta: { contentType: string }): Promise<void> {
    const { client, commands } = this.sdk;
    await client.send(
      new commands.PutObjectCommand({
        Bucket: this.config.bucket,
        Key: this.bucketKey(key),
        Body: body,
        ContentType: meta.contentType,
        ContentLength: body.length,
      }),
    );
  }

  async read(key: string): Promise<Readable | null> {
    const { client, commands } = this.sdk;
    try {
      const out = await client.send(new commands.GetObjectCommand({ Bucket: this.config.bucket, Key: this.bucketKey(key) }));
      return (out.Body as Readable | undefined) ?? null;
    } catch (err) {
      if (isNotFound(err)) return null;
      throw err;
    }
  }

  async stat(key: string): Promise<StoredObject | null> {
    const { client, commands } = this.sdk;
    try {
      const out = await client.send(new commands.HeadObjectCommand({ Bucket: this.config.bucket, Key: this.bucketKey(key) }));
      return { sizeBytes: Number(out.ContentLength ?? 0), contentType: out.ContentType ?? null };
    } catch (err) {
      if (isNotFound(err)) return null;
      throw err;
    }
  }

  async delete(key: string): Promise<void> {
    const { client, commands } = this.sdk;
    await client.send(new commands.DeleteObjectCommand({ Bucket: this.config.bucket, Key: this.bucketKey(key) }));
  }

  async move(from: string, to: string): Promise<void> {
    const { client, commands } = this.sdk;
    await client.send(
      new commands.CopyObjectCommand({
        Bucket: this.config.bucket,
        Key: this.bucketKey(to),
        // CopySource is `bucket/key`, URL-encoded per segment.
        CopySource: `${this.config.bucket}/${this.bucketKey(from).split('/').map(encodeURIComponent).join('/')}`,
        MetadataDirective: 'COPY',
      }),
    );
    await this.delete(from);
  }

  async presignDownload(key: string, headers: DownloadHeaders): Promise<string> {
    const { client, commands, getSignedUrl } = this.sdk;
    return getSignedUrl(
      client as S3.S3Client,
      new commands.GetObjectCommand({
        Bucket: this.config.bucket,
        Key: this.bucketKey(key),
        ResponseContentType: headers.contentType,
        ResponseContentDisposition: headers.contentDisposition,
        ResponseCacheControl: headers.cacheControl,
      }),
      { expiresIn: this.config.presignTtlSec },
    );
  }

  async presignUpload(key: string, meta: { contentType: string; sizeBytes: number }): Promise<PresignedUpload> {
    const { client, commands, getSignedUrl } = this.sdk;
    const expiresAt = new Date(Date.now() + this.config.presignTtlSec * 1000);
    // Content-Type is signed, so the bucket records exactly the declared
    // type; the size is verified with a HEAD when the upload is finalized.
    const url = await getSignedUrl(
      client as S3.S3Client,
      new commands.PutObjectCommand({ Bucket: this.config.bucket, Key: this.bucketKey(key), ContentType: meta.contentType }),
      { expiresIn: this.config.presignTtlSec, signableHeaders: new Set(['content-type']) },
    );
    return { url, method: 'PUT', headers: { 'Content-Type': meta.contentType }, expiresAt };
  }
}
