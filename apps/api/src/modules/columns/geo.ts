import { BadRequestException } from '@nestjs/common';

/**
 * GeoJSON geometry handling for the `geo` column type (RFC 7946 geometries,
 * WGS 84, `[longitude, latitude]` positions). Pure — no Nest services, no
 * database — so the column definition, the GeoJSON import/export endpoints,
 * spreadsheet import and the tests share one implementation.
 */

export const GEOMETRY_TYPES = ['Point', 'LineString', 'Polygon', 'MultiPoint', 'MultiLineString', 'MultiPolygon'] as const;
export type GeometryType = (typeof GEOMETRY_TYPES)[number];

export type Position = [number, number];
export interface Geometry {
  type: GeometryType;
  coordinates: unknown;
}

/** Most positions one cell may hold (all parts and rings together). */
export const MAX_VERTICES = 10_000;
export const MAX_LABEL_LENGTH = 200;

/** A bounding box `[minLng, minLat, maxLng, maxLat]`. */
export type BBox = [number, number, number, number];

/** The stored cell: the geometry, an optional label and the server-computed bbox. */
export interface GeoCell {
  geometry: Geometry;
  label?: string;
  bbox: BBox;
}

function fail(message: string): never {
  throw new BadRequestException(message);
}

class Counter {
  n = 0;
  add(): void {
    if (++this.n > MAX_VERTICES) fail(`A geometry may have at most ${MAX_VERTICES} vertices`);
  }
}

function position(raw: unknown, path: string, counter: Counter): Position {
  if (!Array.isArray(raw) || raw.length < 2 || raw.length > 3) fail(`${path} must be a [longitude, latitude] position`);
  const [lng, lat] = raw;
  if (typeof lng !== 'number' || !Number.isFinite(lng) || typeof lat !== 'number' || !Number.isFinite(lat)) {
    fail(`${path} must contain finite numbers`);
  }
  if (lng < -180 || lng > 180) fail(`${path}: longitude must be between -180 and 180`);
  if (lat < -90 || lat > 90) fail(`${path}: latitude must be between -90 and 90`);
  counter.add();
  // Altitude is dropped: the column is two-dimensional.
  return [lng, lat];
}

function positions(raw: unknown, path: string, counter: Counter, min: number): Position[] {
  if (!Array.isArray(raw)) fail(`${path} must be an array of positions`);
  if (raw.length < min) fail(`${path} needs at least ${min} positions`);
  return raw.map((p, i) => position(p, `${path}[${i}]`, counter));
}

function ring(raw: unknown, path: string, counter: Counter): Position[] {
  const ps = positions(raw, path, counter, 4);
  const [first, last] = [ps[0], ps[ps.length - 1]];
  if (first[0] !== last[0] || first[1] !== last[1]) fail(`${path}: a polygon ring must be closed (first position = last position)`);
  return ps;
}

function polygon(raw: unknown, path: string, counter: Counter): Position[][] {
  if (!Array.isArray(raw) || raw.length === 0) fail(`${path} must be an array of linear rings`);
  return raw.map((r, i) => ring(r, `${path}[${i}]`, counter));
}

function parts<T>(raw: unknown, path: string, each: (part: unknown, path: string) => T): T[] {
  if (!Array.isArray(raw) || raw.length === 0) fail(`${path} must be a non-empty array`);
  return raw.map((p, i) => each(p, `${path}[${i}]`));
}

/** Validates a GeoJSON geometry object and returns its canonical (2D) form. */
export function normalizeGeometry(raw: unknown): Geometry {
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) fail('geometry must be a GeoJSON geometry object');
  const { type, coordinates } = raw as Record<string, unknown>;
  if (!GEOMETRY_TYPES.includes(type as GeometryType)) fail(`geometry.type must be one of ${GEOMETRY_TYPES.join(', ')}`);
  const c = new Counter();
  const at = 'geometry.coordinates';
  switch (type as GeometryType) {
    case 'Point':
      return { type: 'Point', coordinates: position(coordinates, at, c) };
    case 'LineString':
      return { type: 'LineString', coordinates: positions(coordinates, at, c, 2) };
    case 'Polygon':
      return { type: 'Polygon', coordinates: polygon(coordinates, at, c) };
    case 'MultiPoint':
      return { type: 'MultiPoint', coordinates: parts(coordinates, at, (p, path) => position(p, path, c)) };
    case 'MultiLineString':
      return { type: 'MultiLineString', coordinates: parts(coordinates, at, (p, path) => positions(p, path, c, 2)) };
    case 'MultiPolygon':
      return { type: 'MultiPolygon', coordinates: parts(coordinates, at, (p, path) => polygon(p, path, c)) };
  }
}

