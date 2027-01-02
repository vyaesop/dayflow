/**
 * Query-layer benchmark: seeds a ~50k-item board (plus nine 5k-item boards,
 * so the shared indexes have realistic selectivity) into a throwaway
 * embedded Postgres and EXPLAIN ANALYZEs the SQL the services really emit.
 *
 *   node -r ts-node/register/transpile-only scripts/query-bench.ts
 *
 * It never reads .env and never touches DATABASE_URL / DB_LIVE_URL: the
 * database is created in the OS temp dir on BENCH_PG_PORT (default 5652) and
 * deleted afterwards. BENCH_ITEMS overrides the big board's size.
 */
import EmbeddedPostgres from 'embedded-postgres';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import type { SQL } from 'drizzle-orm';
import { drizzle } from 'drizzle-orm/node-postgres';
import { PgDialect } from 'drizzle-orm/pg-core';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { Pool } from 'pg';
import type { Database } from '../src/db/db.module';
import * as schema from '../src/db/schema';
import type { AuthContext } from '../src/common/auth-context';
import { BoardAccessService } from '../src/modules/access/board-access.service';
import type { QueryColumn, ViewConfig } from '../src/modules/boards/view-query';
import { BoardQueryPlan } from '../src/modules/query/board-items.service';
import { ItemQueryService } from '../src/modules/query/item-query.service';
import { RelationsService } from '../src/modules/relations/relations.service';
import { QueryCapabilitiesService } from '../src/modules/query/query-capabilities.service';
import { compileView } from '../src/modules/query/view-sql';
import { SearchService } from '../src/modules/search/search.service';

const PORT = Number(process.env.BENCH_PG_PORT ?? 5652);
const BIG = Number(process.env.BENCH_ITEMS ?? 50_000);
const OTHER_BOARDS = 9;
const OTHER_ITEMS = 5_000;
const RUNS = 5;

async function main(): Promise<void> {
  const workDir = mkdtempSync(join(tmpdir(), 'dayflow-bench-'));
  const pg = new EmbeddedPostgres({
    databaseDir: join(workDir, 'pgdata'),
    user: 'bench',
    password: 'bench',
    port: PORT,
    persistent: false,
    initdbFlags: ['--encoding=UTF8', '--locale=C'],
    onLog: () => undefined,
  });
  await pg.initialise();
  await pg.start();
  await pg.createDatabase('bench');
  const pool = new Pool({ connectionString: `postgres://bench:bench@127.0.0.1:${PORT}/bench`, max: 4 });
  try {
    await migrate(drizzle(pool), { migrationsFolder: resolve(__dirname, '..', 'drizzle') });
    const db = drizzle(pool, { schema }) as Database;
    const seeded = await seed(pool);
    await run(pool, db, seeded);
  } finally {
    await pool.end();
    await pg.stop();
    rmSync(workDir, { recursive: true, force: true });
  }
}

interface Seeded {
  accountId: string;
  userIds: string[];
  boardId: string;
  groupIds: string[];
  columns: QueryColumn[];
}

