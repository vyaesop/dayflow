/**
 * Differential test: the SQL view compiler against the in-memory engine.
 *
 * `applyView` (view-query.ts) is the specification. For random boards and
 * many random filter/sort configs, the paged endpoint (SQL path, walked page
 * by page with random page sizes so the keyset cursor is exercised) must
 * return exactly the ids `applyView` keeps, in exactly its order, and the
 * same per-group totals.
 *
 * Reproduce a failure with DIFF_SEED=<seed printed in the failure>.
 */
import { beforeAll, describe, expect, it } from 'vitest';
import {
  applyView,
  DATE_PRESETS,
  operatorsFor,
  fieldKind,
  SORT_META_FIELDS,
  validateViewConfig,
  type FilterRule,
  type QueryColumn,
  type SortRule,
  type ViewConfig,
} from '../../src/modules/boards/view-query';
import { addMember, expectStatus, signup, type Session } from './client';
import { buildBoard, randomDay, randomText, type Fixture } from './board-fixture';
import { Rng, seedFromEnv } from './random';

const SEED = seedFromEnv('DIFF_SEED', 20261101);
const CONFIGS_PER_BOARD = Number(process.env.DIFF_CONFIGS ?? 160);

interface BoardJson {
  columns: Array<QueryColumn & { scope: string }>;
  groups: Array<{ id: string; title: string; position: number; items: Array<Record<string, unknown> & { id: string }> }>;
  members: Array<{ userId: string; fullName: string }>;
}

function randomRule(rng: Rng, fx: Fixture, columns: QueryColumn[], id: number): FilterRule | null {
  const field = rng.pick(['name', 'group', ...columns.map((c) => c.id)]);
  const kind = fieldKind(field, columns);
  if (!kind) return null;
  const operator = rng.pick(operatorsFor(kind));
  const column = columns.find((c) => c.id === field);
  const rule: FilterRule = { id: `r${id}`, field, operator };

  switch (operator) {
    case 'is_empty':
    case 'is_not_empty':
    case 'is_checked':
    case 'is_not_checked':
      return rule;
    case 'contains':
    case 'not_contains':
    case 'is':
    case 'is_not': {
      if (kind === 'date') {
        rule.value = rng.chance(0.6) ? rng.pick(DATE_PRESETS) : randomDay(rng);
        return rule;
      }
      const sample = rng.pick(fx.textSamples);
      const choices = [
        sample,
        sample.toUpperCase(),
        sample.slice(0, rng.int(1, Math.max(1, sample.length))),
        randomText(rng).toLowerCase(),
        '',
        'example',
        'main st',
      ];
      rule.value = rng.pick(choices);
      return rule;
    }
    case 'is_before':
    case 'is_after':
      rule.value = rng.chance(0.5) ? rng.pick(DATE_PRESETS) : randomDay(rng);
      return rule;
    case 'is_between': {
      const a = randomDay(rng);
      const b = randomDay(rng);
      // Unordered bounds are legal and match nothing; keep some.
      rule.value = rng.chance(0.8) ? [a < b ? a : b, a < b ? b : a] : [a, b];
      return rule;
    }
    case 'is_any_of':
    case 'is_none_of': {
      let pool: string[];
      if (kind === 'group') pool = fx.groupIds;
      else if (kind === 'people') pool = [...fx.userIds, 'me'];
      else if (column?.type === 'status') {
        pool = [...((column.settings as { labels: Array<{ id: string }> }).labels.map((l) => l.id)), 'deleted-label', 'nope'];
      } else if (column?.type === 'approval') {
        pool = ['not_started', 'pending', 'approved', 'rejected', 'step:0', 'step:1', 'step:01', 'me', ...fx.userIds];
      } else pool = ['opt-a', 'opt-b', 'opt-c', 'opt-gone'];
      rule.value = rng.subset(pool, 3);
      return rule;
    }
    case 'eq':
    case 'neq':
    case 'gt':
    case 'gte':
    case 'lt':
    case 'lte': {
      const n = column?.type === 'rating' ? rng.int(0, 6) : (column?.type === 'number' || column?.type === 'currency') && fx.numberSamples.length && rng.chance(0.6)
        ? rng.pick(fx.numberSamples)
        : rng.int(-30, 300);
      rule.value = n;
      return rule;
    }
    case 'within_bbox':
      rule.value = rng.pick([[-10, -10, 10, 10], [38, 8, 39.5, 10], [-180, -90, 180, 90]]);
      return rule;
    default:
      return null;
  }
}

function randomConfig(rng: Rng, fx: Fixture, columns: QueryColumn[]): ViewConfig {
  const rules: FilterRule[] = [];
  const n = rng.pick([0, 1, 1, 2, 2, 3, 4]);
  for (let i = 0; i < n; i++) {
    const rule = randomRule(rng, fx, columns, i);
    if (rule) rules.push(rule);
  }
  const sortFields = [...SORT_META_FIELDS, ...columns.map((c) => c.id)];
  const sort: SortRule[] = Array.from({ length: rng.pick([0, 1, 1, 2, 3]) }, () => ({
    field: rng.pick(sortFields),
    direction: rng.pick(['asc', 'desc'] as const),
  }));
  const config: ViewConfig = {};
  if (rules.length || rng.chance(0.3)) config.filters = { conjunction: rng.pick(['and', 'or'] as const), rules };
  if (sort.length) config.sort = sort;
  return config;
}

