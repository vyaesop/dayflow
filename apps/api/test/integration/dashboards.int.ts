import { generateKeyPairSync, randomUUID } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { addMember, db, eventually, expectStatus, signup, type Session } from './client';
import { spawnApi } from './spawn-api';

async function board(owner: Session, type: 'main' | 'private' = 'main') {
  const ws = expectStatus(await owner.call('GET', '/v1/workspaces'), 200).body[0].id;
  const { id } = expectStatus(await owner.call('POST', '/v1/boards', { workspaceId: ws, name: `B ${randomUUID().slice(0, 6)}`, template: 'blank', type }), 201).body;
  const hours = expectStatus(await owner.call('POST', `/v1/boards/${id}/columns`, { type: 'number', title: 'Hours' }), 201).body.id as string;
  const full = expectStatus(await owner.call('GET', `/v1/boards/${id}`), 200).body;
  const item = async (name: string, values: Record<string, unknown> = {}) =>
    expectStatus(await owner.call('POST', `/v1/boards/${id}/items`, { groupId: full.groups[0].id, name, values }), 201).body.id as string;
  return { id: id as string, hours, item };
}

const data = async (s: Session, id: string) => expectStatus(await s.call('GET', `/v1/dashboards/${id}/data?today=2026-06-10`), 200).body.widgets;

describe('dashboards', () => {
  it('counts across boards, and each viewer only sees numbers from boards and columns they can see', async () => {
    const owner = await signup();
    const member = await addMember(owner, 'member');
    const open = await board(owner);
    const secret = await board(owner, 'private');
    await open.item('one', { [open.hours]: { number: 5 } });
    await open.item('two', { [open.hours]: { number: 7 } });
    await secret.item('three', { [secret.hours]: { number: 100 } });

    const both = [open.id, secret.id];
    const created = expectStatus(
      await owner.call('POST', '/v1/dashboards', {
        name: 'Overview',
        isShared: true,
        widgets: [
          { id: 'n', type: 'number', metric: 'count', boardIds: both },
          { id: 's', type: 'number', metric: 'sum', columnIds: [open.hours, secret.hours], boardIds: both },
          { id: 'c', type: 'chart', groupBy: 'board', boardIds: both },
        ],
      }),
      201,
    ).body;
    expect((await data(owner, created.id)).map((w: any) => [w.value, w.unavailableBoards])).toEqual([[3, 0], [112, 0], [undefined, 0]]);

    const seen = await data(member, created.id);
    expect(seen.map((w: any) => [w.value, w.unavailableBoards])).toEqual([[2, 1], [12, 1], [undefined, 1]]);
    expect(seen[2].slices).toHaveLength(1);

    // A column only its owner may view stops feeding the member's total.
    expectStatus(await owner.call('PUT', `/v1/columns/${open.hours}/permissions`, { permissions: { view: { userIds: [owner.userId] } } }), 200);
    expect((await data(member, created.id))[1].value).toBe(0);
    expect((await data(owner, created.id))[1].value).toBe(112);
  });

  it('is private until shared, editable by its owner or an admin, and closed to guests and other accounts', async () => {
    const admin = await signup();
    const member = await addMember(admin, 'member');
    const viewer = await addMember(admin, 'viewer');
    const guest = await addMember(admin, 'guest');
    const outsider = await signup();
    const { id } = expectStatus(await member.call('POST', '/v1/dashboards', { name: 'Mine' }), 201).body;
    const path = `/v1/dashboards/${id}`;

    expectStatus(await admin.call('GET', path), 404);
    expectStatus(await member.call('PATCH', path, { isShared: true }), 200);
    expect(expectStatus(await viewer.call('GET', path), 200).body.canEdit).toBe(false);
    expectStatus(await viewer.call('PATCH', path, { name: 'x' }), 403);
    expectStatus(await viewer.call('POST', '/v1/dashboards', { name: 'x' }), 403);
    for (const s of [guest, outsider]) {
      for (const p of [path, `${path}/data`]) expectStatus(await s.call('GET', p), 404);
      expectStatus(await s.call('DELETE', path), 404);
      expect(expectStatus(await s.call('GET', '/v1/dashboards'), 200).body).toEqual([]);
    }
    expect(expectStatus(await admin.call('PATCH', path, { name: 'Renamed' }), 200).body.name).toBe('Renamed');
    expectStatus(await member.call('PATCH', path, { widgets: [{ id: 'a', type: 'chart', boardIds: [randomUUID()] }] }), 400);
    expectStatus(await member.call('PATCH', path, { name: '   ' }), 400);
    expectStatus(await member.call('DELETE', path), 200);
    expectStatus(await member.call('GET', path), 404);
  });
});

