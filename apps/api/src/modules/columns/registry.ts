import { columnType } from '../../db/schema/enums';
import type { ColumnTypeDefinition, ColumnStorage } from './column-type';
import { COLUMN_TYPE_DEFINITIONS } from './types';

/** Every column type a board may hold: the `column_type` Postgres enum. */
export const ALL_COLUMN_TYPES = columnType.enumValues;
export type ColumnType = (typeof ALL_COLUMN_TYPES)[number];

/**
 * Lookup of column type definitions. Every place that needs per-type
 * behaviour (validation, filters, SQL, export, transfer, formulas, mirrors)
 * asks here instead of switching on `column.type`.
 */
export class ColumnTypeRegistry {
  private readonly byId = new Map<string, ColumnTypeDefinition>();

  constructor(definitions: readonly ColumnTypeDefinition[], enumValues: readonly string[] = ALL_COLUMN_TYPES) {
    for (const def of definitions) {
      if (this.byId.has(def.id)) throw new Error(`Column type "${def.id}" is registered twice`);
      this.byId.set(def.id, def);
    }
    const missing = enumValues.filter((id) => !this.byId.has(id));
    const extra = [...this.byId.keys()].filter((id) => !enumValues.includes(id));
    if (missing.length || extra.length) {
      throw new Error(
        `Column type registry and the column_type enum disagree (missing definitions: ${missing.join(', ') || '-'}; ` +
          `not in the enum: ${extra.join(', ') || '-'}). A new type needs both a definition and an enum migration.`,
      );
    }
  }

  /** The definition of `type`, or undefined for an unknown type. */
  find(type: string): ColumnTypeDefinition | undefined {
    return this.byId.get(type);
  }

  /** The definition of `type`; throws for an unknown type. */
  get(type: string): ColumnTypeDefinition {
    const def = this.byId.get(type);
    if (!def) throw new Error(`Unknown column type "${type}"`);
    return def;
  }

  has(type: string): boolean {
    return this.byId.has(type);
  }

  all(): ColumnTypeDefinition[] {
    return [...this.byId.values()];
  }

  /** Ids of the types matching `predicate`, in registration order. */
  ids(predicate: (def: ColumnTypeDefinition) => boolean): string[] {
    return this.all()
      .filter(predicate)
      .map((d) => d.id);
  }

  isReadOnly(type: string): boolean {
    const def = this.byId.get(type);
    return !!def && !def.capabilities.editable;
  }

  storageOf(type: string): ColumnStorage | undefined {
    return this.byId.get(type)?.storage;
  }

  /** Values computed at read time (computed or link-backed): not in `column_values`. */
  isReadTime(type: string): boolean {
    const storage = this.storageOf(type);
    return storage === 'computed' || storage === 'links';
  }
}

export const columnTypes = new ColumnTypeRegistry(COLUMN_TYPE_DEFINITIONS);
