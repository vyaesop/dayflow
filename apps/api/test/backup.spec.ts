import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';

const script = resolve(__dirname, '..', 'scripts', 'backup.mjs');

/** Runs the script with only the given database variables set (never the developer's real ones). */
function run(env: Record<string, string>, args: string[] = ['--dry-run']) {
  const clean = { ...process.env };
  for (const name of ['DIRECT_DATABASE_URL', 'DB_LIVE_URL', 'DATABASE_URL', 'PGPASSWORD']) delete clean[name];
  const out = spawnSync(process.execPath, [script, ...args], { env: { ...clean, ...env }, encoding: 'utf8' });
  return { code: out.status, output: `${out.stdout}${out.stderr}` };
}

describe('scripts/backup.mjs', () => {
  it('refuses to run without an explicit database URL', () => {
    const { code, output } = run({});
    expect(code).toBe(1);
    expect(output).toMatch(/No database URL configured/);
  });

  it('treats blank variables as unset', () => {
    expect(run({ DIRECT_DATABASE_URL: '', DB_LIVE_URL: '  ', DATABASE_URL: '' }).code).toBe(1);
  });

  it('prefers the direct URL, then DB_LIVE_URL, then DATABASE_URL — like migrate.ts', () => {
    const urls = {
      DIRECT_DATABASE_URL: 'postgres://u:p@direct.example/db1',
      DB_LIVE_URL: 'postgres://u:p@live.example/db2',
      DATABASE_URL: 'postgres://u:p@local.example/db3',
    };
    expect(run(urls).output).toContain('direct.example/db1 (from DIRECT_DATABASE_URL)');
    expect(run({ ...urls, DIRECT_DATABASE_URL: '' }).output).toContain('live.example/db2 (from DB_LIVE_URL)');
    expect(run({ DATABASE_URL: urls.DATABASE_URL, DB_LIVE_URL: '' }).output).toContain('local.example/db3 (from DATABASE_URL)');
  });

  it('never prints the password and writes a restorable custom-format dump', () => {
    const { code, output } = run({ DATABASE_URL: 'postgres://dayflow:s3cret-pw@db.example:5432/dayflow?sslmode=require' }, [
      '--dry-run',
      '--out',
      'x.dump',
    ]);
    expect(code).toBe(0);
    expect(output).not.toContain('s3cret-pw');
    expect(output).toContain('--format=custom --no-owner --no-acl');
    expect(output).toContain(resolve('x.dump'));
  });

  it('rejects unknown flags', () => {
    expect(run({ DATABASE_URL: 'postgres://u:p@h/db' }, ['--yolo']).code).toBe(2);
  });
});
