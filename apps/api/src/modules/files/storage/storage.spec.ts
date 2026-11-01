import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { Readable } from 'node:stream';
import { afterAll, describe, expect, it } from 'vitest';
import { validateEnv } from '../../../config/env';
import { LocalStorageDriver } from './local-storage.driver';
import { S3StorageDriver, type S3Sdk } from './s3-storage.driver';
import { createStorageDriver, DEFAULT_UPLOAD_DIR } from './storage.factory';
import { objectKey } from './storage-driver';

const base = {
  DATABASE_URL: 'postgres://dayflow:dayflow@127.0.0.1:5433/dayflow',
  JWT_SECRET: 'a-sufficiently-long-secret',
};

async function text(stream: Readable | null): Promise<string | null> {
  if (!stream) return null;
  const chunks: Buffer[] = [];
  for await (const chunk of stream) chunks.push(Buffer.from(chunk));
  return Buffer.concat(chunks).toString('utf8');
}

describe('createStorageDriver', () => {
  it('defaults to the local driver under <repo>/.uploads', () => {
    const driver = createStorageDriver(validateEnv(base));
    expect(driver.kind).toBe('local');
    expect((driver as LocalStorageDriver).root).toBe(DEFAULT_UPLOAD_DIR);
    expect(DEFAULT_UPLOAD_DIR.replace(/\\/g, '/')).toMatch(/\/\.uploads$/);
  });

  it('honours UPLOAD_DIR, and treats a blank one as unset', () => {
    const custom = join(tmpdir(), 'dayflow-uploads');
    expect((createStorageDriver(validateEnv({ ...base, UPLOAD_DIR: custom })) as LocalStorageDriver).root).toBe(custom);
    expect((createStorageDriver(validateEnv({ ...base, UPLOAD_DIR: '' })) as LocalStorageDriver).root).toBe(DEFAULT_UPLOAD_DIR);
  });

  it('selects S3 with the bucket settings from the environment', () => {
    const env = validateEnv({
      ...base,
      STORAGE_DRIVER: 's3',
      S3_BUCKET: 'dayflow-files',
      S3_ENDPOINT: 'https://acct.r2.cloudflarestorage.com',
      S3_KEY_PREFIX: '/prod/',
    });
    const driver = createStorageDriver(env);
    expect(driver.kind).toBe('s3');
    expect((driver as S3StorageDriver).bucketKey('acc/file.png')).toBe('prod/acc/file.png');
  });

  it('refuses S3 without a bucket', () => {
    expect(() => createStorageDriver({ ...validateEnv(base), STORAGE_DRIVER: 's3' })).toThrow(/S3_BUCKET/);
  });
});

describe('storage env validation', () => {
  it('defaults to local storage with a 5 minute presign lifetime', () => {
    const env = validateEnv(base);
    expect(env.STORAGE_DRIVER).toBe('local');
    expect(env.S3_REGION).toBe('auto');
    expect(env.S3_PRESIGN_TTL_SEC).toBe(300);
    expect(env.S3_DIRECT_UPLOADS).toBe(false);
  });

  it('treats blank values from a .env file as unset', () => {
    const env = validateEnv({ ...base, STORAGE_DRIVER: '', S3_ENDPOINT: '', S3_PRESIGN_TTL_SEC: '', SENTRY_DSN: '' });
    expect(env.STORAGE_DRIVER).toBe('local');
    expect(env.S3_ENDPOINT).toBeUndefined();
    expect(env.SENTRY_DSN).toBeUndefined();
  });

  it('requires a bucket for the S3 driver', () => {
    expect(() => validateEnv({ ...base, STORAGE_DRIVER: 's3' })).toThrow(/S3_BUCKET/);
  });

  it('requires access key id and secret together', () => {
    expect(() =>
      validateEnv({ ...base, STORAGE_DRIVER: 's3', S3_BUCKET: 'b', S3_ACCESS_KEY_ID: 'AKIA' }),
    ).toThrow(/S3_SECRET_ACCESS_KEY/);
  });

  it('rejects an unknown driver and a presign lifetime outside 30s–1h', () => {
    expect(() => validateEnv({ ...base, STORAGE_DRIVER: 'gcs' })).toThrow(/STORAGE_DRIVER/);
    expect(() => validateEnv({ ...base, S3_PRESIGN_TTL_SEC: '86400' })).toThrow(/S3_PRESIGN_TTL_SEC/);
  });
});

describe('objectKey', () => {
  it('joins with forward slashes on every platform and trims stray separators', () => {
    expect(objectKey('acc', 'f.png')).toBe('acc/f.png');
    expect(objectKey('', '/prod/', 'acc\\f.png')).toBe('prod/acc/f.png');
  });
});

describe('LocalStorageDriver', () => {
  const root = mkdtempSync(join(tmpdir(), 'dayflow-storage-spec-'));
  const driver = new LocalStorageDriver(root);
  afterAll(() => rmSync(root, { recursive: true, force: true }));

  it('round-trips bytes and reports their size', async () => {
    await driver.put('acc/a.txt', Buffer.from('hello'), { contentType: 'text/plain' });
    expect(await driver.stat('acc/a.txt')).toEqual({ sizeBytes: 5, contentType: null });
    expect(await text(await driver.read('acc/a.txt'))).toBe('hello');
  });

  it('returns null for missing objects and deletes idempotently', async () => {
    expect(await driver.read('acc/missing')).toBeNull();
    expect(await driver.stat('acc/missing')).toBeNull();
    await driver.delete('acc/missing');
  });

  it('moves objects between keys', async () => {
    await driver.put('pending/acc/x', Buffer.from('moved'), { contentType: 'text/plain' });
    await driver.move('pending/acc/x', 'acc/x.txt');
    expect(await driver.stat('pending/acc/x')).toBeNull();
    expect(await text(await driver.read('acc/x.txt'))).toBe('moved');
  });

  it('never serves or writes outside its root', async () => {
    await expect(driver.read('../../etc/passwd')).rejects.toThrow(/escapes/);
    await expect(driver.put('../evil', Buffer.from('x'), { contentType: 'text/plain' })).rejects.toThrow(/escapes/);
  });

  it('does not presign anything (bytes are served by the API)', async () => {
    expect(await driver.presignDownload()).toBeNull();
    expect(await driver.presignUpload()).toBeNull();
  });
});