async function seed(pool: Pool): Promise<Seeded> {
  const t0 = Date.now();
  const one = async <T>(text: string, params: unknown[] = []) => (await pool.query(text, params)).rows[0] as T;
  const { id: accountId } = await one<{ id: string }>(`insert into accounts (name, slug) values ('Bench', 'bench') returning id`);
  const users = await pool.query(
    `insert into users (email) select 'user' || g || '@bench.test' from generate_series(1, 20) g returning id`,
  );
  const userIds: string[] = users.rows.map((r) => r.id);
  await pool.query(
    `insert into user_profiles (user_id, full_name) select id, 'Person ' || row_number() over () from users`,
  );
  await pool.query(
    `insert into account_members (account_id, user_id, role) select $1, id, 'member' from users`,
    [accountId],
  );
  const { id: workspaceId } = await one<{ id: string }>(
    `insert into workspaces (account_id, name) values ($1, 'Main') returning id`,
    [accountId],
  );

  const labels = [
    { id: 'todo', label: 'To do', color: 'grey', isDone: false },
    { id: 'working', label: 'Working on it', color: 'amber', isDone: false },
    { id: 'stuck', label: 'Stuck', color: 'red', isDone: false },
    { id: 'review', label: 'Review', color: 'purple', isDone: false },
    { id: 'done', label: 'Done', color: 'green', isDone: true },
  ];

  let big: Seeded | null = null;
  for (let b = 0; b <= OTHER_BOARDS; b++) {
    const size = b === 0 ? BIG : OTHER_ITEMS;
    const { id: boardId } = await one<{ id: string }>(
      `insert into boards (account_id, workspace_id, name, type) values ($1, $2, $3, $4) returning id`,
      [accountId, workspaceId, b === 0 ? 'Big board' : `Board ${b}`, b % 3 === 2 ? 'private' : 'main'],
    );
    const groupRows = await pool.query(
      `insert into groups (board_id, title, position) select $1, 'Group ' || g, g from generate_series(1, 5) g returning id`,
      [boardId],
    );
    const groupIds: string[] = groupRows.rows.map((r) => r.id);
    const cols = await pool.query(
      `insert into columns (board_id, type, title, settings, position) values
         ($1, 'status', 'Status', $2::jsonb, 1),
         ($1, 'people', 'Owner', '{}', 2),
         ($1, 'date', 'Due', '{}', 3),
         ($1, 'text', 'Notes', '{}', 4),
         ($1, 'number', 'Estimate', '{}', 5)
       returning id, type, title, settings, position`,
      [boardId, JSON.stringify({ labels })],
    );
    const byType = Object.fromEntries(cols.rows.map((c) => [c.type, c.id]));
    await pool.query(
      `insert into items (board_id, group_id, name, position, serial, created_at, updated_at)
       select $1, ($2::uuid[])[1 + g % 5], 'Task ' || g || ' ' || (array['launch','budget','hiring','design','review','falcon','café'])[1 + g % 7],
              g * 1.0, g, now() - (g % 400) * interval '1 hour', now() - (g % 97) * interval '1 hour'
       from generate_series(1, $3) g`,
      [boardId, groupIds, size],
    );
    // Status everywhere, people on 60%, dates on 80%, notes on 30%, estimates on 70%.
    await pool.query(
      `insert into column_values (item_id, column_id, value)
       select id, $2, jsonb_build_object('labelId', (array['todo','working','stuck','review','done'])[1 + (hashtext(id::text) & 2147483647) % 5])
       from items where board_id = $1`,
      [boardId, byType.status],
    );
    await pool.query(
      `insert into column_values (item_id, column_id, value)
       select id, $2, jsonb_build_object('userIds', jsonb_build_array(($3::text[])[1 + (hashtext(id::text || 'p') & 2147483647) % 20]))
       from items where board_id = $1 and (hashtext(id::text || 'q') & 2147483647) % 10 < 6`,
      [boardId, byType.people, userIds],
    );
    await pool.query(
      `insert into column_values (item_id, column_id, value)
       select id, $2, jsonb_build_object('date', to_char(current_date + ((hashtext(id::text || 'd') & 2147483647) % 360 - 180), 'YYYY-MM-DD'))
       from items where board_id = $1 and (hashtext(id::text || 'e') & 2147483647) % 10 < 8`,
      [boardId, byType.date],
    );
    await pool.query(
      `insert into column_values (item_id, column_id, value)
       select id, $2, jsonb_build_object('text', 'Notes about ' || name || ' and the roadmap')
       from items where board_id = $1 and (hashtext(id::text || 't') & 2147483647) % 10 < 3`,
      [boardId, byType.text],
    );
    await pool.query(
      `insert into column_values (item_id, column_id, value)
       select id, $2, jsonb_build_object('number', (hashtext(id::text || 'n') & 2147483647) % 1000)
       from items where board_id = $1 and (hashtext(id::text || 'm') & 2147483647) % 10 < 7`,
      [boardId, byType.number],
    );
    if (b === 0) {
      await pool.query(
        `insert into updates (board_id, item_id, author_user_id, body, body_text)
         select board_id, id, $2, '{}'::jsonb, 'Status update on ' || name || ': waiting for review from design'
         from items where board_id = $1 and serial % 3 = 0`,
        [boardId, userIds[0]],
      );
      await pool.query(
        `insert into files (board_id, item_id, uploaded_by_user_id, storage_key, file_name, mime_type, size_bytes)
         select board_id, id, $2, 'k' || serial, 'Spec ' || name || '.pdf', 'application/pdf', 1000
         from items where board_id = $1 and serial % 10 = 0`,
        [boardId, userIds[0]],
      );
      big = {
        accountId,
        userIds,
        boardId,
        groupIds,
        columns: cols.rows.map((c) => ({ id: c.id, type: c.type, title: c.title, settings: c.settings, position: c.position })),
      };
    }
  }
  await pool.query('vacuum analyze');
  const counts = await one<{ items: number; values: number }>(
    `select (select count(*) from items)::int as items, (select count(*) from column_values)::int as values`,
  );
  console.log(`Seeded ${counts.items} items / ${counts.values} cells in ${((Date.now() - t0) / 1000).toFixed(1)}s\n`);
  return big!;
}

