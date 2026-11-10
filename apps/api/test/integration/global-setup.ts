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

declare module 'vitest' {
  export interface ProvidedContext {
    apiUrl: string;
    databaseUrl: string;
  }
}

const apiRoot = resolve(__dirname, '..', '..');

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
  await pool.end();

  const apiLog: string[] = [];
  const child = spawn(process.execPath, ['-r', 'ts-node/register/transpile-only', 'src/main.ts'], {
    cwd: apiRoot,
    env: {
      ...process.env,
      NODE_ENV: 'test',
      PORT: String(apiPort),
      DATABASE_URL: databaseUrl,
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

  return async () => {
    if (process.env.INT_DUMP_API_LOG) console.log(apiLog.join(''));
    child.kill();
    await new Promise((r) => setTimeout(r, 300));
    await pg.stop();
    rmSync(workDir, { recursive: true, force: true });
  };
}
