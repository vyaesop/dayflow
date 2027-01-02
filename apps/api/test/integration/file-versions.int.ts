/**
 * Document version history (docs/api/file-versions.md) on the shared
 * local-disk API: numbering, downloads per version, restore, deletes,
 * check-out locks, column permissions, events and the migration backfill.
 */
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { beforeAll, describe, expect, it } from 'vitest';
import { addMember, apiUrl, db, eventually, expectStatus, signup, type Session } from './client';
import { boardWithItem, uploadMultipart } from './files-helpers';

const sha = (b: Buffer) => createHash('sha256').update(b).digest('hex');

async function bytesOf(url: string): Promise<{ status: number; body: Buffer; headers: Headers }> {
  const res = await fetch(`${apiUrl()}${url}`);
  return { status: res.status, body: Buffer.from(await res.arrayBuffer()), headers: res.headers };
}

function uploadVersion(session: Session, fileId: string, name: string, bytes: Buffer, changeNote?: string) {
  return uploadMultipart(
    apiUrl(),
    session.accessToken,
    `/v1/files/${fileId}/versions`,
    { name, type: 'application/pdf', bytes },
    changeNote ? { changeNote } : {},
  );
}

describe('file versions', () => {
  let alice: Session;
  let bob: Session;
  let boardId: string;
  let itemId: string;
  const v1 = Buffer.from('%PDF-1.4 site plan v1');
  const v2 = Buffer.from('%PDF-1.4 site plan v2 — setbacks revised');
  const v3 = Buffer.from('%PDF-1.4 site plan v3 — commission comments');

  beforeAll(async () => {
    alice = await signup();
    bob = await addMember(alice, 'member');
    ({ boardId, itemId } = await boardWithItem(alice));
  });

  async function newFile(name = 'plan.pdf', bytes = v1): Promise<string> {
    const up = expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/files', { name, type: 'application/pdf', bytes }, { itemId }),
      201,
    );
    expect(up.body).toMatchObject({ versionNumber: 1, lock: null });
    return up.body.id;
  }

  it('uploads v2 and v3, keeps every version downloadable, and moves the current pointer', async () => {
    const fileId = await newFile();
    const second = expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v2, 'Setbacks revised'), 201);
    expect(second.body.file).toMatchObject({ id: fileId, versionNumber: 2, sizeBytes: v2.length });
    expect(second.body.file.url).toBe(`/v1/files/${fileId}/content?v=2`);
    const third = expectStatus(await uploadVersion(bob, fileId, 'plan-final.pdf', v3), 201);
    expect(third.body.file).toMatchObject({ versionNumber: 3, fileName: 'plan-final.pdf' });

    const list = expectStatus(await alice.call('GET', `/v1/files/${fileId}/versions`), 200).body;
    expect(list.versions.map((v: any) => v.versionNumber)).toEqual([3, 2, 1]);
    expect(list.versions[0]).toMatchObject({ isCurrent: true, uploadedByUserId: bob.userId, checksumSha256: sha(v3), changeNote: null });
    expect(list.versions[1]).toMatchObject({ isCurrent: false, changeNote: 'Setbacks revised', checksumSha256: sha(v2) });
    expect(list.versions[2]).toMatchObject({ checksumSha256: sha(v1), uploadedByUserId: alice.userId });

    // Version 1's bytes are still served (same opaque-attachment policy), the stable URL serves v3.
    const old = await bytesOf(list.versions[2].url);
    expect(old.status).toBe(200);
    expect(old.body.equals(v1)).toBe(true);
    expect(old.headers.get('content-disposition')).toBe('attachment; filename="plan.pdf"');
    expect(old.headers.get('x-content-type-options')).toBe('nosniff');
    expect((await bytesOf(`/v1/files/${fileId}/content`)).body.equals(v3)).toBe(true);
    // Both ids must match.
    expect((await bytesOf(`/v1/files/${itemId}/versions/${list.versions[2].id}/content`)).status).toBe(404);

    // Same file id everywhere: the item still has one file.
    const files = expectStatus(await alice.call('GET', `/v1/items/${itemId}/files`), 200).body;
    expect(files.filter((f: any) => f.id === fileId)).toHaveLength(1);

    // Events, activity, automation-visible domain events.
    const { rows: events } = await db().query(
      `select type, payload from domain_events where board_id = $1 and type like 'file.version%' and payload->>'fileId' = $2 order by seq`,
      [boardId, fileId],
    );
    expect(events.map((e) => [e.type, e.payload.versionNumber])).toEqual([
      ['file.version_added', 2],
      ['file.version_added', 3],
    ]);
    const { rows: activity } = await db().query(
      `select event from activity_log where board_id = $1 and payload->>'fileId' = $2`,
      [boardId, fileId],
    );
    expect(activity.map((a) => a.event)).toEqual(['file_version_added', 'file_version_added']);
  });

  it('restores an old version as a new version, never rewriting history', async () => {
    const fileId = await newFile();
    expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v2), 201);
    const before = expectStatus(await alice.call('GET', `/v1/files/${fileId}/versions`), 200).body;
    const first = before.versions.find((v: any) => v.versionNumber === 1);

    const restored = expectStatus(await alice.call('POST', `/v1/files/${fileId}/versions/${first.id}/restore`, { changeNote: 'Back to v1' }), 201).body;
    expect(restored.versions.map((v: any) => v.versionNumber)).toEqual([3, 2, 1]);
    expect(restored.versions[0]).toMatchObject({ isCurrent: true, restoredFromVersionNumber: 1, changeNote: 'Back to v1', checksumSha256: sha(v1) });
    expect((await bytesOf(`/v1/files/${fileId}/content`)).body.equals(v1)).toBe(true);
    // Restoring the current version is pointless.
    expect((await alice.call('POST', `/v1/files/${fileId}/versions/${restored.versions[0].id}/restore`, {})).status).toBe(400);

    const { rows } = await db().query(`select type from domain_events where type = 'file.version_restored' and payload->>'fileId' = $1`, [fileId]);
    expect(rows).toHaveLength(1);

    // The restored copy shares v1's object: deleting v1 keeps the bytes for v3.
    expectStatus(await alice.call('DELETE', `/v1/files/${fileId}/versions/${first.id}`), 200);
    expect((await bytesOf(restored.versions[0].url)).body.equals(v1)).toBe(true);
  });

  it('deletes non-current versions only, by their uploader, a board owner or an admin, and audits it', async () => {
    const fileId = await newFile();
    expectStatus(await uploadVersion(bob, fileId, 'plan.pdf', v2), 201);
    expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v3), 201);
    const { versions } = expectStatus(await alice.call('GET', `/v1/files/${fileId}/versions`), 200).body;
    const [current, bobs, alices] = versions;

    expect((await alice.call('DELETE', `/v1/files/${fileId}/versions/${current.id}`)).status).toBe(400);
    expect((await bob.call('DELETE', `/v1/files/${fileId}/versions/${alices.id}`)).status).toBe(403);
    expectStatus(await bob.call('DELETE', `/v1/files/${fileId}/versions/${bobs.id}`), 200);
    expect((await bytesOf(bobs.url)).status).toBe(404);
    expectStatus(await alice.call('DELETE', `/v1/files/${fileId}/versions/${alices.id}`), 200);

    const after = expectStatus(await alice.call('GET', `/v1/files/${fileId}/versions`), 200).body;
    expect(after.versions.map((v: any) => v.versionNumber)).toEqual([3]);
    // Numbers are never reused.
    expect(expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v1), 201).body.file.versionNumber).toBe(4);

    const { rows } = await db().query(
      `select actor_user_id, metadata from audit_log where action = 'file.version_deleted' and target_id = $1 order by id`,
      [fileId],
    );
    expect(rows.map((r) => [r.actor_user_id, r.metadata.versionNumber])).toEqual([
      [bob.userId, 2],
      [alice.userId, 1],
    ]);
  });

  it('edits change notes (uploader or owner only)', async () => {
    const fileId = await newFile();
    const { versions } = expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v2, 'draft'), 201).body;
    expect((await bob.call('PATCH', `/v1/files/${fileId}/versions/${versions[0].id}`, { changeNote: 'nope' })).status).toBe(403);
    const edited = expectStatus(await alice.call('PATCH', `/v1/files/${fileId}/versions/${versions[0].id}`, { changeNote: '  Final for hearing  ' }), 200);
    expect(edited.body.changeNote).toBe('Final for hearing');
    expect((await alice.call('PATCH', `/v1/files/${fileId}/versions/${versions[0].id}`, { changeNote: 'x'.repeat(1001) })).status).toBe(400);
  });

  it('check-out lock blocks other uploaders until released, broken by an owner, or expired', async () => {
    const fileId = await newFile();
    const lockedFile = expectStatus(await bob.call('POST', `/v1/files/${fileId}/lock`), 201).body;
    expect(lockedFile.lock).toMatchObject({ userId: bob.userId });

    const blocked = await uploadVersion(alice, fileId, 'plan.pdf', v2);
    expect(blocked.status).toBe(423);
    expect(blocked.body).toMatchObject({ code: 'file_locked', lockedByUserId: bob.userId });
    const first = expectStatus(await alice.call('GET', `/v1/files/${fileId}/versions`), 200).body.versions[0];
    expect((await alice.call('POST', `/v1/files/${fileId}/versions/${first.id}/restore`, {})).status).toBe(423);
    expect((await alice.call('POST', `/v1/files/${fileId}/lock`)).status).toBe(423);
    // The holder can still add versions.
    expectStatus(await uploadVersion(bob, fileId, 'plan.pdf', v2), 201);

    // Release by the holder.
    expect(expectStatus(await bob.call('DELETE', `/v1/files/${fileId}/lock`), 200).body.lock).toBeNull();
    expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v3), 201);

    // Alice (admin) breaks Bob's lock — audited; Bob cannot break Alice's.
    expectStatus(await bob.call('POST', `/v1/files/${fileId}/lock`), 201);
    expectStatus(await alice.call('DELETE', `/v1/files/${fileId}/lock`), 200);
    const { rows: audit } = await db().query(`select metadata from audit_log where action = 'file.lock_broken' and target_id = $1`, [fileId]);
    expect(audit).toHaveLength(1);
    expect(audit[0].metadata.lockedByUserId).toBe(bob.userId);
    expectStatus(await alice.call('POST', `/v1/files/${fileId}/lock`), 201);
    expect((await bob.call('DELETE', `/v1/files/${fileId}/lock`)).status).toBe(403);

    // Locks lapse on their own: once expired, others may upload and the lock reads as none.
    await db().query(`update files set lock_expires_at = now() - interval '1 minute' where id = $1`, [fileId]);
    const listed = expectStatus(await bob.call('GET', `/v1/items/${itemId}/files`), 200).body.find((f: any) => f.id === fileId);
    expect(listed.lock).toBeNull();
    expectStatus(await uploadVersion(bob, fileId, 'plan.pdf', v1), 201);
  });

  it('follows board access: viewers cannot add versions, a hidden Files column hides its versions', async () => {
    const viewer = await addMember(alice, 'viewer');
    const fileId = await newFile();
    expect((await uploadVersion(viewer, fileId, 'plan.pdf', v2)).status).toBe(403);
    expectStatus(await viewer.call('GET', `/v1/files/${fileId}/versions`), 200);

    const column = expectStatus(await alice.call('POST', `/v1/boards/${boardId}/columns`, { type: 'files', title: 'Plans' }), 201).body;
    const inCell = expectStatus(
      await uploadMultipart(apiUrl(), alice.accessToken, '/v1/files', { name: 'secret.pdf', type: 'application/pdf', bytes: v1 }, { itemId, columnId: column.id }),
      201,
    ).body;
    expectStatus(await uploadVersion(bob, inCell.id, 'secret.pdf', v2), 201);
    expectStatus(await alice.call('PUT', `/v1/columns/${column.id}/permissions`, { permissions: { view: { userIds: [alice.userId] } } }), 200);

    expect((await bob.call('GET', `/v1/files/${inCell.id}/versions`)).status).toBe(404);
    expect((await uploadVersion(bob, inCell.id, 'secret.pdf', v3)).status).toBe(404);
    expect((await bob.call('POST', `/v1/files/${inCell.id}/lock`)).status).toBe(404);
    const bobFiles = expectStatus(await bob.call('GET', `/v1/items/${itemId}/files`), 200).body;
    expect(bobFiles.map((f: any) => f.id)).not.toContain(inCell.id);
    expectStatus(await alice.call('GET', `/v1/files/${inCell.id}/versions`), 200);

    // Another account sees nothing.
    const mallory = await signup();
    expect((await mallory.call('GET', `/v1/files/${fileId}/versions`)).status).toBe(404);
    expect((await mallory.call('POST', `/v1/files/${fileId}/lock`)).status).toBe(404);
  });

  it('fires the "new version uploaded" automation trigger', async () => {
    const fileId = await newFile();
    const rule = expectStatus(
      await alice.call('POST', `/v1/boards/${boardId}/automations`, {
        trigger: { type: 'file_version_added', config: {} },
        actions: [{ type: 'create_update', body: 'A new version was uploaded' }],
      }),
      201,
    ).body;
    expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v2), 201);
    const [run] = await eventually(async () => {
      const runs = expectStatus(await alice.call('GET', `/v1/automations/${rule.id}/runs`), 200).body;
      return runs.length && runs[0].status !== 'running' ? runs : null;
    });
    expect(run).toMatchObject({ status: 'succeeded', itemId });
    expectStatus(await alice.call('DELETE', `/v1/automations/${rule.id}`), 200);
  });

  it('deleting the file removes every version', async () => {
    const fileId = await newFile();
    const { versions } = expectStatus(await uploadVersion(alice, fileId, 'plan.pdf', v2), 201).body;
    expectStatus(await alice.call('DELETE', `/v1/files/${fileId}`), 200);
    const { rows } = await db().query('select count(*)::int as n from file_versions where file_id = $1', [fileId]);
    expect(rows[0].n).toBe(0);
    for (const v of versions) expect((await bytesOf(v.url)).status).toBe(404);
  });

  it('reports storage per account to admins', async () => {
    const usage = expectStatus(await alice.call('GET', '/v1/admin/storage-usage'), 200).body;
    expect(usage).toMatchObject({ accountId: alice.accountId });
    expect(usage.versions).toBeGreaterThan(usage.files);
    expect(usage.versionBytes).toBeGreaterThanOrEqual(usage.storedBytes);
    expect((await bob.call('GET', '/v1/admin/storage-usage')).status).toBe(403);
  });

  it('the migration backfill turns a pre-versioning file into its version 1', async () => {
    // A file row as it existed before versioning: no version rows, no pointer.
    const { rows } = await db().query(
      `insert into files (board_id, item_id, uploaded_by_user_id, storage_key, file_name, mime_type, size_bytes)
       values ($1, $2, $3, 'legacy/key.pdf', 'legacy.pdf', 'application/pdf', 42) returning id`,
      [boardId, itemId, alice.userId],
    );
    const fileId = rows[0].id;
    const migration = readFileSync(join(__dirname, '../../drizzle/0015_file_versions.sql'), 'utf8');
    const backfill = migration
      .split('-- backfill:start')[1]
      .split('-- backfill:end')[0]
      .split('\n')
      .slice(1) // the rest of the marker comment line
      .join('\n')
      .replace(/--> statement-breakpoint/g, '');
    await db().query(backfill);
    await db().query(backfill); // idempotent

    const { rows: versions } = await db().query('select * from file_versions where file_id = $1', [fileId]);
    expect(versions).toHaveLength(1);
    expect(versions[0]).toMatchObject({ version_number: 1, storage_key: 'legacy/key.pdf', size_bytes: 42, checksum_sha256: null });
    const { rows: file } = await db().query('select current_version_id, current_version_number from files where id = $1', [fileId]);
    expect(file[0]).toEqual({ current_version_id: versions[0].id, current_version_number: 1 });
    const listed = expectStatus(await alice.call('GET', `/v1/files/${fileId}/versions`), 200).body;
    expect(listed.versions).toMatchObject([{ versionNumber: 1, isCurrent: true }]);
  });
});