describe('S3StorageDriver (mocked SDK)', () => {
  class Command {
    constructor(readonly input: Record<string, unknown>) {}
  }
  const make = (name: string) => ({ [name]: class extends Command {} })[name];
  const commands = {
    PutObjectCommand: make('PutObjectCommand'),
    GetObjectCommand: make('GetObjectCommand'),
    HeadObjectCommand: make('HeadObjectCommand'),
    DeleteObjectCommand: make('DeleteObjectCommand'),
    CopyObjectCommand: make('CopyObjectCommand'),
  };

  function setup(respond: (command: Command) => unknown = () => ({})) {
    const sent: Command[] = [];
    const signed: Array<{ command: Command; options: { expiresIn?: number; signableHeaders?: Set<string> } }> = [];
    const sdk = {
      client: {
        send: async (command: Command) => {
          sent.push(command);
          return respond(command);
        },
      },
      commands,
      getSignedUrl: async (_client: unknown, command: Command, options: { expiresIn?: number }) => {
        signed.push({ command, options });
        return `https://bucket.example/${String(command.input.Key)}?X-Amz-Signature=sig`;
      },
    } as unknown as S3Sdk;
    const driver = new S3StorageDriver(
      { bucket: 'files', region: 'auto', forcePathStyle: false, keyPrefix: 'prod', presignTtlSec: 120 },
      sdk,
    );
    return { driver, sent, signed };
  }

  it('puts objects under the key prefix with their content type', async () => {
    const { driver, sent } = setup();
    await driver.put('acc/f.png', Buffer.from('png'), { contentType: 'image/png' });
    expect(sent[0]).toBeInstanceOf(commands.PutObjectCommand);
    expect(sent[0].input).toMatchObject({ Bucket: 'files', Key: 'prod/acc/f.png', ContentType: 'image/png', ContentLength: 3 });
  });

  it('presigns downloads with the serving policy baked into the response headers', async () => {
    const { driver, signed } = setup();
    const url = await driver.presignDownload('acc/f.html', {
      contentType: 'application/octet-stream',
      contentDisposition: 'attachment; filename="f.html"',
      cacheControl: 'private, max-age=3600',
    });
    expect(url).toContain('prod/acc/f.html');
    expect(signed[0].command).toBeInstanceOf(commands.GetObjectCommand);
    expect(signed[0].command.input).toMatchObject({
      Key: 'prod/acc/f.html',
      ResponseContentType: 'application/octet-stream',
      ResponseContentDisposition: 'attachment; filename="f.html"',
    });
    expect(signed[0].options.expiresIn).toBe(120);
  });

  it('presigns uploads with a signed content type the client must echo', async () => {
    const { driver, signed } = setup();
    const ticket = await driver.presignUpload('pending/acc/id', { contentType: 'application/pdf', sizeBytes: 10 });
    expect(ticket.method).toBe('PUT');
    expect(ticket.headers).toEqual({ 'Content-Type': 'application/pdf' });
    expect(signed[0].command.input).toMatchObject({ Key: 'prod/pending/acc/id', ContentType: 'application/pdf' });
    expect([...(signed[0].options.signableHeaders ?? [])]).toContain('content-type');
    expect(ticket.expiresAt.getTime()).toBeGreaterThan(Date.now());
  });

  it('maps missing objects to null and surfaces other failures', async () => {
    const notFound = setup(() => {
      throw Object.assign(new Error('nope'), { name: 'NotFound', $metadata: { httpStatusCode: 404 } });
    });
    expect(await notFound.driver.stat('acc/x')).toBeNull();
    expect(await notFound.driver.read('acc/x')).toBeNull();

    const broken = setup(() => {
      throw Object.assign(new Error('denied'), { name: 'AccessDenied', $metadata: { httpStatusCode: 403 } });
    });
    await expect(broken.driver.stat('acc/x')).rejects.toThrow(/denied/);
  });

  it('reads size and type from HEAD', async () => {
    const { driver } = setup(() => ({ ContentLength: 42, ContentType: 'image/png' }));
    expect(await driver.stat('acc/x')).toEqual({ sizeBytes: 42, contentType: 'image/png' });
  });

  it('moves by server-side copy then delete, URL-encoding the source key', async () => {
    const { driver, sent } = setup();
    await driver.move('pending/acc/a b', 'acc/a b.png');
    expect(sent[0]).toBeInstanceOf(commands.CopyObjectCommand);
    expect(sent[0].input).toMatchObject({ Key: 'prod/acc/a b.png', CopySource: 'files/prod/pending/acc/a%20b' });
    expect(sent[1]).toBeInstanceOf(commands.DeleteObjectCommand);
    expect(sent[1].input).toMatchObject({ Key: 'prod/pending/acc/a b' });
  });
});