/** Every position of a (validated) geometry. */
export function allPositions(geometry: Geometry): Position[] {
  const c = geometry.coordinates as unknown;
  switch (geometry.type) {
    case 'Point':
      return [c as Position];
    case 'LineString':
    case 'MultiPoint':
      return c as Position[];
    case 'Polygon':
    case 'MultiLineString':
      return (c as Position[][]).flat();
    case 'MultiPolygon':
      return (c as Position[][][]).flat(2);
  }
}

export function bboxOf(geometry: Geometry): BBox {
  let [minLng, minLat, maxLng, maxLat] = [Infinity, Infinity, -Infinity, -Infinity];
  for (const [lng, lat] of allPositions(geometry)) {
    if (lng < minLng) minLng = lng;
    if (lat < minLat) minLat = lat;
    if (lng > maxLng) maxLng = lng;
    if (lat > maxLat) maxLat = lat;
  }
  return [minLng, minLat, maxLng, maxLat];
}

/**
 * A written geo cell: `{geometry, label?}`, a bare geometry, or a GeoJSON
 * Feature (`properties.label`/`name` become the label). Returns null when
 * there is no geometry (clears the cell).
 */
export function normalizeGeoValue(raw: unknown): GeoCell | null {
  if (typeof raw !== 'object' || raw === null || Array.isArray(raw)) fail('A geo value must be an object');
  const value = raw as Record<string, unknown>;
  let geometryRaw: unknown;
  let labelRaw: unknown = value.label;
  if (value.type === 'Feature') {
    geometryRaw = value.geometry;
    const props = (value.properties ?? {}) as Record<string, unknown>;
    labelRaw ??= props.label ?? props.name;
  } else if (typeof value.type === 'string') {
    geometryRaw = value;
  } else {
    geometryRaw = value.geometry;
  }
  if (geometryRaw === null || geometryRaw === undefined) return null;
  const geometry = normalizeGeometry(geometryRaw);
  const out: GeoCell = { geometry, bbox: bboxOf(geometry) };
  if (labelRaw !== null && labelRaw !== undefined) {
    if (typeof labelRaw !== 'string') fail('label must be a string');
    const label = labelRaw.trim();
    if (label.length > MAX_LABEL_LENGTH) fail(`label must be at most ${MAX_LABEL_LENGTH} characters`);
    if (label) out.label = label;
  }
  return out;
}

/** The stored bbox of a cell when it is well-formed, else null (the filter accessor; SQL mirrors it). */
export function cellBBox(cell: Record<string, unknown> | null | undefined): BBox | null {
  const b = cell?.bbox;
  if (!Array.isArray(b) || b.length !== 4 || !b.every((n) => typeof n === 'number' && Number.isFinite(n))) return null;
  return b as BBox;
}

/** Parses a filter's `[minLng, minLat, maxLng, maxLat]`; null when malformed. */
export function parseBBox(raw: unknown): BBox | null {
  if (!Array.isArray(raw) || raw.length !== 4) return null;
  const nums = raw.map((n) => (typeof n === 'number' ? n : typeof n === 'string' && n.trim() !== '' ? Number(n) : NaN));
  if (!nums.every(Number.isFinite)) return null;
  const [minLng, minLat, maxLng, maxLat] = nums;
  if (minLng > maxLng || minLat > maxLat) return null;
  return [minLng, minLat, maxLng, maxLat];
}

/** True when `inner` lies entirely inside `outer` (edges inclusive). */
export function bboxWithin(inner: BBox, outer: BBox): boolean {
  return inner[0] >= outer[0] && inner[1] >= outer[1] && inner[2] <= outer[2] && inner[3] <= outer[3];
}

// ------------------------------------------------------------------ WKT

