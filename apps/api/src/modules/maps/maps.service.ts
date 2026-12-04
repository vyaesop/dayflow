import { BadRequestException, Injectable } from '@nestjs/common';
import type { AuthContext } from '../../common/auth-context';
import { BoardsService } from '../boards/boards.service';
import { isReadOnlyColumnType } from '../boards/column-values';
import { ItemWritesService } from '../boards/item-writes.service';
import { applyView, displayValue, type QueryColumn, type QueryContext, type ViewConfig } from '../boards/view-query';
import { cellBBox, normalizeGeoValue } from '../columns/geo';
import { coerceCell, IMPORTABLE_TYPES, normalizeKey, type CoerceContext } from '../platform/imports/coerce';
import { SettingsService } from '../settings/settings.service';
import { ViewsService } from '../views/views.service';

/** Most features one import may create. */
export const MAX_IMPORT_FEATURES = 2_000;

export interface GeoFeature {
  type: 'Feature';
  id: string;
  geometry: unknown;
  properties: Record<string, unknown>;
}

export interface FeatureCollection {
  type: 'FeatureCollection';
  /** Not part of RFC 7946's required members; carries which board/column the export came from. */
  dayflow?: { boardId: string; columnId: string; columnTitle: string };
  features: GeoFeature[];
}

export interface ImportResult {
  created: number;
  itemIds: string[];
  /** Per-feature problems: skipped features, or properties that could not be mapped. */
  errors: Array<{ feature: number; message: string }>;
}

/** Property keys that always mean the item itself, not a column. */
const RESERVED = new Set(['name', 'group', 'label', 'id']);

/**
 * GeoJSON ↔ board items. Export: one Feature per item with a value in the
 * chosen geography column; properties are the item name, group, the
 * geometry's label and every other visible column (display text). Import:
 * one item per Feature; properties map to columns by title (or id) and go
 * through the same text coercion as spreadsheet imports.
 */
@Injectable()
export class MapsService {
  constructor(
    private readonly boards: BoardsService,
    private readonly views: ViewsService,
    private readonly settings: SettingsService,
    private readonly itemWrites: ItemWritesService,
  ) {}

  async exportGeoJson(auth: AuthContext, boardId: string, options: { columnId?: string; viewId?: string }): Promise<FeatureCollection> {
    // getBoard applies board visibility and column permissions (hidden columns never leave).
    const [board, teamNames] = await Promise.all([this.boards.getBoard(auth, boardId), this.boards.teamNames(auth)]);
    const config: ViewConfig = options.viewId ? await this.views.configFor(boardId, options.viewId) : {};
    const columns: QueryColumn[] = board.columns.map((c) => ({ id: c.id, type: c.type, title: c.title, settings: c.settings, position: c.position, scope: c.scope }));
    const geo = this.geoColumn(columns, options.columnId);
    const ctx: QueryContext = {
      userId: auth.userId,
      now: new Date(),
      ...(await this.settings.presetOptionsFor(auth.accountId, auth.userId)),
      memberNames: { ...teamNames, ...Object.fromEntries(board.members.map((m) => [m.userId, m.fullName])) },
      teamIds: board.me.teamIds,
    };
    const groups = applyView(
      board.groups.map((g) => ({
        id: g.id,
        title: g.title,
        position: g.position,
        items: g.items.map((i) => ({ id: i.id, name: i.name, position: i.position, values: i.values, serial: i.serial, createdAt: i.createdAt, updatedAt: i.updatedAt, groupId: g.id })),
      })),
      config,
      columns,
      ctx,
    );
    const propertyColumns = columns
      .filter((c) => (c.scope ?? 'items') === 'items' && c.id !== geo.id && !(config.hiddenColumnIds ?? []).includes(c.id))
      .sort((a, b) => a.position - b.position);
    const keys = propertyKeys(propertyColumns);

    const features: GeoFeature[] = [];
    for (const group of groups) {
      for (const item of group.items) {
        const cell = item.values[geo.id] as Record<string, unknown> | undefined;
        if (!cell || !cellBBox(cell)) continue;
        const properties: Record<string, unknown> = { name: item.name, group: group.title };
        if (typeof cell.label === 'string') properties.label = cell.label;
        for (const column of propertyColumns) {
          const text = displayValue(column, item, ctx);
          if (text !== '') properties[keys.get(column.id)!] = text;
        }
        features.push({ type: 'Feature', id: item.id, geometry: cell.geometry, properties });
      }
    }
    return { type: 'FeatureCollection', dayflow: { boardId, columnId: geo.id, columnTitle: geo.title }, features };
  }