describe('timeline and workload views', () => {
  it('can be created with their settings', async () => {
    const owner = await signup();
    const b = await board(owner);
    const people = expectStatus(await owner.call('POST', `/v1/boards/${b.id}/columns`, { type: 'people', title: 'Who' }), 201).body.id;
    const config = { peopleColumnId: people, effortColumnId: b.hours, capacity: 40 };
    expect(expectStatus(await owner.call('POST', `/v1/boards/${b.id}/views`, { type: 'workload', name: 'Load', config }), 201).body).toMatchObject({ type: 'workload', config });
    expectStatus(await owner.call('POST', `/v1/boards/${b.id}/views`, { type: 'timeline', name: 'Plan', config: { zoom: 'month' } }), 201);
  });
});

describe('push notifications', () => {
  it('registers a device, moves it to the next person who signs in, and forgets it on sign-out', async () => {
    const [a, b] = [await signup(), await signup()];
    const token = `device-${randomUUID()}`;
    const ownerOf = async () => (await db().query('select user_id from device_tokens where fcm_token = $1', [token])).rows[0]?.user_id;
    expect(expectStatus(await a.call('GET', '/v1/notifications/push'), 200).body).toEqual({ enabled: false });
    expectStatus(await a.call('POST', '/v1/notifications/devices', { token, platform: 'android' }), 200);
    expectStatus(await b.call('POST', '/v1/notifications/devices', { token, platform: 'android' }), 200);
    expect(await ownerOf()).toBe(b.userId);
    expectStatus(await a.call('POST', '/v1/notifications/devices/remove', { token }), 200);
    expect(await ownerOf()).toBe(b.userId);
    expectStatus(await b.call('POST', '/v1/notifications/devices/remove', { token }), 200);
    expect(await ownerOf()).toBeUndefined();
    expectStatus(await a.call('POST', '/v1/notifications/devices', { token, platform: 'fridge' }), 400);
  });

  it('queues and completes a push job when the server has credentials', async () => {
    const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048, publicKeyEncoding: { type: 'spki', format: 'pem' }, privateKeyEncoding: { type: 'pkcs8', format: 'pem' } });
    const api = await spawnApi({
      FCM_SERVICE_ACCOUNT: Buffer.from(JSON.stringify({ project_id: 'demo', client_email: 'x@demo.test', private_key: privateKey, token_uri: 'http://127.0.0.1:9/' })).toString('base64'),
    });
    try {
      const owner = await signup();
      const member = await addMember(owner, 'member');
      const b = await board(owner);
      const people = expectStatus(await owner.call('POST', `/v1/boards/${b.id}/columns`, { type: 'people', title: 'Who' }), 201).body.id;
      const itemId = await b.item('Assigned');
      const res = await fetch(`${api.url}/v1/items/${itemId}/columns/${people}`, {
        method: 'PUT',
        headers: { authorization: `Bearer ${owner.accessToken}`, 'content-type': 'application/json' },
        body: JSON.stringify({ value: { userIds: [member.userId] } }),
      });
      expect(res.status).toBe(200);
      // No devices registered: the job settles without contacting anyone.
      await eventually(async () => {
        const { rows } = await db().query(`select push_sent_at from notifications where user_id = $1 and type = 'assigned'`, [member.userId]);
        return rows[0]?.push_sent_at;
      });
    } finally {
      await api.stop();
    }
  });
});
