import { Inject, Injectable, Logger } from '@nestjs/common';
import { sql } from 'drizzle-orm';
import { Database, DRIZZLE } from '../../db/db.module';
import type { SqlCapabilities } from './view-sql';

/**
 * What the database can do for the view compiler, probed once per process.
 *
 * Exact parity with the in-memory engine needs ICU (Unicode case mapping and
 * `localeCompare`-like ordering) and the API's IANA time zone (calendar days
 * of timestamps). Every hosted Postgres we target has both; the probe exists
 * so a database without them degrades to in-memory evaluation instead of
 * returning different results.
 */
@Injectable()
export class QueryCapabilitiesService {
  private readonly logger = new Logger(QueryCapabilitiesService.name);
  private probe: Promise<SqlCapabilities> | null = null;

  constructor(@Inject(DRIZZLE) private readonly db: Database) {}

  /** The API process's zone, the one `formatLocalDay` (local calendar) uses. */
  static processTimeZone(): string {
    return Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
  }

  get(): Promise<SqlCapabilities> {
    this.probe ??= this.run().catch((err) => {
      // A failed probe must not wedge the endpoint; retry next time.
      this.probe = null;
      throw err;
    });
    return this.probe;
  }

  private async run(): Promise<SqlCapabilities> {
    const zone = QueryCapabilitiesService.processTimeZone();
    const result = await this.db.execute<{ icu: boolean; tz: boolean }>(sql`
      select exists(select 1 from pg_collation where collname = 'und-x-icu') as icu,
             exists(select 1 from pg_timezone_names where name = ${zone}) as tz
    `);
    const row = result.rows[0];
    const caps: SqlCapabilities = { icu: !!row?.icu, timeZone: row?.tz ? zone : null };
    if (!caps.icu || !caps.timeZone) {
      this.logger.warn(`View queries will fall back to memory for some configs: icu=${caps.icu} timeZone=${caps.timeZone ?? `unknown (${zone})`}`);
    }
    return caps;
  }
}
