/**
 * The S3 driver end to end: a real S3-compatible server (s3rver, in process,
 * no Docker) and an API process configured with STORAGE_DRIVER=s3, talking
 * through the real AWS SDK — uploads, presigned redirects, direct uploads.
 */
import { HeadObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { createHash } from 'node:crypto';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import S3rver from 's3rver';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { addMember, signup, type Session } from './client';
import { boardWithItem, callAt, PNG_1PX, uploadMultipart } from './files-helpers';
import { spawnApi, type SpawnedApi } from './spawn-api';

const BUCKET = 'dayflow-int';
const PREFIX = 'int';

describe('files on the S3 storage driver', () => {
  let dir: string;
  let s3rver: S3rver;
  let api: SpawnedApi;
  let s3: S3Client;
  let alice: Session;
  let itemId: string;

  beforeAll(async () => {
    dir = mkdtempSync(join(tmpdir(), 'dayflow-s3-'));
    s3rver = new S3rver({ address: '127.0.0.1', port: 0, silent: true, directory: dir, configureBuckets: [{ name: BUCKET }] });
    const { port } = await s3rver.run();
    const endpoint = `http://127.0.0.1:${port}`;
    s3 = new S3Client({
      region: 'us-east-1',
      endpoint,
      forcePathStyle: true,
      credentials: { accessKeyId: 'S3RVER', secretAccessKey: 'S3RVER' },
    });
    api = await spawnApi({
      STORAGE_DRIVER: 's3',
      S3_BUCKET: BUCKET,
      S3_ENDPOINT: endpoint,
      S3_REGION: 'us-east-1',
      S3_ACCESS_KEY_ID: 'S3RVER',
      S3_SECRET_ACCESS_KEY: 'S3RVER',
      S3_FORCE_PATH_STYLE: 'true',
      S3_KEY_PREFIX: PREFIX,
      S3_DIRECT_UPLOADS: 'true',
      S3_PRESIGN_TTL_SEC: '120',
    });
    // Tokens are minted by the shared API; the S3 API shares its database and secret.
    alice = await signup();
    ({ itemId } = await boardWithItem(alice));
  });

  afterAll(async () => {
    await api?.stop('SIGKILL');
    await s3rver?.close();
    if (dir) rmSync(dir, { recursive: true, force: true });
  });

  async function head(key: string): Promise<{ size: number; type?: string } | null> {
    try {
      const out = await s3.send(new HeadObjectCommand({ Bucket: BUCKET, Key: key }));
      return { size: Number(out.ContentLength), type: out.ContentType };
    } catch {
      return null;
    }
  }

  it('uploads into the bucket and redirects downloads to a presigned URL with the serving policy', async () => {
    const html = Buffer.from('<script>alert(1)</script>');
    const up = await uploadMultipart(api.url, alice.accessToken, '/v1/files', { name: 'evil.html', type: 'text/html', bytes: html }, { itemId });
    expect(up.status).toBe(201);
    expect(await head(`${PREFIX}/${alice.accountId}/${up.body.id}.html`)).toMatchObject({ size: html.length });

    const redirect = await fetch(`${api.url}${up.body.url}`, { redirect: 'manual' });
    expect(redirect.status).toBe(302);
    expect(redirect.headers.get('x-content-type-options')).toBe('nosniff');
    expect(redirect.headers.get('cache-control')).toBe('private, no-store');
    const location = redirect.headers.get('location')!;
    expect(location).toContain('X-Amz-Signature=');
    expect(location).toContain('X-Amz-Expires=120');

    const bytes = await fetch(location);
    expect(bytes.status).toBe(200);
    expect(bytes.headers.get('content-type')).toBe('application/octet-stream');
    expect(bytes.headers.get('content-disposition')).toBe('attachment; filename="evil.html"');
    expect(Buffer.from(await bytes.arrayBuffer()).equals(html)).toBe(true);
  });

  it('keeps allowlisted images inline through the presigned URL', async () => {
    const up = await uploadMultipart(api.url, alice.accessToken, '/v1/files', { name: 'dot.png', type: 'image/png', bytes: PNG_1PX }, { itemId });
    expect(up.status).toBe(201);
    const bytes = await fetch(`${api.url}${up.body.url}`); // follows the redirect
    expect(bytes.status).toBe(200);
    expect(bytes.headers.get('content-type')).toBe('image/png');
    expect(bytes.headers.get('content-disposition')).toMatch(/^inline;/);
  });

  it('accepts a direct upload once size and type are verified', async () => {
    const pdf = Buffer.from('%PDF-1.4 direct upload body');
    const ticket = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads', {
      fileName: 'spec.pdf',
      mimeType: 'application/pdf',
      sizeBytes: pdf.length,
      itemId,
    });
    expect(ticket.status).toBe(201);
    expect(ticket.body).toMatchObject({ method: 'PUT', headers: { 'Content-Type': 'application/pdf' } });

    const put = await fetch(ticket.body.url, { method: 'PUT', headers: ticket.body.headers, body: pdf });
    expect(put.status).toBe(200);

    const done = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: ticket.body.uploadToken });
    expect(done.status).toBe(201);
    expect(done.body).toMatchObject({ id: ticket.body.fileId, fileName: 'spec.pdf', mimeType: 'application/pdf', sizeBytes: pdf.length });
    expect(await head(`${PREFIX}/pending/${alice.accountId}/${ticket.body.fileId}`)).toBeNull();
    expect(await head(`${PREFIX}/${alice.accountId}/${ticket.body.fileId}.pdf`)).toMatchObject({ size: pdf.length });

    // Finalizing twice is harmless.
    const again = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: ticket.body.uploadToken });
    expect(again.status).toBe(201);
    expect(again.body.id).toBe(ticket.body.fileId);

    const listed = await callAt(api.url, alice.accessToken, 'GET', `/v1/items/${itemId}/files`);
    expect(listed.body.map((f: { id: string }) => f.id)).toContain(ticket.body.fileId);
    const bytes = await fetch(`${api.url}${done.body.url}`);
    expect(Buffer.from(await bytes.arrayBuffer()).equals(pdf)).toBe(true);
  });

  async function startUpload(session: Session, fileName: string, mimeType: string, sizeBytes: number) {
    const ticket = await callAt(api.url, session.accessToken, 'POST', '/v1/files/uploads', { fileName, mimeType, sizeBytes, itemId });
    expect(ticket.status).toBe(201);
    return ticket.body as { url: string; headers: Record<string, string>; uploadToken: string; fileId: string };
  }

  it('rejects a direct upload whose bytes differ from the declaration, and discards them', async () => {
    const sized = await startUpload(alice, 'a.txt', 'text/plain', 10);
    await fetch(sized.url, { method: 'PUT', headers: sized.headers, body: Buffer.alloc(20, 1) });
    const tooBig = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: sized.uploadToken });
    expect(tooBig.status).toBe(400);
    expect(tooBig.body.message).toMatch(/size/);
    expect(await head(`${PREFIX}/pending/${alice.accountId}/${sized.fileId}`)).toBeNull();

    // s3rver does not enforce the signed Content-Type, which makes it a good
    // stand-in for a client that lies: finalize must still catch it.
    const lie = Buffer.from('<b>x</b>');
    const typed = await startUpload(alice, 'a.png', 'image/png', lie.length);
    await fetch(typed.url, { method: 'PUT', headers: { 'Content-Type': 'text/html' }, body: lie });
    const retyped = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: typed.uploadToken });
    expect(retyped.status).toBe(400);
    expect(retyped.body.message).toMatch(/content type/);
  });

  it('refuses to finalize before the PUT, for someone else, or with a forged token', async () => {
    const ticket = await startUpload(alice, 'b.txt', 'text/plain', 3);
    const early = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: ticket.uploadToken });
    expect(early.status).toBe(400);
    expect(early.body.message).toMatch(/not found/);

    const mallory = await signup();
    const stolen = await callAt(api.url, mallory.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: ticket.uploadToken });
    expect(stolen.status).toBe(403);

    const forged = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads/finalize', { uploadToken: 'not-a-token' });
    expect(forged.status).toBe(400);
  });

  it('applies the same permission and size rules before handing out an upload URL', async () => {
    const viewer = await addMember(alice, 'viewer');
    const denied = await callAt(api.url, viewer.accessToken, 'POST', '/v1/files/uploads', {
      fileName: 'x.txt',
      mimeType: 'text/plain',
      sizeBytes: 3,
      itemId,
    });
    expect(denied.status).toBe(403);

    const huge = await callAt(api.url, alice.accessToken, 'POST', '/v1/files/uploads', {
      fileName: 'x.bin',
      mimeType: 'application/octet-stream',
      sizeBytes: 16 * 1024 * 1024,
      itemId,
    });
    expect(huge.status).toBe(400);
  });

  it('deletes the object with the row', async () => {
    const up = await uploadMultipart(api.url, alice.accessToken, '/v1/files', { name: 'gone.txt', type: 'text/plain', bytes: Buffer.from('bye') }, { itemId });
    const key = `${PREFIX}/${alice.accountId}/${up.body.id}.txt`;
    expect(await head(key)).not.toBeNull();
    expect((await callAt(api.url, alice.accessToken, 'DELETE', `/v1/files/${up.body.id}`)).status).toBe(200);
    expect(await head(key)).toBeNull();
    expect((await fetch(`${api.url}${up.body.url}`, { redirect: 'manual' })).status).toBe(404);
  });
  it('keeps every version in the bucket: multipart and direct (checksum-verified) new versions, presigned per-version downloads', async () => {
    const v1 = Buffer.from('%PDF-1.4 zoning report v1');
    const v2 = Buffer.from('%PDF-1.4 zoning report v2');
    const v3 = Buffer.from('%PDF-1.4 zoning report v3 (direct)');
    const up = await uploadMultipart(api.url, alice.accessToken, '/v1/files', { name: 'report.pdf', type: 'application/pdf', bytes: v1 }, { itemId });
    expect(up.status).toBe(201);
    const fileId = up.body.id as string;

    const second = await uploadMultipart(api.url, alice.accessToken, `/v1/files/${fileId}/versions`, { name: 'report.pdf', type: 'application/pdf', bytes: v2 }, { changeNote: 'Staff edits' });
    expect(second.status).toBe(201);
    const v2Row = second.body.versions[0];
    expect(await head(`${PREFIX}/${alice.accountId}/${fileId}/v/${v2Row.id}.pdf`)).toMatchObject({ size: v2.length });

    // Direct upload of v3: a wrong declared checksum is refused and discarded, the right one accepted.
    const sha = (b: Buffer) => createHash('sha256').update(b).digest('hex');
    const bad = await callAt(api.url, alice.accessToken, 'POST', `/v1/files/${fileId}/versions/uploads`, {
      fileName: 'report.pdf', mimeType: 'application/pdf', sizeBytes: v3.length, sha256: sha(v1),
    });
    expect(bad.status).toBe(201);
    await fetch(bad.body.url, { method: 'PUT', headers: bad.body.headers, body: v3 });
    const refused = await callAt(api.url, alice.accessToken, 'POST', `/v1/files/${fileId}/versions/uploads/finalize`, { uploadToken: bad.body.uploadToken });
    expect(refused.status).toBe(400);
    expect(refused.body.message).toMatch(/SHA-256/);

    const ticket = await callAt(api.url, alice.accessToken, 'POST', `/v1/files/${fileId}/versions/uploads`, {
      fileName: 'report.pdf', mimeType: 'application/pdf', sizeBytes: v3.length, sha256: sha(v3), changeNote: 'Commission draft',
    });
    await fetch(ticket.body.url, { method: 'PUT', headers: ticket.body.headers, body: v3 });
    const done = await callAt(api.url, alice.accessToken, 'POST', `/v1/files/${fileId}/versions/uploads/finalize`, { uploadToken: ticket.body.uploadToken });
    expect(done.status).toBe(201);
    expect(done.body.file.versionNumber).toBe(3);
    expect(done.body.versions[0]).toMatchObject({ versionNumber: 3, checksumSha256: sha(v3), changeNote: 'Commission draft' });
    const again = await callAt(api.url, alice.accessToken, 'POST', `/v1/files/${fileId}/versions/uploads/finalize`, { uploadToken: ticket.body.uploadToken });
    expect(again.body.versions).toHaveLength(3);

    // v1 is still downloadable through a presigned redirect with the serving policy.
    const v1Row = done.body.versions[2];
    const redirect = await fetch(`${api.url}${v1Row.url}`, { redirect: 'manual' });
    expect(redirect.status).toBe(302);
    const bytes = await fetch(redirect.headers.get('location')!);
    expect(bytes.headers.get('content-disposition')).toBe('attachment; filename="report.pdf"');
    expect(Buffer.from(await bytes.arrayBuffer()).equals(v1)).toBe(true);

    // Deleting the file deletes every version's object.
    expect((await callAt(api.url, alice.accessToken, 'DELETE', `/v1/files/${fileId}`)).status).toBe(200);
    expect(await head(`${PREFIX}/${alice.accountId}/${fileId}.pdf`)).toBeNull();
    expect(await head(`${PREFIX}/${alice.accountId}/${fileId}/v/${v2Row.id}.pdf`)).toBeNull();
  });
});