  async importGeoJson(
    auth: AuthContext,
    boardId: string,
    body: { columnId?: string; groupId?: string; nameProperty?: string; featureCollection?: unknown; type?: unknown; features?: unknown },
  ): Promise<ImportResult> {
    const board = await this.boards.getBoard(auth, boardId);
    const columns: QueryColumn[] = board.columns.map((c) => ({ id: c.id, type: c.type, title: c.title, settings: c.settings, position: c.position, scope: c.scope }));
    const geo = this.geoColumn(columns, body.columnId);
    const collection = (body.featureCollection ?? body) as { type?: unknown; features?: unknown };
    if (collection.type !== 'FeatureCollection' || !Array.isArray(collection.features)) {
      throw new BadRequestException({ statusCode: 400, code: 'invalid_geojson', message: 'Send a GeoJSON FeatureCollection' });
    }
    if (collection.features.length > MAX_IMPORT_FEATURES) {
      throw new BadRequestException({ statusCode: 400, code: 'invalid_geojson', message: `At most ${MAX_IMPORT_FEATURES} features per import` });
    }
    const groupId = body.groupId ?? board.groups[0]?.id;
    if (!groupId || !board.groups.some((g) => g.id === groupId)) {
      throw new BadRequestException({ statusCode: 400, code: 'invalid_geojson', message: 'groupId is not a group of this board' });
    }

    // Writable, importable item columns, matched by title (case-insensitive) or id.
    const targets = columns.filter(
      (c) => (c.scope ?? 'items') === 'items' && c.id !== geo.id && !isReadOnlyColumnType(c.type) && (IMPORTABLE_TYPES as readonly string[]).includes(c.type),
    );
    const byKey = new Map<string, QueryColumn>();
    for (const c of targets) byKey.set(normalizeKey(c.title), c);
    for (const c of targets) byKey.set(c.id, c);
    const contexts = new Map(targets.map((c) => [c.id, coerceContext(c)]));

    const result: ImportResult = { created: 0, itemIds: [], errors: [] };
    for (const [index, raw] of collection.features.entries()) {
      const feature = (raw ?? {}) as { type?: unknown; geometry?: unknown; properties?: unknown };
      if (feature.type !== 'Feature') {
        result.errors.push({ feature: index, message: 'not a Feature' });
        continue;
      }
      const props = (feature.properties && typeof feature.properties === 'object' ? feature.properties : {}) as Record<string, unknown>;
      let geoValue;
      try {
        geoValue = feature.geometry == null ? null : normalizeGeoValue({ geometry: feature.geometry, label: typeof props.label === 'string' ? props.label : undefined });
      } catch (err) {
        result.errors.push({ feature: index, message: `geometry: ${(err as Error).message}` });
        continue;
      }
      const values: Record<string, unknown> = {};
      if (geoValue) values[geo.id] = geoValue;
      for (const [key, value] of Object.entries(props)) {
        if (RESERVED.has(key.toLowerCase()) || key === body.nameProperty) continue;
        const column = byKey.get(key) ?? byKey.get(normalizeKey(key));
        if (!column || value === null || value === undefined || value === '') continue;
        if (typeof value === 'object') {
          values[column.id] = value;
          continue;
        }
        const coerced = coerceCell(column.type, String(value), contexts.get(column.id)!);
        if (coerced.error) result.errors.push({ feature: index, message: `${key}: ${coerced.error}` });
        if (coerced.value) values[column.id] = coerced.value;
      }
      const nameRaw = props[body.nameProperty ?? 'name'] ?? props.Name ?? props.title ?? props.label;
      const name = (typeof nameRaw === 'string' || typeof nameRaw === 'number' ? String(nameRaw).trim() : '') || `Feature ${index + 1}`;
      try {
        const item = await this.itemWrites.createItem(auth, boardId, { groupId, name: name.slice(0, 500), values });
        result.created++;
        result.itemIds.push(item.id);
      } catch (err) {
        if (!(err instanceof BadRequestException)) throw err;
        result.errors.push({ feature: index, message: err.message });
      }
    }
    return result;
  }

  private geoColumn(columns: QueryColumn[], columnId: string | undefined): QueryColumn {
    const geo = columnId
      ? columns.find((c) => c.id === columnId && c.type === 'geo')
      : columns.filter((c) => c.type === 'geo' && (c.scope ?? 'items') === 'items').sort((a, b) => a.position - b.position)[0];
    if (!geo) {
      throw new BadRequestException({
        statusCode: 400,
        code: 'no_geo_column',
        message: columnId ? 'columnId is not a geography column of this board' : 'This board has no geography column',
      });
    }
    return geo;
  }
}

/** Column titles as property keys; duplicates and reserved names get the column id appended. */
function propertyKeys(columns: QueryColumn[]): Map<string, string> {
  const used = new Set(RESERVED);
  const out = new Map<string, string>();
  for (const c of columns) {
    let key = c.title.trim() || c.id;
    if (used.has(key.toLowerCase())) key = `${key} (${c.id})`;
    used.add(key.toLowerCase());
    out.set(c.id, key);
  }
  return out;
}

function coerceContext(column: QueryColumn): CoerceContext {
  const settings = (column.settings ?? {}) as { labels?: Array<{ id: string; label: string }>; options?: Array<{ id: string; label: string }>; max?: number };
  return {
    labels: new Map((settings.labels ?? []).map((l) => [normalizeKey(l.label), l.id])),
    options: new Map((settings.options ?? []).map((o) => [normalizeKey(o.label), o.id])),
    members: [],
    dateOrder: 'auto',
    ratingMax: typeof settings.max === 'number' ? settings.max : undefined,
  };
}