async function explain(pool: Pool, label: string, text: string, params: unknown[]): Promise<void> {
  const times: number[] = [];
  for (let i = 0; i < RUNS; i++) {
    const t = process.hrtime.bigint();
    await pool.query(text, params);
    times.push(Number(process.hrtime.bigint() - t) / 1e6);
  }
  times.sort((a, b) => a - b);
  const plan = await pool.query(`explain (analyze, buffers, costs off) ${text}`, params);
  const lines: string[] = plan.rows.map((r) => r['QUERY PLAN']);
  const indexes = [...new Set(lines.flatMap((l) => [...l.matchAll(/(?:Index|Index Only|Bitmap Index) Scan (?:Backward )?using (\S+)|on (\S+_idx)/g)].map((m) => m[1] ?? m[2])))];
  console.log(`=== ${label}`);
  console.log(`median ${times[Math.floor(RUNS / 2)].toFixed(1)} ms (min ${times[0].toFixed(1)}, max ${times[RUNS - 1].toFixed(1)}) over ${RUNS} runs`);
  console.log(`indexes: ${indexes.join(', ') || 'none'}`);
  if (process.env.BENCH_PLANS) console.log(lines.join('\n'));
  else console.log(lines.filter((l) => /Scan|Execution Time|Planning Time/.test(l)).join('\n'));
  console.log('');
}

