import { sql, type AnyColumn, type SQL } from 'drizzle-orm';

/**
 * `column = any($1::uuid[])` — membership with ONE bind parameter however many
 * values there are.
 *
 * drizzle's `inArray(column, values)` expands to `in ($1, $2, …)`, one
 * parameter per value, and Postgres' wire protocol caps a statement at 65,535
 * parameters: a board past that many items simply failed to load. Prefer a
 * join or a subquery when the set comes from the database anyway; use this
 * when the ids really are in hand.
 */
export function anyOf(column: AnyColumn | SQL, values: readonly string[], type: 'uuid' | 'text' = 'uuid'): SQL {
  return sql`${column} = any(${sql.param([...values])}::${sql.raw(type)}[])`;
}
