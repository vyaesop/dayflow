import { sql, type SQL } from 'drizzle-orm';
import { PgDialect } from 'drizzle-orm/pg-core';
import { describe, expect, it } from 'vitest';
import type { QueryColumn, QueryContext, ViewConfig } from '../boards/view-query';
import {
  compileView,
  dateTarget,
  keysetAfter,
  keyTuple,
  orderBy,
  referencedColumnIds,
  usesAutoNumber,
  type CompiledSortKey,
  type SqlCapabilities,
  type ViewSqlRefs,
} from './view-sql';

const dialect = new PgDialect();
const render = (q: SQL) => dialect.sqlToQuery(q);

const columns: QueryColumn[] = [
  { id: 'c-status', type: 'status', title: 'Status', position: 1, settings: { labels: [{ id: 'todo' }, { id: 'done' }] } },
  { id: 'c-people', type: 'people', title: 'Owner', position: 2, settings: {} },
  { id: 'c-date', type: 'date', title: 'Due', position: 3, settings: {} },
  { id: 'c-text', type: 'text', title: 'Notes', position: 4, settings: {} },
  { id: 'c-num', type: 'number', title: 'Cost', position: 5, settings: {} },
  { id: 'c-auto', type: 'auto_number', title: '#', position: 6, settings: {} },
  { id: 'c-created', type: 'creation_log', title: 'Created', position: 7, settings: {} },
  { id: 'c-tags', type: 'tags', title: 'Tags', position: 8, settings: { options: [{ id: 'a' }, { id: 'b' }] } },
];
const ctx: QueryContext = { userId: 'u-me', now: new Date(2026, 10, 4, 15, 0), memberNames: { 'u-1': 'Ann' } };
const caps: SqlCapabilities = { icu: true, timeZone: 'Europe/Berlin' };
const refs: ViewSqlRefs = {
  cell: (id) => sql.raw(`"cv_${id}"."value"`),
  autoNumber: () => sql.raw('"auto"."n"'),
};

function compile(config: ViewConfig, c: SqlCapabilities = caps) {
  return compileView(config, columns, ctx, c, refs);
}

function where(config: ViewConfig, context: QueryContext = ctx) {
  const result = compileView(config, columns, context, caps, refs);
  if (!result.ok) throw new Error(result.reason);
  return render(result.view.where);
}