async function sqlIds(
  session: Session,
  boardId: string,
  config: ViewConfig,
  groupId: string | undefined,
  rng: Rng,
): Promise<{ ids: string[]; totals: { total: number; groups: Record<string, number> } }> {
  const ids: string[] = [];
  let cursor: string | undefined;
  let totals: { total: number; groups: Record<string, number> } | null = null;
  let guard = 0;
  do {
    const res = expectStatus(
      await session.call('POST', `/v1/boards/${boardId}/items/query`, {
        filters: config.filters,
        sort: config.sort ?? [],
        groupId,
        limit: rng.pick([1, 3, 7, 25, 60, 500]),
        cursor,
      }),
      200,
    );
    expect(res.body.evaluation, res.body.fallbackReason).toBe('sql');
    if (!cursor) totals = res.body.totals;
    ids.push(...res.body.items.map((i: { id: string }) => i.id));
    cursor = res.body.nextCursor ?? undefined;
    if (++guard > 2000) throw new Error('paging did not terminate');
  } while (cursor);
  return { ids, totals: totals! };
}

describe('view compiler ≡ applyView (differential)', () => {
  let alice: Session;
  let bob: Session;
  let carol: Session;

  beforeAll(async () => {
    alice = await signup({ fullName: 'Alice Zephyr' });
    bob = await addMember(alice, 'member');
    carol = await addMember(alice, 'member');
  });

  const boards: Array<{ label: string; items: number; emptiness: number; calendar?: 'ethiopian'; weekStart?: 'sunday' }> = [
    { label: 'dense board', items: 180, emptiness: 0.25 },
    { label: 'sparse board', items: 90, emptiness: 0.7 },
    // The requester sees the Ethiopian calendar: month/quarter/year presets are
    // EC ones (Pagume its own month) and weeks start on the org's Sunday.
    { label: 'ethiopian-calendar board', items: 120, emptiness: 0.3, calendar: 'ethiopian', weekStart: 'sunday' },
  ];

  for (const [index, spec] of boards.entries()) {
    it(`${spec.label}: ${CONFIGS_PER_BOARD} random configs agree (seed ${SEED + index})`, { timeout: 600_000 }, async () => {
      const rng = new Rng(SEED + index);
      if (spec.calendar) {
        expectStatus(await alice.call('PATCH', '/v1/me', { calendarDisplay: spec.calendar }), 200);
        expectStatus(await alice.call('PATCH', '/v1/account/settings', { locale: { weekStart: spec.weekStart } }), 200);
      }
      const presetCtx = spec.calendar ? { calendar: spec.calendar, weekStart: spec.weekStart } : {};
      const fx = await buildBoard(alice, [bob, carol], rng, { items: spec.items, emptiness: spec.emptiness });
      const board = expectStatus(await alice.call<BoardJson>('GET', `/v1/boards/${fx.boardId}`), 200).body;
      const columns: QueryColumn[] = board.columns.map((c) => ({ ...c }));
      const groups = board.groups.map((g) => ({
        id: g.id,
        title: g.title,
        position: g.position,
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
      const memberNames = Object.fromEntries(board.members.map((m) => [m.userId, m.fullName]));

      let compared = 0;
      let nonEmpty = 0;
      let partial = 0;
      let sorted = 0;
      const allIds = groups.reduce((n, g) => n + g.items.length, 0);
      for (let n = 0; n < CONFIGS_PER_BOARD; n++) {
        const config = validateViewConfig(randomConfig(rng, fx, columns), columns, fx.groupIds);
        const groupId = rng.chance(0.2) ? rng.pick(fx.groupIds) : undefined;
        const applied = applyView(groups, config, columns, { userId: alice.userId, now: new Date(), memberNames, ...presetCtx });
        const scoped = groupId ? applied.filter((g) => g.id === groupId) : applied;
        const expected = scoped.flatMap((g) => g.items.map((i) => i.id));

        const actual = await sqlIds(alice, fx.boardId, config, groupId, rng);
        const context = `seed=${SEED + index} config#${n} groupId=${groupId ?? '-'}\n${JSON.stringify(config)}`;
        expect(actual.ids, context).toEqual(expected);
        expect(actual.totals.total, context).toBe(expected.length);
        for (const g of applied) {
          expect(actual.totals.groups[g.id] ?? 0, `${context}\ngroup ${g.id}`).toBe(groupId && g.id !== groupId ? 0 : g.items.length);
        }
        compared++;
        if (expected.length > 0) nonEmpty++;
        if (expected.length > 0 && expected.length < allIds) partial++;
        if (config.sort?.length && expected.length > 1) sorted++;
      }
      expect(compared).toBe(CONFIGS_PER_BOARD);
      // Guard against a vacuous pass: most configs must keep something, many
      // must keep a strict subset, and many must actually reorder.
      expect(nonEmpty).toBeGreaterThan(CONFIGS_PER_BOARD * 0.4);
      expect(partial).toBeGreaterThan(CONFIGS_PER_BOARD * 0.2);
      expect(sorted).toBeGreaterThan(CONFIGS_PER_BOARD * 0.2);
      if (spec.calendar) {
        expectStatus(await alice.call('PATCH', '/v1/me', { calendarDisplay: null }), 200);
        expectStatus(await alice.call('PATCH', '/v1/account/settings', { locale: { weekStart: 'monday' } }), 200);
      }
    });
  }
});
