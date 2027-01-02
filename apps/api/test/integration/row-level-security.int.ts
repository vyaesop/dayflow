/**
 * Proves that Postgres row-level security — not application code — keeps
 * accounts apart: queries below deliberately omit every `account_id` filter
 * and run directly as the API's database role (`dayflow_app`), with one
 * account's tenant context set the way the API sets it.
 * See docs/security/tenant-isolation.md.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { inject } from 'vitest';
import { Pool, type PoolClient } from 'pg';
import { db, expectStatus, signup, type Session } from './client';

const enforced = inject('dbRls') === 'enforce';

/** Tables with an account_id that are deliberately left without RLS (auth infrastructure, user-scoped). */
const NOT_TENANT_SCOPED = new Set(['refresh_tokens', 'user_sessions', 'sso_handoff_codes']);

describe.skipIf(!enforced)('row-level security (DB_RLS=enforce)', () => {
  let app: Pool;
  let a: Session;
  let b: Session;
  let bBoard: string;
  let bItem: string;

  beforeAll(async () => {
    app = new Pool({ connectionString: inject('appDatabaseUrl'), max: 2 });
    a = await signup();
    b = await signup();
    const ws = expectStatus(await b.call('GET', '/v1/workspaces'), 200).body[0].id;
    bBoard = expectStatus(await b.call('POST', '/v1/boards', { workspaceId: ws, name: 'B secret board' }), 201).body.id;
    const groupId = expectStatus(await b.call('GET', `/v1/boards/${bBoard}`), 200).body.groups[0].id;
    bItem = expectStatus(await b.call('POST', `/v1/boards/${bBoard}/items`, { groupId, name: 'B secret item' }), 201).body.id;
  });

  afterAll(async () => {
    await app?.end();
  });

  /** Runs `fn` as the app role in one transaction with the given tenant settings (as the API does). */
  async function as<T>(settings: { account?: string; bypass?: boolean } | null, fn: (c: PoolClient) => Promise<T>): Promise<T> {
    const client = await app.connect();
    try {
      await client.query('begin');
      if (settings) {
        await client.query(`select set_config('app.account_id', $1, true), set_config('app.rls_bypass', $2, true)`, [
          settings.account ?? '',
          settings.bypass ? 'on' : 'off',
        ]);
      }
      return await fn(client);
    } finally {
      await client.query('rollback').catch(() => undefined);
      client.release();
    }
  }

  const count = async (c: PoolClient, sql: string, params: unknown[] = []) =>
    Number((await c.query(sql, params)).rows[0].n);

  it('hides another account’s rows from an unfiltered query', async () => {
    await as({ account: a.accountId }, async (c) => {
      expect(await count(c, 'select count(*) as n from boards where id = $1', [bBoard])).toBe(0);
      expect(await count(c, 'select count(*) as n from items where id = $1', [bItem])).toBe(0);
      expect(await count(c, 'select count(*) as n from column_values cv join items i on i.id = cv.item_id where i.board_id = $1', [bBoard])).toBe(0);
      expect(await count(c, 'select count(*) as n from accounts where id = $1', [b.accountId])).toBe(0);
      expect(await count(c, 'select count(*) as n from account_members where account_id = $1', [b.accountId])).toBe(0);
      expect(await count(c, 'select count(*) as n from domain_events where account_id = $1', [b.accountId])).toBe(0);
      // Every visible row belongs to A, whatever the table.
      expect(await count(c, 'select count(*) as n from boards where account_id <> $1', [a.accountId])).toBe(0);
      expect(await count(c, 'select count(*) as n from items where account_id <> $1', [a.accountId])).toBe(0);
    });
    // The rows exist: B's own context (and the owner) see them.
    await as({ account: b.accountId }, async (c) => {
      expect(await count(c, 'select count(*) as n from boards where id = $1', [bBoard])).toBe(1);
      expect(await count(c, 'select count(*) as n from items where id = $1', [bItem])).toBe(1);
    });
    expect(Number((await db().query('select count(*) as n from items where id = $1', [bItem])).rows[0].n)).toBe(1);
  });

  it('blocks writes into another account', async () => {
    await as({ account: a.accountId }, async (c) => {
      expect((await c.query(`update boards set name = 'pwned' where id = $1`, [bBoard])).rowCount).toBe(0);
      expect((await c.query('delete from items where id = $1', [bItem])).rowCount).toBe(0);
    });
    // Inserting a row tagged with B's account violates the policy's WITH CHECK.
    await expect(
      as({ account: a.accountId }, (c) =>
        c.query(`insert into workspaces (account_id, name) values ($1, 'planted')`, [b.accountId]),
      ),
    ).rejects.toThrow(/row-level security/);
    // A child row under B's board: the account_id trigger cannot see the board, so it is refused.
    await expect(
      as({ account: a.accountId }, (c) =>
        c.query(`insert into groups (board_id, title, position) values ($1, 'planted', 0)`, [bBoard]),
      ),
    ).rejects.toThrow(/account_id|row-level security/);
    const { rows } = await db().query('select name from boards where id = $1', [bBoard]);
    expect(rows[0].name).toBe('B secret board');
  });

  it('fails closed without a tenant context and opens only with the explicit bypass', async () => {
    await as(null, async (c) => {
      expect(await count(c, 'select count(*) as n from boards')).toBe(0);
      expect(await count(c, 'select count(*) as n from items')).toBe(0);
    });
    await as({}, async (c) => {
      expect(await count(c, 'select count(*) as n from boards')).toBe(0);
    });
    await as({ bypass: true }, async (c) => {
      expect(await count(c, 'select count(*) as n from boards where id = $1', [bBoard])).toBe(1);
    });
  });

  it('covers every table that carries an account_id', async () => {
    const { rows } = await db().query(`
      select c.relname as table, c.relrowsecurity as rls, c.relforcerowsecurity as forced,
             exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname
                     and p.policyname = 'tenant_isolation') as policy
      from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind = 'r'
        and exists (select 1 from information_schema.columns col
                    where col.table_schema = 'public' and col.table_name = c.relname and col.column_name = 'account_id')`);
    const missing = rows
      .filter((r) => !NOT_TENANT_SCOPED.has(r.table) && !(r.rls && r.forced && r.policy))
      .map((r) => r.table);
    expect(missing).toEqual([]);
    expect(rows.length).toBeGreaterThan(40);
  });

  it('runs the API as a role that owns nothing and cannot bypass RLS', async () => {
    const { rows } = await app.query(`
      select r.rolsuper, r.rolbypassrls,
             (select count(*) from pg_tables t where t.schemaname = 'public' and t.tableowner = current_user)::int as owned
      from pg_roles r where r.rolname = current_user`);
    expect(rows[0]).toEqual({ rolsuper: false, rolbypassrls: false, owned: 0 });
  });
});
