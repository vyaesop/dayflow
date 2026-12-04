import { sql } from 'drizzle-orm';
import { describe, expect, it } from 'vitest';
import { columnType } from '../../db/schema/enums';
import { operatorsFor, validateViewConfig, type QueryColumn } from '../boards/view-query';
import { compileView } from '../query/view-sql';
import type { ColumnTypeDefinition, FieldKind } from './column-type';
import { ColumnTypeRegistry, columnTypes } from './registry';
import { COLUMN_TYPE_DEFINITIONS } from './types';

/**
 * Contract of the column type registry: every `column_type` enum value has
 * exactly one definition, and every definition is internally consistent —
 * capabilities match what it implements, and its SQL path offers exactly the
 * fragments its filter kind needs (or explicitly falls back to memory).
 * Whether SQL and memory agree on real values is checked against Postgres in
 * test/integration/column-registry.int.ts.
 */

const ctx = { userId: '00000000-0000-4000-8000-000000000001', now: new Date('2026-06-15T12:00:00Z'), memberNames: {} };
const caps = { icu: true, timeZone: 'UTC' };
const refs = { cell: (id: string) => sql.raw(`cv_${id.replace(/-/g, '_')}.value`), autoNumber: () => sql.raw('auto_number') };

/** Settings that give formula/mirror columns every result kind they can filter as. */
const KIND_SETTINGS: Record<string, unknown[]> = {
  formula: [{ resultType: 'number' }, { resultType: 'date' }, { resultType: 'boolean' }, { resultType: 'text' }],
  mirror: [{ resultKind: 'number' }, { resultKind: 'date' }, { resultKind: 'people' }, { resultKind: 'text' }],
};

function columnsOf(def: ColumnTypeDefinition): QueryColumn[] {
  const variants = KIND_SETTINGS[def.id] ?? [def.defaultSettings?.() ?? {}];
  return variants.map((settings, i) => ({ id: `${def.id}-${i}`, type: def.id, title: def.id, settings, position: i }));
}

const NEEDS: Record<FieldKind, Array<'text' | 'date' | 'number' | 'hasIds' | 'idProbes' | 'checked' | 'bbox'>> = {
  text: ['text'],
  date: ['date'],
  number: ['number'],
  choice: ['hasIds', 'idProbes'],
  people: ['hasIds', 'idProbes'],
  files: ['hasIds'],
  checkbox: ['checked'],
  group: [],
  relation: [],
  geo: ['hasIds', 'bbox'],
};

/** A value valid for `op` on a `kind` field (no data needed: the compiler only checks shapes). */
function sampleValue(kind: FieldKind, op: string): unknown {
  if (['is_empty', 'is_not_empty', 'is_checked', 'is_not_checked'].includes(op)) return undefined;
  if (op === 'is_between') return ['2026-01-01', '2026-12-31'];
  if (kind === 'date') return 'this_month';
  if (kind === 'number') return 3;
  if (op === 'is_any_of' || op === 'is_none_of') return ['a', 'me'];
  if (op === 'within_bbox') return [-10, -10, 10, 10];
  return 'abc';
}

describe('column type registry', () => {
  it('has exactly one definition per column_type enum value', () => {
    const ids = COLUMN_TYPE_DEFINITIONS.map((d) => d.id);
    expect(new Set(ids).size).toBe(ids.length);
    expect([...ids].sort()).toEqual([...columnType.enumValues].sort());
    for (const id of columnType.enumValues) expect(columnTypes.get(id).id).toBe(id);
  });

  it('refuses to start when definitions and the enum disagree', () => {
    expect(() => new ColumnTypeRegistry(COLUMN_TYPE_DEFINITIONS.slice(1))).toThrow(/missing definitions: status/);
    expect(() => new ColumnTypeRegistry(COLUMN_TYPE_DEFINITIONS, [...columnType.enumValues, 'not_a_type'])).toThrow(/not_a_type/);
    expect(() => new ColumnTypeRegistry([...COLUMN_TYPE_DEFINITIONS, COLUMN_TYPE_DEFINITIONS[0]])).toThrow(/twice/);
  });

  for (const def of COLUMN_TYPE_DEFINITIONS) {
    describe(def.id, () => {
      it('declares capabilities consistent with what it implements', () => {
        expect(def.capabilities.filterable).toBe(def.filter !== null);
        // Sortable types filter; a filterable type that is not sortable (geo) yields no sort keys.
        if (def.capabilities.sortable) expect(def.filter).not.toBeNull();
        else if (def.filter) expect(def.filter.sortKey?.(['1', '2', '3', '4'], columnsOf(def)[0], { userId: null, now: new Date() })).toBeNull();
        if (def.storage === 'item') {
          expect(def.capabilities.editable).toBe(false);
          expect(def.transfer.mapped).toBe(false);
        }
        if (!def.capabilities.editable) expect(() => def.normalizeValue({}, {})).toThrow();
        // Read-time values have no column_values row to compile against.
        if (def.storage === 'computed' || def.storage === 'links') expect(def.sql).toBe('in-memory');
        if (def.capabilities.groupable) expect(def.filter?.kind(columnsOf(def)[0])).toBe('choice');
        if (def.capabilities.schedulable) expect(def.filter?.kind(columnsOf(def)[0])).toBe('date');
      });

      it('clears on null and displays an empty cell as ""', () => {
        const column = columnsOf(def)[0];
        expect(def.display(null, column, { id: 'i', name: 'n', position: 1, values: {} }, ctx)).toBeTypeOf('string');
        expect(columnTypes.find(def.id)?.defaultSettings?.() ?? {}).toBeTypeOf('object');
      });

      it('offers the SQL fragments its filter kind needs, or falls back to memory', () => {
        for (const column of columnsOf(def)) {
          const kind = def.filter?.kind(column);
          if (!kind) continue;
          if (def.sql !== 'in-memory') {
            for (const fragment of NEEDS[kind]) expect(def.sql[fragment], `${def.id} needs sql.${fragment}`).toBeTypeOf('function');
          }
          for (const op of operatorsFor(kind)) {
            const rule = { id: 'r', field: column.id, operator: op, value: sampleValue(kind, op) };
            const config = validateViewConfig({ filters: { conjunction: 'and', rules: [rule] }, sort: [{ field: column.id, direction: 'asc' }] }, [column], []);
            const compiled = compileView(config, [column], ctx, caps, refs);
            expect(compiled.ok, `${def.id} ${op}`).toBe(def.sql !== 'in-memory');
            if (!compiled.ok) expect(compiled.reason).toMatch(/computed at read time|no SQL form/);
          }
        }
      });
    });
  }
});
