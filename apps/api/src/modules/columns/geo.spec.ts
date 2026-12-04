import { describe, expect, it } from 'vitest';
import { normalizeColumnValue } from '../boards/column-values';
import { matchesRule, validateViewConfig, type QueryColumn } from '../boards/view-query';
import { coerceCell } from '../platform/imports/coerce';
import { bboxOf, MAX_VERTICES, normalizeGeoValue, parseGeoText, parseWkt, toWkt, type Geometry } from './geo';
import { columnTypes } from './registry';

const square: Geometry = { type: 'Polygon', coordinates: [[[38.7, 9.0], [38.8, 9.0], [38.8, 9.1], [38.7, 9.1], [38.7, 9.0]]] };

describe('geo values', () => {
  it('accepts every geometry type and computes the bbox', () => {
    const geometries: Geometry[] = [
      { type: 'Point', coordinates: [38.74, 9.03] },
      { type: 'LineString', coordinates: [[0, 0], [1, 2]] },
      square,
      { type: 'MultiPoint', coordinates: [[0, 0], [3, -4]] },
      { type: 'MultiLineString', coordinates: [[[0, 0], [1, 1]], [[-5, 2], [4, 3]]] },
      { type: 'MultiPolygon', coordinates: [square.coordinates as number[][][]] },
    ];
    for (const geometry of geometries) {
      const cell = normalizeGeoValue({ geometry, label: '  Parcel 12 ' })!;
      expect(cell.geometry).toEqual(geometry);
      expect(cell.label).toBe('Parcel 12');
      expect(cell.bbox).toEqual(bboxOf(geometry));
    }
    expect(normalizeGeoValue({ geometry: square })!.bbox).toEqual([38.7, 9.0, 38.8, 9.1]);
  });

  it('accepts a bare geometry and a Feature; drops altitude; null clears', () => {
    expect(normalizeGeoValue({ type: 'Point', coordinates: [1, 2, 300] })).toEqual({ geometry: { type: 'Point', coordinates: [1, 2] }, bbox: [1, 2, 1, 2] });
    expect(normalizeGeoValue({ type: 'Feature', geometry: { type: 'Point', coordinates: [1, 2] }, properties: { name: 'Site' } })!.label).toBe('Site');
    expect(normalizeGeoValue({ geometry: null })).toBeNull();
  });

  it('rejects out-of-range coordinates, open rings, bad types and too many vertices', () => {
    expect(() => normalizeGeoValue({ type: 'Point', coordinates: [181, 0] })).toThrow(/longitude/);
    expect(() => normalizeGeoValue({ type: 'Point', coordinates: [0, -91] })).toThrow(/latitude/);
    expect(() => normalizeGeoValue({ type: 'Point', coordinates: ['1', 2] })).toThrow(/finite/);
    expect(() => normalizeGeoValue({ type: 'Polygon', coordinates: [[[0, 0], [1, 0], [1, 1], [0, 1]]] })).toThrow(/closed/);
    expect(() => normalizeGeoValue({ type: 'Polygon', coordinates: [[[0, 0], [1, 0], [0, 0]]] })).toThrow(/at least 4/);
    expect(() => normalizeGeoValue({ type: 'LineString', coordinates: [[0, 0]] })).toThrow(/at least 2/);
    expect(() => normalizeGeoValue({ type: 'Circle', coordinates: [0, 0] })).toThrow(/geometry.type/);
    expect(() => normalizeGeoValue({ geometry: { type: 'Point', coordinates: [0, 0] }, label: 'x'.repeat(201) })).toThrow(/label/);
    const many = Array.from({ length: MAX_VERTICES + 1 }, (_, i) => [0, (i % 90) / 2]);
    expect(() => normalizeGeoValue({ type: 'LineString', coordinates: many })).toThrow(/vertices/);
  });

  it('is the geo column type write path', () => {
    expect(normalizeColumnValue('geo', {}, { geometry: { type: 'Point', coordinates: [1, 2] } })).toEqual({
      geometry: { type: 'Point', coordinates: [1, 2] },
      bbox: [1, 2, 1, 2],
    });
    expect(() => normalizeColumnValue('geo', {}, 'POINT (1 2)')).toThrow();
    expect(columnTypes.get('geo').capabilities.sortable).toBe(false);
  });
});

