import { describe, expect, it } from 'vitest';
import { addMember, db, expectStatus, request, signup } from './client';

describe('integration harness', () => {
  it('serves health', async () => {
    expectStatus(await request('GET', '/healthz'), 200);
  });

  it('signs up a user who can create a board and an item', async () => {
    const alice = await signup();
    const workspaces = expectStatus(await alice.call('GET', '/v1/workspaces'), 200);
    const workspaceId = workspaces.body[0].id;
    const board = expectStatus(
      await alice.call('POST', '/v1/boards', { workspaceId, name: 'Harness board' }),
      201,
    );
    const full = expectStatus(await alice.call('GET', `/v1/boards/${board.body.id}`), 200);
    const groupId = full.body.groups[0].id;
    const item = expectStatus(await alice.call('POST', `/v1/boards/${board.body.id}/items`, { groupId, name: 'First' }), 201);
    expect(item.body.name).toBe('First');

    const { rows } = await db().query('select count(*)::int as n from items where board_id = $1', [board.body.id]);
    expect(rows[0].n).toBeGreaterThan(0);
  });

  it('adds a second member to the same account', async () => {
    const admin = await signup();
    const bob = await addMember(admin, 'member');
    expect(bob.accountId).toBe(admin.accountId);
    expect(bob.userId).not.toBe(admin.userId);
  });
});
