import { drizzle } from 'drizzle-orm/node-postgres';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { Pool } from 'pg';
import { join } from 'node:path';

/**
 * Privileges for the application role used with `DB_RLS=enforce` (see
 * DEPLOY.md, "Database roles"): data access only — it owns nothing, so the
 * row-level security policies apply to it. Idempotent; re-run after every
 * migration (tables created later are covered by the default privileges of
 * the role that runs migrations).
 */
export function appRoleGrants(role: string): string[] {
  if (!/^[a-z_][a-z0-9_]{0,62}$/.test(role)) throw new Error(`Invalid DB_APP_ROLE: ${role}`);
  const r = `"${role}"`;
  return [
    `GRANT USAGE ON SCHEMA public TO ${r}`,
    `GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO ${r}`,
    `GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO ${r}`,
    `ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO ${r}`,
    `ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO ${r}`,
  ];
}

async function main(): Promise<void> {
  // Blank values count as unset (as in DbModule), so `DB_LIVE_URL=` switches
  // the hosted database off instead of shadowing DATABASE_URL with ''.
  const url = [process.env.DIRECT_DATABASE_URL, process.env.DB_LIVE_URL, process.env.DATABASE_URL]
    .map((v) => v?.trim())
    .find(Boolean);
  if (!url) {
    // No silent localhost fallback: a misconfigured environment must fail
    // loudly rather than migrate the wrong database.
    console.error(
      'No database URL configured. Set DIRECT_DATABASE_URL, DB_LIVE_URL, or DATABASE_URL before running migrations.',
    );
    process.exit(1);
  }

  const target = new URL(url);
  console.log(`Running migrations against ${target.hostname}${target.pathname} ...`);

  const pool = new Pool({ connectionString: url, max: 1 });
  const db = drizzle(pool);
  await migrate(db, { migrationsFolder: join(__dirname, '..', 'drizzle') });
  // DB_APP_ROLE: grant the (separately created) row-level-security app role access.
  const appRole = process.env.DB_APP_ROLE?.trim();
  if (appRole) {
    for (const statement of appRoleGrants(appRole)) await pool.query(statement);
    console.log(`Granted data access to app role "${appRole}".`);
  }
  await pool.end();
  console.log('Migrations complete.');
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}
