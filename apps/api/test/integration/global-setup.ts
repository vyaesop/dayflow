/**
 * Integration harness: a throwaway embedded Postgres, the real migrations and
 * the real API running as a child process, exercised over HTTP/WebSocket.
 *
 * The API runs out of process because Nest's DI relies on decorator metadata
 * that vitest's esbuild transform does not emit; booting it exactly like
 * `npm run dev` also means the tests cover the real bootstrap (WS attach,
 * guards, pipes, filters).
 *
 * Safety: DB_LIVE_URL is forced empty so a developer's .env pointing at a
 * hosted database can never be picked up by a test run.
 */
import EmbeddedPostgres from 'embedded-postgres';
import { spawn, type ChildProcess } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { createServer } from 'node:net';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { drizzle } from 'drizzle-orm/node-postgres';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { Pool } from 'pg';
import type { TestProject } from 'vitest/node';
import { appRoleGrants } from '../../scripts/migrate';

declare module 'vitest' {
  export interface ProvidedContext {
    apiUrl: string;
    /** Superuser (table owner) URL: fixtures and cross-account verification. */
    databaseUrl: string;
    /** The URL the API connects with: the non-owner app role. */
    appDatabaseUrl: string;
    /** The API's DB_RLS mode (`enforce` unless INT_DB_RLS=off). */
    dbRls: 'off' | 'enforce';
  }
}

const apiRoot = resolve(__dirname, '..', '..');

/**
 * embedded-postgres registers an exit hook that ends the process with code 0,
 * replacing the failure code vitest set: a run with failed tests looked green in
 * CI. Leave first, with vitest's code, when there is one (teardown is done by then).
 */
process.prependListener('beforeExit', () => {
  if (process.exitCode) process.exit(process.exitCode);
});

function freePort(): Promise<number> {
  return new Promise((ok, fail) => {
    const srv = createServer();
    srv.unref();
    srv.on('error', fail);
    srv.listen(0, '127.0.0.1', () => {
      const { port } = srv.address() as { port: number };
      srv.close(() => ok(port));
    });
  });
}

async function waitForHealth(url: string, child: ChildProcess, timeoutMs: number): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (child.exitCode !== null) throw new Error(`API exited early with code ${child.exitCode}`);
    try {
      const res = await fetch(`${url}/healthz`);
      if (res.ok) return;
    } catch {
      // not listening yet
    }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error(`API did not become healthy within ${timeoutMs}ms`);
}

export default async function setup(project: TestProject): Promise<() => Promise<void>> {
  const workDir = mkdtempSync(join(tmpdir(), 'dayflow-int-'));
  const pgPort = await freePort();
  const apiPort = await freePort();

  const pg = new EmbeddedPostgres({
    databaseDir: join(workDir, 'pgdata'),
    user: 'dayflow',
    password: 'dayflow',
    port: pgPort,
    persistent: false,
    initdbFlags: ['--encoding=UTF8', '--locale=C'],
    onLog: () => undefined,
  });
  await pg.initialise();
  await pg.start();
  await pg.createDatabase('dayflow_test');
  const databaseUrl = `postgres://dayflow:dayflow@127.0.0.1:${pgPort}/dayflow_test`;

  const pool = new Pool({ connectionString: databaseUrl, max: 1 });
  await migrate(drizzle(pool), { migrationsFolder: join(apiRoot, 'drizzle') });
  // The API runs as a non-owner, non-superuser role with row-level security
  // enforced — the production posture (DEPLOY.md, "Database roles").
  await pool.query(`CREATE ROLE dayflow_app LOGIN PASSWORD 'dayflow_app' NOSUPERUSER NOBYPASSRLS`);
  for (const statement of appRoleGrants('dayflow_app')) await pool.query(statement);
  await pool.end();
  const appDatabaseUrl = `postgres://dayflow_app:dayflow_app@127.0.0.1:${pgPort}/dayflow_test`;
  const dbRls = process.env.INT_DB_RLS === 'off' ? 'off' : 'enforce';

  const apiLog: string[] = [];
  const child = spawn(process.execPath, ['-r', 'ts-node/register/transpile-only', 'src/main.ts'], {
    cwd: apiRoot,
    env: {
      ...process.env,
      NODE_ENV: 'test',
      PORT: String(apiPort),
      // With DB_RLS=off the API connects as the owner, like an un-migrated deployment.
      DATABASE_URL: dbRls === 'enforce' ? appDatabaseUrl : databaseUrl,
      DB_RLS: dbRls,
      DB_LIVE_URL: '',
      DIRECT_DATABASE_URL: '',
      JWT_SECRET: 'integration-test-secret-0123456789abcdef',
      OTP_DEV_ECHO: 'true',
      RESEND_API_KEY: '',
      THROTTLE_DISABLED: 'true',
      UPLOAD_DIR: join(workDir, 'uploads'),
      PUBLIC_BASE_URL: `http://127.0.0.1:${apiPort}`,
      // Drain endpoint auth and a snappy job worker (see events.int.ts).
      CRON_SECRET: 'integration-cron-secret-0123456789',
      JOBS_POLL_MS: '200',
      // Webhooks (platform.int.ts): deliver to the test's loopback server, retry fast, disable after 4 failures.
      WEBHOOK_ALLOW_PRIVATE_TARGETS: 'true',
      WEBHOOK_RETRY_BASE_MS: '200',
      WEBHOOK_MAX_ATTEMPTS: '3',
      WEBHOOK_MAX_CONSECUTIVE_FAILURES: '4',
      ...(process.env.INT_API_ENV ? JSON.parse(process.env.INT_API_ENV) : {}),
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  const capture = (chunk: Buffer) => {
    apiLog.push(chunk.toString());
    if (apiLog.length > 400) apiLog.shift();
  };
  child.stdout?.on('data', capture);
  child.stderr?.on('data', capture);

  const apiUrl = `http://127.0.0.1:${apiPort}`;
  try {
    await waitForHealth(apiUrl, child, Number(process.env.INT_STARTUP_TIMEOUT_MS ?? 180_000));
  } catch (err) {
    child.kill();
    await pg.stop();
    throw new Error(`${(err as Error).message}\n--- API log ---\n${apiLog.join('')}`);
  }

  project.provide('apiUrl', apiUrl);
  project.provide('databaseUrl', databaseUrl);
  project.provide('appDatabaseUrl', appDatabaseUrl);
  project.provide('dbRls', dbRls);

  return async () => {
    if (process.env.INT_DUMP_API_LOG) console.log(apiLog.join(''));
    child.kill();
    await new Promise((r) => setTimeout(r, 300));
    await pg.stop();
    rmSync(workDir, { recursive: true, force: true });
  };
}