async function run(pool: Pool, db: Database, s: Seeded): Promise<void> {
  const caps = { icu: true, timeZone: QueryCapabilitiesService.processTimeZone() };
  const ctx = { userId: s.userIds[0], now: new Date(), memberNames: {} };
  const col = (type: string) => s.columns.find((c) => c.type === type)!.id;

  const views: Array<[string, ViewConfig]> = [
    ['paged board read, first page of a group (no filter)', {}],
    [
      'status filter (is_any_of stuck) — page',
      { filters: { conjunction: 'and', rules: [{ id: 'r', field: col('status'), operator: 'is_any_of', value: ['stuck'] }] } },
    ],
    [
      'people filter (is_any_of me) — page',
      { filters: { conjunction: 'and', rules: [{ id: 'r', field: col('people'), operator: 'is_any_of', value: ['me'] }] } },
    ],
    [
      'date filter (this_week) — page',
      { filters: { conjunction: 'and', rules: [{ id: 'r', field: col('date'), operator: 'is', value: 'this_week' }] } },
    ],
    [
      'status + people + sort by date desc — page',
      {
        filters: {
          conjunction: 'and',
          rules: [
            { id: 'a', field: col('status'), operator: 'is_none_of', value: ['done'] },
            { id: 'b', field: col('people'), operator: 'is_any_of', value: ['me'] },
          ],
        },
        sort: [{ field: col('date'), direction: 'desc' }],
      },
    ],
  ];

  for (const [label, config] of views) {
    const plan = new BoardQueryPlan(db, s.boardId, config, s.columns);
    const compiled = compileView(config, s.columns, ctx, caps, plan.refs);
    if (!compiled.ok) throw new Error(compiled.reason);
    const page = plan.groupPageQuery(compiled.view, s.groupIds[2], null, 101).toSQL();
    await explain(pool, label, page.sql, page.params);
    if (config.filters) {
      const totals = plan.totalsQuery(compiled.view, null).toSQL();
      await explain(pool, `${label.replace(' — page', '')} — per-group totals`, totals.sql, totals.params);
    }
  }

  // A deep page: keyset continuation from the middle of a group.
  {
    const plan = new BoardQueryPlan(db, s.boardId, {}, s.columns);
    const compiled = compileView({}, s.columns, ctx, caps, plan.refs);
    if (!compiled.ok) throw new Error(compiled.reason);
    const mid = await pool.query(
      `select position, id from items where board_id = $1 and group_id = $2 order by position, id offset 5000 limit 1`,
      [s.boardId, s.groupIds[2]],
    );
    const page = plan.groupPageQuery(compiled.view, s.groupIds[2], [mid.rows[0].position, mid.rows[0].id], 101).toSQL();
    await explain(pool, 'paged board read, page after 5,000 rows (keyset)', page.sql, page.params);
  }

  // Cross-board query: capture the SQL the service runs.
  const auth: AuthContext = { userId: s.userIds[0], accountId: s.accountId, role: 'member' };
  let captured: { sql: string; params: unknown[] } | null = null;
  const capturing = new Proxy(db, {
    get(target, prop, receiver) {
      if (prop === 'execute') {
        return async (query: SQL) => {
          captured ??= dialect.sqlToQuery(query);
          return { rows: [] };
        };
      }
      return Reflect.get(target, prop, receiver);
    },
  }) as Database;
  const crossBoard = new ItemQueryService(capturing, new BoardAccessService(db), new RelationsService(new BoardAccessService(db)));
  for (const [label, input] of [
    ['cross-board: assigned to me (My Work backbone)', { assigneeIds: ['me'] }],
    ['cross-board: assigned to me, not done, due this month', { assigneeIds: ['me'], done: false, dateFrom: monthStart(), dateTo: monthEnd() }],
    ['cross-board: anyone, due this month (date index drives)', { dateFrom: monthStart(), dateTo: monthEnd() }],
    ['cross-board: name contains "falcon"', { q: 'falcon' }],
  ] as const) {
    captured = null;
    await crossBoard.query(auth, { ...input, limit: 100 } as Parameters<ItemQueryService['query']>[1]);
    const q = captured as { sql: string; params: unknown[] } | null;
    if (q) await explain(pool, label, q.sql, q.params);
  }

  // Full-text search: the exact statements SearchService issues, captured by a logger.
  const logged: Array<{ sql: string; params: unknown[] }> = [];
  const loggingDb = drizzle(pool, { schema, logger: { logQuery: (q, params) => void logged.push({ sql: q, params }) } }) as Database;
  const search = new SearchService(loggingDb, new BoardAccessService(db));
  for (const [label, q] of [
    ['search "launch fal" (FTS + prefix)', 'launch fal'],
    ['search "falcn" (typo, trigram)', 'falcn'],
  ] as const) {
    logged.length = 0;
    await search.fullSearch(auth, { q, types: ['boards', 'items', 'updates', 'files', 'people'] });
    // Issue order: the six type queries in parallel, then the item-name
    // trigram fallback once full-text returned fewer than `limit`.
    const names = ['boards', 'item names (full-text)', 'text cells', 'updates', 'files', 'people', 'item names (trigram fallback)'];
    for (const [i, entry] of [...logged].entries()) {
      await explain(pool, `${label} — ${names[i] ?? `query ${i}`}`, entry.sql, entry.params);
    }
  }
}

const dialect = new PgDialect();

function monthStart(): string {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-01`;
}

function monthEnd(): string {
  const d = new Date();
  const last = new Date(d.getFullYear(), d.getMonth() + 1, 0);
  return `${last.getFullYear()}-${String(last.getMonth() + 1).padStart(2, '0')}-${String(last.getDate()).padStart(2, '0')}`;
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
