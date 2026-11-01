#!/usr/bin/env node
/**
 * Logical backup of the Dayflow database with pg_dump.
 *
 *   DIRECT_DATABASE_URL=postgres://… npm run db:backup -w @dayflow/api
 *   npm run db:backup -w @dayflow/api -- --out backups/before-0004.dump
 *   npm run db:backup -w @dayflow/api -- --dry-run      # print the plan, dump nothing
 *
 * URL precedence matches scripts/migrate.ts: DIRECT_DATABASE_URL, then
 * DB_LIVE_URL, then DATABASE_URL — the direct (non-pooled) URL first, because
 * pg_dump holds one long transaction that a transaction-mode pooler (Neon's
 * `-pooler` host, PgBouncer) can cut off. Blank values count as unset. There
 * is deliberately no localhost fallback and no .env loading: a backup must
 * name its database explicitly, never guess one.
 *
 * Output is pg_dump's custom format (-Fc): compressed, and restorable
 * selectively with pg_restore (see DEPLOY.md → "Restore"). Ownership and
 * grants are omitted so a dump restores into a database with different roles
 * (e.g. Neon → local, or a fresh Neon branch).
 *
 * Requires pg_dump on PATH whose major version is >= the server's (Neon runs
 * 16/17: install postgresql-client-17).
 */
import { spawn } from 'node:child_process';
import { mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

/** Same order as migrate.ts; blank strings are ignored so `DB_LIVE_URL=` can switch the hosted DB off. */
export function resolveDatabaseUrl(env) {
  for (const name of ['DIRECT_DATABASE_URL', 'DB_LIVE_URL', 'DATABASE_URL']) {
    const value = env[name]?.trim();
    if (value) return { name, url: value };
  }
  return null;
}

/**
 * Splits the password out of the URL so it travels in PGPASSWORD rather than
 * on the command line, where any user on the host could read it from `ps`.
 */
export function connectionFor(url) {
  const parsed = new URL(url);
  const password = decodeURIComponent(parsed.password);
  parsed.password = '';
  return {
    dbname: parsed.toString(),
    password,
    label: `${parsed.hostname}${parsed.pathname}`,
    database: parsed.pathname.replace(/^\//, '') || 'postgres',
    host: parsed.hostname,
  };
}

export function defaultOutFile(conn, now = new Date()) {
  const stamp = now.toISOString().replace(/[:.]/g, '-').replace(/-\d{3}Z$/, 'Z');
  const host = conn.host.replace(/[^A-Za-z0-9.-]/g, '_');
  return resolve('backups', `dayflow-${host}-${conn.database}-${stamp}.dump`);
}

export function pgDumpArgs(conn, outFile) {
  return ['--format=custom', '--no-owner', '--no-acl', '--verbose', `--file=${outFile}`, `--dbname=${conn.dbname}`];
}

function parseArgs(argv) {
  const opts = { out: null, dryRun: false, help: false };
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === '--dry-run') opts.dryRun = true;
    else if (arg === '--help' || arg === '-h') opts.help = true;
    else if (arg === '--out') opts.out = argv[++i];
    else if (arg.startsWith('--out=')) opts.out = arg.slice(6);
    else throw new Error(`Unknown argument: ${arg}`);
  }
  return opts;
}

async function main() {
  let opts;
  try {
    opts = parseArgs(process.argv.slice(2));
  } catch (err) {
    console.error(err.message);
    process.exit(2);
  }
  if (opts.help) {
    console.log('Usage: backup.mjs [--out <file.dump>] [--dry-run]\nReads DIRECT_DATABASE_URL, DB_LIVE_URL or DATABASE_URL.');
    return;
  }

  const target = resolveDatabaseUrl(process.env);
  if (!target) {
    console.error(
      'No database URL configured. Set DIRECT_DATABASE_URL, DB_LIVE_URL, or DATABASE_URL explicitly before taking a backup.',
    );
    process.exit(1);
  }

  let conn;
  try {
    conn = connectionFor(target.url);
  } catch {
    console.error(`${target.name} is not a valid postgres:// URL.`);
    process.exit(1);
  }
  const outFile = resolve(opts.out ?? defaultOutFile(conn));
  console.log(`Backing up ${conn.label} (from ${target.name}) to ${outFile}`);
  if (opts.dryRun) {
    // The URL (even without its password) stays out of the printed command.
    console.log(`pg_dump ${pgDumpArgs(conn, outFile).filter((a) => !a.startsWith('--dbname')).join(' ')}`);
    return;
  }

  mkdirSync(dirname(outFile), { recursive: true });
  const child = spawn('pg_dump', pgDumpArgs(conn, outFile), {
    stdio: ['ignore', 'inherit', 'inherit'],
    env: { ...process.env, PGPASSWORD: conn.password },
  });
  child.on('error', (err) => {
    if (err.code === 'ENOENT') {
      console.error('pg_dump was not found on PATH. Install the PostgreSQL client tools (same or newer major version as the server).');
    } else {
      console.error(err);
    }
    process.exit(1);
  });
  child.on('exit', (code) => {
    if (code === 0) {
      console.log(`Backup complete: ${outFile}`);
    } else {
      console.error(`pg_dump exited with code ${code}; the file at ${outFile} is incomplete.`);
    }
    process.exit(code ?? 1);
  });
}

// Run only when executed directly, so the helpers above stay importable.
if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  void main();
}
