/**
 * Boots an extra API process against the harness database with its own
 * environment — for behaviour that only exists under configuration the
 * shared API does not run with (S3 storage, a metrics token, JSON logs) and
 * for tests that need to stop a process (graceful shutdown).
 *
 * Same safety rule as global-setup: DB_LIVE_URL is always forced empty.
 */
import { spawn, type ChildProcess } from 'node:child_process';
import { createServer } from 'node:net';
import { resolve } from 'node:path';
import { inject } from 'vitest';

const apiRoot = resolve(__dirname, '..', '..');

export interface SpawnedApi {
  url: string;
  child: ChildProcess;
  /** Everything the process wrote to stdout/stderr so far. */
  output: () => string;
  /** Sends `signal` and resolves with the exit code (null when killed outright). */
  stop: (signal?: NodeJS.Signals) => Promise<number | null>;
}

export function freePort(): Promise<number> {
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

export async function spawnApi(env: Record<string, string>): Promise<SpawnedApi> {
  const port = await freePort();
  const chunks: string[] = [];
  const child = spawn(process.execPath, ['-r', 'ts-node/register/transpile-only', 'src/main.ts'], {
    cwd: apiRoot,
    env: {
      ...process.env,
      NODE_ENV: 'test',
      PORT: String(port),
      DATABASE_URL: inject('dbRls') === 'enforce' ? inject('appDatabaseUrl') : inject('databaseUrl'),
      DB_RLS: inject('dbRls'),
      DB_LIVE_URL: '',
      DIRECT_DATABASE_URL: '',
      JWT_SECRET: 'integration-test-secret-0123456789abcdef',
      OTP_DEV_ECHO: 'true',
      RESEND_API_KEY: '',
      THROTTLE_DISABLED: 'true',
      PUBLIC_BASE_URL: `http://127.0.0.1:${port}`,
      ...env,
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  child.stdout?.on('data', (c: Buffer) => chunks.push(c.toString()));
  child.stderr?.on('data', (c: Buffer) => chunks.push(c.toString()));
  const exited = new Promise<number | null>((r) => child.once('exit', (code) => r(code)));

  const url = `http://127.0.0.1:${port}`;
  const deadline = Date.now() + Number(process.env.INT_STARTUP_TIMEOUT_MS ?? 180_000);
  for (;;) {
    if (child.exitCode !== null) throw new Error(`API exited early (${child.exitCode}):\n${chunks.join('')}`);
    try {
      if ((await fetch(`${url}/healthz`)).ok) break;
    } catch {
      // not listening yet
    }
    if (Date.now() > deadline) {
      child.kill();
      throw new Error(`API did not become healthy:\n${chunks.join('')}`);
    }
    await new Promise((r) => setTimeout(r, 250));
  }

  return {
    url,
    child,
    output: () => chunks.join(''),
    stop: async (signal = 'SIGTERM') => {
      if (child.exitCode === null) child.kill(signal);
      return exited;
    },
  };
}