describe('compileView', () => {
  it('is TRUE without rules and FALSE for unknown fields or operators', () => {
    expect(where({}).sql).toBe('true');
    expect(where({ filters: { conjunction: 'and', rules: [] } }).sql).toBe('true');
    expect(where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'nope', operator: 'is_empty' }] } }).sql).toBe('(false)');
    expect(where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-num', operator: 'contains', value: 'x' }] } }).sql).toBe(
      '(false)',
    );
  });

  it('resolves "me" in people filters and drops it without a user', () => {
    const q = where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-people', operator: 'is_any_of', value: ['me', 'u-1'] }] } });
    // Each wanted id also probes `teamIds` (People cells may assign teams).
    expect(q.params).toEqual(['{"userIds":["u-me"]}', '{"teamIds":["u-me"]}', '{"userIds":["u-1"]}', '{"teamIds":["u-1"]}']);
    const withTeams = where(
      { filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-people', operator: 'is_any_of', value: ['me'] }] } },
      { ...ctx, teamIds: ['t-1'] },
    );
    expect(withTeams.params).toEqual(['{"userIds":["u-me"]}', '{"teamIds":["u-me"]}', '{"userIds":["t-1"]}', '{"teamIds":["t-1"]}']);
    const anonymous = compileView(
      { filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-people', operator: 'is_any_of', value: ['me'] }] } },
      columns,
      { ...ctx, userId: null },
      caps,
      refs,
    );
    expect(anonymous.ok && render(anonymous.view.where).sql).toBe('(false)');
  });

  it('uses containment for status so the GIN index applies, and negates for is_none_of', () => {
    const any = where({ filters: { conjunction: 'or', rules: [{ id: '1', field: 'c-status', operator: 'is_any_of', value: ['done'] }] } });
    expect(any.sql).toContain('"cv_c-status"."value" @> $1::jsonb');
    expect(any.params).toEqual(['{"labelId":"done"}']);
    const none = where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-status', operator: 'is_none_of', value: ['done'] }] } });
    expect(none.sql).toMatch(/^\(not coalesce/);
  });

  it('binds lower-cased needles and compares text under ICU', () => {
    const q = where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'name', operator: 'contains', value: 'ÉCOLE' }] } });
    expect(q.params).toEqual(['école']);
    expect(q.sql).toContain('collate "und-x-icu"');
  });

  it('resolves date presets against ctx.now and compares bytewise', () => {
    const q = where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-date', operator: 'is', value: 'this_week' }] } });
    expect(q.params).toEqual(['2026-11-02', '2026-11-08']);
    expect(q.sql).toContain('collate "C"');
    const bad = where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-date', operator: 'is', value: 'someday' }] } });
    expect(bad.sql).toBe('(false)');
  });

  it('treats an empty number as "not equal" and binds numbers as float8', () => {
    const q = where({ filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-num', operator: 'neq', value: 3 }] } });
    expect(q.sql).toContain('is null or');
    expect(q.params).toEqual([3]);
  });

  it('falls back explicitly instead of approximating', () => {
    const noIcu = compile({ sort: [{ field: 'name', direction: 'asc' }] }, { icu: false, timeZone: 'UTC' });
    expect(noIcu).toEqual({ ok: false, reason: expect.stringContaining('ICU') });
    const noTz = compile(
      { filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-created', operator: 'is', value: 'today' }] } },
      { icu: true, timeZone: null },
    );
    expect(noTz).toEqual({ ok: false, reason: expect.stringContaining('time zone') });
    // Status, people, dates and numbers need neither.
    const fine = compile(
      {
        filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-status', operator: 'is_any_of', value: ['todo'] }] },
        sort: [{ field: 'c-num', direction: 'desc' }],
      },
      { icu: false, timeZone: null },
    );
    expect(fine.ok).toBe(true);
  });

  it('compiles sort keys with their comparison types', () => {
    const result = compile({
      sort: [
        { field: 'c-status', direction: 'asc' },
        { field: 'c-people', direction: 'desc' },
        { field: 'c-date', direction: 'asc' },
        { field: 'unknown', direction: 'asc' },
      ],
    });
    if (!result.ok) throw new Error(result.reason);
    expect(result.view.sortKeys.map((k) => [k.type, k.direction])).toEqual([
      ['number', 'asc'],
      ['text', 'desc'],
      ['date', 'asc'],
    ]);
    const people = render(result.view.sortKeys[1].expr);
    expect(people.params).toContain('{"u-1":"Ann"}');
  });
});

describe('ordering and keysets', () => {
  const keys: CompiledSortKey[] = [
    { expr: sql.raw('k1'), direction: 'asc', type: 'number' },
    { expr: sql.raw('k2'), direction: 'desc', type: 'text' },
  ];

  it('orders missing values last in both directions, then position and id', () => {
    expect(orderBy(keys).map((o) => render(o).sql)).toEqual([
      'k1 asc nulls last',
      'k2 desc nulls last',
      '"items"."position" asc',
      '"items"."id" asc',
    ]);
  });

  it('uses a seekable row comparison without sort keys', () => {
    const q = render(keysetAfter([], [1.5, '00000000-0000-4000-8000-000000000001']));
    expect(q.sql).toBe('("items"."position", "items"."id") > ($1::float8, $2::uuid)');
  });

  it('expands the OR-chain with NULL-aware steps', () => {
    const q = render(keysetAfter(keys, [3, null, 7, 'id-1']));
    // k1 > 3 (or null); then k1 = 3 and k2 after NULL is impossible, so that branch is skipped;
    // finally the tie on every key falls through to (position, id).
    expect(q.sql).toBe(
      '(((k1 > $1::float8 or k1 is null)) or (k1 = $2::float8 and k2 is null and ("items"."position", "items"."id") > ($3::float8, $4::uuid)))',
    );
    expect(q.params).toEqual([3, 3, 7, 'id-1']);
  });

  it('rejects key tuples that do not fit the sort', () => {
    expect(() => keysetAfter(keys, [1, 'id'])).toThrow();
    expect(() => keysetAfter([], ['x', 'id'])).toThrow();
  });

  it('builds the key tuple with neutral collations', () => {
    expect(render(keyTuple(keys)).sql).toBe(
      'json_build_array(k1, ((k2) collate "default"), "items"."position", "items"."id")',
    );
  });
});

describe('helpers', () => {
  it('dateTarget mirrors view-query', () => {
    expect(dateTarget('2026-01-02', new Date())).toEqual({ from: '2026-01-02', to: '2026-01-02' });
    expect(dateTarget('tomorrow', new Date(2026, 0, 31))).toEqual({ from: '2026-02-01', to: '2026-02-01' });
    expect(dateTarget('2026-1-2', new Date())).toBeNull();
    expect(dateTarget(5, new Date())).toBeNull();
  });

  it('plans joins only for referenced columns and the auto-number window only when used', () => {
    const config: ViewConfig = {
      filters: { conjunction: 'and', rules: [{ id: '1', field: 'c-text', operator: 'is_empty' }, { id: '2', field: 'name', operator: 'is_empty' }] },
      sort: [{ field: 'c-text', direction: 'asc' }, { field: 'c-num', direction: 'asc' }, { field: 'created_at', direction: 'asc' }],
    };
    expect(referencedColumnIds(config, columns)).toEqual(['c-text', 'c-num']);
    expect(usesAutoNumber(config, columns)).toBe(false);
    expect(usesAutoNumber({ sort: [{ field: 'c-auto', direction: 'asc' }] }, columns)).toBe(true);
  });
});
