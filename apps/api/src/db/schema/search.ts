import { customType } from 'drizzle-orm/pg-core';
import { sql, type SQL } from 'drizzle-orm';

/**
 * Full-text search plumbing shared by the tables that carry a `search_vector`.
 *
 * `dayflow_search` is a text search configuration created by a hand-written
 * migration (see `drizzle/*_search_extensions.sql`): a copy of `simple` with
 * `unaccent` in front, so "cafe" finds "Café" and nothing is stemmed — board
 * content is multilingual, and a stemmer for the wrong language does more harm
 * than good. `to_tsvector(regconfig, text)` is immutable, so the vectors can be
 * stored as generated columns and stay correct without triggers.
 */
export const SEARCH_CONFIG = 'dayflow_search';

/** Postgres `tsvector`; drizzle has no built-in for it. Read back as its text form. */
export const tsvector = customType<{ data: string; driverData: string }>({
  dataType() {
    return 'tsvector';
  },
});

/** `to_tsvector('dayflow_search', <expr>)`, the one expression every index and query must share. */
export function toSearchVector(expression: SQL): SQL {
  return sql`to_tsvector('dayflow_search'::regconfig, ${expression})`;
}