function wktPos(p: Position): string {
  return `${p[0]} ${p[1]}`;
}
const wktLine = (ps: Position[]) => `(${ps.map(wktPos).join(', ')})`;
const wktPoly = (rings: Position[][]) => `(${rings.map(wktLine).join(', ')})`;

/** Well-known text of a (validated) geometry, e.g. `POINT (38.74 9.03)`. */
export function toWkt(geometry: Geometry): string {
  const c = geometry.coordinates as unknown;
  switch (geometry.type) {
    case 'Point':
      return `POINT (${wktPos(c as Position)})`;
    case 'LineString':
      return `LINESTRING ${wktLine(c as Position[])}`;
    case 'Polygon':
      return `POLYGON ${wktPoly(c as Position[][])}`;
    case 'MultiPoint':
      return `MULTIPOINT (${(c as Position[]).map((p) => `(${wktPos(p)})`).join(', ')})`;
    case 'MultiLineString':
      return `MULTILINESTRING (${(c as Position[][]).map(wktLine).join(', ')})`;
    case 'MultiPolygon':
      return `MULTIPOLYGON (${(c as Position[][][]).map(wktPoly).join(', ')})`;
  }
}

/** Parses WKT (2D; Z/M ordinates dropped) into a GeoJSON geometry; throws on malformed input. */
export function parseWkt(text: string): Geometry {
  const m = /^\s*(POINT|LINESTRING|POLYGON|MULTIPOINT|MULTILINESTRING|MULTIPOLYGON)\s*(?:Z|M|ZM)?\s*(\(.*\))\s*$/is.exec(text);
  if (!m) fail('Not a WKT geometry');
  const kind = m[1].toUpperCase();
  // Turn the nested parentheses into JSON arrays: "(1 2, 3 4)" → [[1,2],[3,4]].
  const body = m[2]
    .replace(/\(/g, '[')
    .replace(/\)/g, ']')
    .replace(/(-?[\d.]+(?:e[-+]?\d+)?)(?:\s+(-?[\d.]+(?:e[-+]?\d+)?))+/gi, (pair) => `[${pair.trim().split(/\s+/).join(',')}]`);
  let parsed: unknown;
  try {
    parsed = JSON.parse(body);
  } catch {
    fail('Not a WKT geometry');
  }
  const unwrap = (v: unknown) => (Array.isArray(v) && v.length === 1 && Array.isArray(v[0]) ? v[0] : v);
  const typeByWkt: Record<string, GeometryType> = {
    POINT: 'Point',
    LINESTRING: 'LineString',
    POLYGON: 'Polygon',
    MULTIPOINT: 'MultiPoint',
    MULTILINESTRING: 'MultiLineString',
    MULTIPOLYGON: 'MultiPolygon',
  };
  let coordinates: unknown = parsed;
  if (kind === 'POINT') coordinates = unwrap(parsed);
  // MULTIPOINT ((1 2), (3 4)) and MULTIPOINT (1 2, 3 4) are both valid.
  if (kind === 'MULTIPOINT' && Array.isArray(parsed)) coordinates = parsed.map(unwrap);
  return normalizeGeometry({ type: typeByWkt[kind], coordinates });
}

/** A geometry from spreadsheet text: GeoJSON (geometry or Feature), WKT, or "lat, lng". */
export function parseGeoText(text: string): GeoCell | null {
  const t = text.trim();
  if (!t) return null;
  if (t.startsWith('{')) {
    let json: unknown;
    try {
      json = JSON.parse(t);
    } catch {
      fail('Not valid GeoJSON');
    }
    return normalizeGeoValue(json);
  }
  const latLng = /^(-?\d+(?:\.\d+)?)\s*[,;]\s*(-?\d+(?:\.\d+)?)$/.exec(t);
  if (latLng) return normalizeGeoValue({ type: 'Point', coordinates: [Number(latLng[2]), Number(latLng[1])] });
  return normalizeGeoValue({ geometry: parseWkt(t) });
}

/** A short human summary: the label, else the WKT for points, else "Polygon (5 points)". */
export function geoSummary(cell: GeoCell): string {
  if (cell.label) return cell.label;
  if (cell.geometry.type === 'Point') return toWkt(cell.geometry);
  return `${cell.geometry.type} (${allPositions(cell.geometry).length} points)`;
}
