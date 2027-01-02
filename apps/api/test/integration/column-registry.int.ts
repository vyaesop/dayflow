/**
 * Registry-driven differential: for every column type the registry declares
 * SQL-compilable, every operator of its filter kind, values drawn from the
 * board through the type's own in-memory accessor, and a sort on the column,
 * the SQL path (paged items endpoint) must keep exactly what `applyView`
 * keeps, in its order. Nothing here is per type: a new definition is covered
 * as soon as the fixture can create and fill its column (the first test
 * fails until it can).
 *
 * Reproduce a failure with REGISTRY_SEED=<seed printed in the failure>.
 */
import { beforeAll, describe, expect, it } from 'vitest';
import { applyView, DATE_PRESETS, operatorsFor, validateViewConfig, type QueryColumn, type ViewConfig } from '../../src/modules/boards/view-query';
import { columnTypes } from '../../src/modules/columns/registry';
import { addMember, expectStatus, signup, type Session } from './client';
import { ALL_TYPES, buildBoard, type Fixture } from './board-fixture';
import { Rng, seedFromEnv } from './random';

const SEED = seedFromEnv('REGISTRY_SEED', 20261115);

/** Types whose views compile to SQL: stored or item-derived, filterable, not `'in-memory'`. */
const SQL_TYPES = columnTypes.ids((d) => d.sql !== 'in-memory' && d.filter !== null);

interface BoardJson {
  columns: Array<QueryColumn & { scope: string }>;
  groups: Array<{ id: string; title: string; position: number; items: Array<Record<string, unknown> & { id: string }> }>;
  members: Array<{ userId: string; fullName: string }>;
}

async function sqlIds(session: Session, boardId: string, config: ViewConfig): Promise<string[]> {
  const ids: string[] = [];
  let cursor: string | undefined;
  do {
    const res = expectStatus(
      await session.call('POST', `/v1/boards/${boardId}/items/query`, { filters: config.filters, sort: config.sort ?? [], limit: 500, cursor }),
      200,
    );
    expect(res.body.evaluation, res.body.fallbackReason).toBe('sql');
    ids.push(...res.body.items.map((i: { id: string }) => i.id));
    cursor = res.body.nextCursor ?? undefined;
  } while (cursor);
  return ids;
}

describe('column type registry: SQL ≡ in-memory per type and operator', () => {
  let alice: Session;
  let fx: Fixture;
  let board: BoardJson;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Registry Owner' });
    const bob = await addMember(alice, 'member');
    fx = await buildBoard(alice, [bob], new Rng(SEED), { items: 120, emptiness: 0.4, name: 'Registry board' });
    board = expectStatus(await alice.call<BoardJson>('GET', `/v1/boards/${fx.boardId}`), 200).body;
  });

  it('the fixture creates and fills a column of every SQL-compilable type', () => {
    expect(SQL_TYPES.filter((t) => !(ALL_TYPES as readonly string[]).includes(t))).toEqual([]);
  });

  it(`every operator of every SQL type agrees with applyView (seed ${SEED})`, { timeout: 600_000 }, async () => {
    const rng = new Rng(SEED + 1);
    const columns: QueryColumn[] = board.columns.map((c) => ({ ...c }));
    const groups = board.groups.map((g) => ({
      ...g,
      items: g.items.map((i) => ({
        id: i.id,
        name: i.name as string,
        position: i.position as number,
        values: i.values as Record<string, unknown>,
        serial: i.serial as number,
        createdAt: i.createdAt as string,
        updatedAt: i.updatedAt as string,
        groupId: g.id,
      })),
    }));
    const allItems = groups.flatMap((g) => g.items.map((item, n) => ({ ...item, autoNumber: n + 1 })));
    const memberNames = Object.fromEntries(board.members.map((m) => [m.userId, m.fullName]));
    const ctx = { userId: alice.userId, now: new Date(), memberNames };

    let compared = 0;
    for (const column of columns.filter((c) => c.scope === 'items' && SQL_TYPES.includes(c.type))) {
      const filter = columnTypes.get(column.type).filter!;
      const kind = filter.kind(column)!;
      // Candidate rule values come from the cells themselves, read by the type's accessor.
      const observed = allItems.map((item) => filter.value((item.values[column.id] ?? null) as Record<string, unknown> | null, item, column, kind));
      const scalars = [...new Set(observed.flatMap((v) => (Array.isArray(v) ? v : v === null ? [] : [v])))];
      const valuesFor = (op: string): unknown[] => {
        if (['is_empty', 'is_not_empty', 'is_checked', 'is_not_checked'].includes(op)) return [undefined];
        if (op === 'is_between') {
          const days = scalars.filter((v): v is string => typeof v === 'string').sort();
          return days.length ? [[days[0], rng.pick(days)]] : [['2026-01-01', '2026-12-31']];
        }
        if (op === 'within_bbox') return [[-10, -10, 10, 10], [38, 8, 39.5, 10], [-180, -90, 180, 90]];
        if (kind === 'date') return [rng.pick(DATE_PRESETS), ...(scalars.length ? [rng.pick(scalars)] : [])];
        if (kind === 'number') return scalars.length ? [rng.pick(scalars), 0] : [0];
        if (op === 'is_any_of' || op === 'is_none_of') {
          const ids = scalars.filter((v): v is string => typeof v === 'string');
          return [rng.subset(ids, 2), kind === 'people' || filter.resolvesMe ? ['me'] : ['nope']];
        }
        const texts = scalars.filter((v): v is string => typeof v === 'string');
        return texts.length ? [rng.pick(texts), rng.pick(texts).slice(0, 2).toUpperCase()] : ['x'];
      };

      for (const op of operatorsFor(kind)) {
        for (const value of valuesFor(op)) {
          const config = validateViewConfig(
            {
              filters: { conjunction: 'and', rules: [{ id: 'r', field: column.id, operator: op, value }] },
              sort: [{ field: column.id, direction: rng.pick(['asc', 'desc'] as const) }],
            },
            columns,
            fx.groupIds,
          );
          const expected = applyView(groups, config, columns, ctx).flatMap((g) => g.items.map((i) => i.id));
          const actual = await sqlIds(alice, fx.boardId, config);
          expect(actual, `${column.type} ${op} ${JSON.stringify(value)}`).toEqual(expected);
          compared++;
        }
      }
    }
    expect(compared).toBeGreaterThan(SQL_TYPES.length * 3);
  });
});
