import { randomUUID } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, signup } from './client';

const text = (t: string) => [{ id: 'a', type: 'paragraph', text: t }];

describe('documents', () => {
  it('opens up by access level: private, view, edit; never to guests or other accounts', async () => {
    const owner = await signup();
    const member = await addMember(owner, 'member');
    const viewer = await addMember(owner, 'viewer');
    const guest = await addMember(owner, 'guest');
    const outsider = await signup();
    const doc = expectStatus(await member.call('POST', '/v1/documents', { title: 'Notes', blocks: text('one') }), 201).body;
    const path = `/v1/documents/${doc.id}`;
    const edit = { blocks: text('two'), baseVersion: 1 };

    expectStatus(await owner.call('GET', path), 404);
    expectStatus(await owner.call('PATCH', path, edit), 404);

    expectStatus(await member.call('PATCH', path, { access: 'view' }), 200);
    const other = await addMember(owner, 'member');
    expect(expectStatus(await other.call('GET', path), 200).body).toMatchObject({ canEdit: false, canManage: false });
    expectStatus(await other.call('PATCH', path, edit), 403);

    expectStatus(await member.call('PATCH', path, { access: 'edit' }), 200);
    expectStatus(await other.call('PATCH', path, { access: 'private' }), 403);
    expectStatus(await other.call('DELETE', path), 403);
    expectStatus(await viewer.call('GET', path), 200);
    expectStatus(await viewer.call('PATCH', path, edit), 403);
    expectStatus(await viewer.call('POST', '/v1/documents', { title: 'x' }), 403);
    expect(expectStatus(await other.call('PATCH', path, edit), 200).body).toMatchObject({ version: 2, blocks: text('two') });

    for (const s of [guest, outsider]) {
      for (const p of [path, `${path}/versions`]) expectStatus(await s.call('GET', p), 404);
      expectStatus(await s.call('PATCH', path, { ...edit, baseVersion: 2 }), 404);
      expectStatus(await s.call('DELETE', path), 404);
      expect(expectStatus(await s.call('GET', '/v1/documents'), 200).body).toEqual([]);
    }
    expect(expectStatus(await owner.call('GET', '/v1/documents'), 200).body.map((d: any) => d.title)).toEqual(['Notes']);
    expectStatus(await owner.call('DELETE', path), 200);
  });

  it('refuses a write from an old version and hands back the current one', async () => {
    const owner = await signup();
    const member = await addMember(owner, 'member');
    const doc = expectStatus(await owner.call('POST', '/v1/documents', { title: 'Plan', access: 'edit', blocks: text('start') }), 201).body;
    const path = `/v1/documents/${doc.id}`;
    const [a, b] = await Promise.all([
      owner.call('PATCH', path, { blocks: text('owner'), baseVersion: 1 }),
      member.call('PATCH', path, { blocks: text('member'), baseVersion: 1 }),
    ]);
    expect([a.status, b.status].sort()).toEqual([200, 409]);
    const [won, lost] = a.status === 200 ? [a, b] : [b, a];
    expect(lost.body).toMatchObject({ code: 'document_changed', document: { version: 2, blocks: won.body.blocks } });
    expectStatus(await owner.call('PATCH', path, { blocks: text('x') }), 400);
  });

  it('keeps history: one entry per person per spell of editing, and restore loses nothing', async () => {
    const owner = await signup();
    const member = await addMember(owner, 'member');
    const doc = expectStatus(await owner.call('POST', '/v1/documents', { title: 'Plan', access: 'edit', blocks: text('v1') }), 201).body;
    const path = `/v1/documents/${doc.id}`;
    const save = async (s: typeof owner, t: string, baseVersion: number) => expectStatus(await s.call('PATCH', path, { blocks: text(t), baseVersion }), 200);
    const history = async () => expectStatus(await owner.call('GET', `${path}/versions`), 200).body;

    await save(owner, 'v2', 1);
    await save(owner, 'v3', 2);
    expect(await history()).toEqual([]);
    await save(member, 'v4', 3);
    expect((await history()).map((v: any) => v.version)).toEqual([3]);

    const [old] = await history();
    expect(expectStatus(await owner.call('GET', `${path}/versions/${old.id}`), 200).body.blocks).toEqual(text('v3'));
    expect(expectStatus(await owner.call('POST', `${path}/versions/${old.id}/restore`), 200).body).toMatchObject({ version: 5, blocks: text('v3') });
    expect((await history()).map((v: any) => v.version)).toEqual([4, 3]);

    // A version id only opens through its own document.
    const second = expectStatus(await owner.call('POST', '/v1/documents', { title: 'Other' }), 201).body;
    expectStatus(await owner.call('GET', `/v1/documents/${second.id}/versions/${old.id}`), 404);

    await db().query(`update document_versions set created_at = now() - interval '11 minutes' where document_id = $1`, [doc.id]);
    await save(owner, 'v6', 5);
    expect((await history())[0].version).toBe(5);
  });

  it('names linked boards only for people who can open them, and takes long documents', async () => {
    const owner = await signup();
    const member = await addMember(owner, 'member');
    const ws = expectStatus(await owner.call('GET', '/v1/workspaces'), 200).body[0].id;
    const board = expectStatus(await owner.call('POST', '/v1/boards', { workspaceId: ws, name: 'Secret board', type: 'private' }), 201).body;
    const blocks = [
      { id: 'b', type: 'board', boardId: board.id, text: '' },
      { id: 'c', type: 'board', boardId: randomUUID(), text: '' },
      ...Array.from({ length: 20 }, (_, i) => ({ id: `p${i}`, type: 'paragraph', text: 'long '.repeat(2000) })),
    ];
    const doc = expectStatus(await owner.call('POST', '/v1/documents', { title: 'Links', access: 'view', blocks }), 201).body;
    expect(doc.boards).toEqual({ [board.id]: 'Secret board' });
    const seen = expectStatus(await member.call('GET', `/v1/documents/${doc.id}`), 200).body;
    expect(seen.boards).toEqual({});
    expect(JSON.stringify(seen)).not.toContain('Secret board');
  });
});
