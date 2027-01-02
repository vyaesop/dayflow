import { describe, expect, it } from 'vitest';
import { apiUrl, db, expectStatus, request, signup } from './client';
import { boardWithItem, PNG_1PX, uploadMultipart } from './files-helpers';

/** The shared harness API runs the default local-disk driver. */
describe('files on the local storage driver', () => {
  it('stores an attachment and serves untrusted types as an opaque download', async () => {
    const alice = await signup();
    const { itemId } = await boardWithItem(alice);
    const html = Buffer.from('<script>alert(1)</script>');

    const uploaded = expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/files', { name: 'evil.html', type: 'text/html', bytes: html }, { itemId }),
      201,
    );
    expect(uploaded.body).toMatchObject({ fileName: 'evil.html', sizeBytes: html.length, url: `/v1/files/${uploaded.body.id}/content` });

    // Keys are `/`-separated whatever the host OS, so rows stay portable to S3.
    const { rows } = await db().query('select storage_key from files where id = $1', [uploaded.body.id]);
    expect(rows[0].storage_key).toBe(`${alice.accountId}/${uploaded.body.id}.html`);

    // Unauthenticated by design (unguessable id), streamed by the API itself.
    const res = await fetch(`${apiUrl()}${uploaded.body.url}`, { redirect: 'manual' });
    expect(res.status).toBe(200);
    expect(res.headers.get('content-type')).toBe('application/octet-stream');
    expect(res.headers.get('content-disposition')).toBe('attachment; filename="evil.html"');
    expect(res.headers.get('x-content-type-options')).toBe('nosniff');
    expect(Buffer.from(await res.arrayBuffer()).equals(html)).toBe(true);
  });

  it('renders allowlisted images inline', async () => {
    const alice = await signup();
    const { itemId } = await boardWithItem(alice);
    const uploaded = expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/files', { name: 'dot.png', type: 'image/png', bytes: PNG_1PX }, { itemId }),
      201,
    );
    expect(uploaded.body.isImage).toBe(true);
    const res = await fetch(`${apiUrl()}${uploaded.body.url}`);
    expect(res.headers.get('content-type')).toBe('image/png');
    expect(res.headers.get('content-disposition')).toMatch(/^inline;/);
  });

  it('stores avatars through the same driver and rejects non-images', async () => {
    const alice = await signup();
    const me = expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/me/avatar', { name: 'me.png', type: 'image/png', bytes: PNG_1PX }),
      201,
    );
    const avatarUrl: string = JSON.stringify(me.body).match(/\/v1\/files\/[0-9a-f-]{36}\/content/)![0];
    expect((await fetch(`${apiUrl()}${avatarUrl}`)).status).toBe(200);

    expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/me/avatar', { name: 'x.txt', type: 'text/plain', bytes: Buffer.from('x') }),
      400,
    );
  });

  it('does not offer direct-to-bucket uploads', async () => {
    const alice = await signup();
    const res = await alice.call('POST', '/v1/files/uploads', { fileName: 'a.pdf', mimeType: 'application/pdf', sizeBytes: 10 });
    expect(res.status).toBe(404);
  });

  it('deletes the bytes with the row', async () => {
    const alice = await signup();
    const { itemId } = await boardWithItem(alice);
    const uploaded = expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/files', { name: 'a.txt', type: 'text/plain', bytes: Buffer.from('bye') }, { itemId }),
      201,
    );
    expectStatus(await alice.call('DELETE', `/v1/files/${uploaded.body.id}`), 200);
    expect((await request('GET', uploaded.body.url)).status).toBe(404);
  });
});