describe('WKT', () => {
  it('writes WKT and parses it back', () => {
    const cases: Geometry[] = [
      { type: 'Point', coordinates: [38.74, 9.03] },
      { type: 'LineString', coordinates: [[0, 0], [1.5, -2]] },
      square,
      { type: 'MultiPoint', coordinates: [[0, 0], [3, -4]] },
      { type: 'MultiLineString', coordinates: [[[0, 0], [1, 1]], [[-5, 2], [4, 3]]] },
      { type: 'MultiPolygon', coordinates: [square.coordinates as number[][][], square.coordinates as number[][][]] },
    ];
    expect(toWkt(cases[0])).toBe('POINT (38.74 9.03)');
    expect(toWkt(square)).toBe('POLYGON ((38.7 9, 38.8 9, 38.8 9.1, 38.7 9.1, 38.7 9))');
    for (const g of cases) expect(parseWkt(toWkt(g))).toEqual(g);
    expect(parseWkt('MULTIPOINT (0 0, 3 -4)')).toEqual(cases[3]);
    expect(parseWkt('point z (1 2 3)')).toEqual({ type: 'Point', coordinates: [1, 2] });
    expect(() => parseWkt('CIRCLE (1 2)')).toThrow();
  });

  it('exports cells as WKT by default and GeoJSON on request', () => {
    const cell = normalizeGeoValue({ geometry: square }) as unknown as Record<string, unknown>;
    const column = (settings: unknown): QueryColumn => ({ id: 'g', type: 'geo', title: 'Parcel', settings, position: 0 });
    const def = columnTypes.get('geo');
    const item = { id: 'i', name: 'x', position: 0, values: {} };
    const ctx = { userId: null, now: new Date() };
    expect(def.display(cell, column({}), item, ctx)).toMatch(/^POLYGON \(\(/);
    expect(JSON.parse(def.display(cell, column({ exportFormat: 'geojson' }), item, ctx))).toEqual(square);
    expect(def.display(null, column({}), item, ctx)).toBe('');
  });

  it('imports GeoJSON text, WKT and "lat, lng"', () => {
    expect(parseGeoText('9.03, 38.74')!.geometry).toEqual({ type: 'Point', coordinates: [38.74, 9.03] });
    expect(parseGeoText(JSON.stringify(square))!.geometry).toEqual(square);
    const ctx = { labels: new Map<string, string>(), options: new Map<string, string>(), members: [], dateOrder: 'auto' as const };
    expect(coerceCell('geo', 'POINT (1 2)', ctx).value).toMatchObject({ geometry: { type: 'Point', coordinates: [1, 2] } });
    expect(coerceCell('geo', 'nonsense', ctx).error).toBeTruthy();
  });
});

describe('geo filter kind', () => {
  const columns: QueryColumn[] = [{ id: 'g', type: 'geo', title: 'Where', settings: {}, position: 0 }];
  const item = (cell: unknown) => ({ id: 'i', name: 'x', position: 0, values: cell ? { g: cell } : {} });
  const ctx = { userId: null, now: new Date() };
  const inAddis = item(normalizeGeoValue({ geometry: square }));
  const inMadrid = item(normalizeGeoValue({ type: 'Point', coordinates: [-3.7, 40.4] }));

  it('filters emptiness and "within bounding box"', () => {
    const rule = (operator: string, value?: unknown) => ({ field: 'g', operator, value });
    expect(matchesRule(item(null), rule('is_empty'), columns, ctx)).toBe(true);
    expect(matchesRule(inAddis, rule('is_not_empty'), columns, ctx)).toBe(true);
    const ethiopia = [33, 3, 48, 15];
    expect(matchesRule(inAddis, rule('within_bbox', ethiopia), columns, ctx)).toBe(true);
    expect(matchesRule(inMadrid, rule('within_bbox', ethiopia), columns, ctx)).toBe(false);
    // Partly outside is not within.
    expect(matchesRule(inAddis, rule('within_bbox', [38.75, 8, 40, 10]), columns, ctx)).toBe(false);
    expect(matchesRule(item(null), rule('within_bbox', ethiopia), columns, ctx)).toBe(false);
  });

  it('validates bbox values and the map view config', () => {
    const cfg = (value: unknown) => ({ filters: { conjunction: 'and', rules: [{ id: 'r', field: 'g', operator: 'within_bbox', value }] } });
    expect(validateViewConfig(cfg(['33', 3, 48, 15]), columns, []).filters!.rules[0].value).toEqual([33, 3, 48, 15]);
    expect(() => validateViewConfig(cfg([48, 3, 33, 15]), columns, [])).toThrow(/minLng/);
    expect(() =>
      validateViewConfig({ filters: { conjunction: 'and', rules: [{ id: 'r', field: 'g', operator: 'contains', value: 'x' }] } }, columns, []),
    ).toThrow(/not valid/);
    const all: QueryColumn[] = [
      ...columns,
      { id: 's', type: 'status', title: 'Status', settings: { labels: [] }, position: 1 },
      { id: 't', type: 'text', title: 'T', settings: {}, position: 2 },
    ];
    expect(validateViewConfig({ geoColumnIds: ['g', 'g'], colorColumnId: 's' }, all, [])).toEqual({ geoColumnIds: ['g'], colorColumnId: 's' });
    expect(() => validateViewConfig({ geoColumnIds: ['t'] }, all, [])).toThrow(/geoColumnIds/);
    expect(() => validateViewConfig({ colorColumnId: 't' }, all, [])).toThrow(/colorColumnId/);
  });
});
