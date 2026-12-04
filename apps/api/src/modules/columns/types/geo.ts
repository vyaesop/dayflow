import { BadRequestException } from '@nestjs/common';
import { sql, type SQL } from 'drizzle-orm';
import type { CellValue, ColumnSettings, ColumnTypeDefinition } from '../column-type';
import { cellBBox, geoSummary, normalizeGeoValue, toWkt, type GeoCell } from '../geo';
import { capabilities, rec } from '../helpers';

const EXPORT_FORMATS = ['wkt', 'geojson'] as const;

function exportFormat(settings: unknown): 'wkt' | 'geojson' {
  return rec(settings)?.exportFormat === 'geojson' ? 'geojson' : 'wkt';
}

/** The cell as a validated GeoCell, or null when it carries no usable geometry. */
function geoCell(cell: CellValue | null): GeoCell | null {
  if (!cell || !cellBBox(cell) || !rec(cell.geometry)) return null;
  return cell as unknown as GeoCell;
}

/** `cell -> 'bbox' -> i` as float8 (the SQL twin of `cellBBox`). */
function bboxPart(cell: SQL, i: number): SQL {
  return sql`((${cell} -> 'bbox' ->> ${sql.raw(String(i))})::float8)`;
}

/**
 * Geography: a GeoJSON geometry (Point, LineString, Polygon and their Multi
 * forms) plus an optional label — `{geometry, label?, bbox}`. The bbox
 * (`[minLng, minLat, maxLng, maxLat]`) is computed on write and is what the
 * `geo` filter kind compares: is empty / is not empty / within a bounding box.
 * Not sortable. Exports as WKT (default) or GeoJSON text.
 */
export const geoType: ColumnTypeDefinition = {
  id: 'geo',
  storage: 'cell',
  capabilities: capabilities({ sortable: false }),

  defaultSettings: () => ({ exportFormat: 'wkt' }),
  normalizeSettings(input) {
    const out: ColumnSettings = {};
    if (input.exportFormat !== undefined) {
      if (!EXPORT_FORMATS.includes(input.exportFormat as never)) throw new BadRequestException('exportFormat must be wkt or geojson');
      out.exportFormat = input.exportFormat;
    }
    return out;
  },

  normalizeValue: (raw) => normalizeGeoValue(raw) as unknown as CellValue | null,

  filter: {
    kind: () => 'geo',
    // The bbox as strings (FilterCell has no number lists); JS number → string → number round-trips exactly.
    value: (cell) => cellBBox(cell)?.map(String) ?? [],
    sortKey: () => null,
  },
  sql: {
    hasIds: (r) => {
      const c = r.cell();
      return sql`(jsonb_typeof(${c} -> 'bbox') = 'array' and jsonb_array_length(${c} -> 'bbox') = 4
        and jsonb_typeof(${c} -> 'bbox' -> 0) = 'number' and jsonb_typeof(${c} -> 'bbox' -> 1) = 'number'
        and jsonb_typeof(${c} -> 'bbox' -> 2) = 'number' and jsonb_typeof(${c} -> 'bbox' -> 3) = 'number')`;
    },
    bbox: (r) => {
      const c = r.cell();
      return [bboxPart(c, 0), bboxPart(c, 1), bboxPart(c, 2), bboxPart(c, 3)];
    },
    sortKey: () => ({ expr: sql`(null::float8)`, type: 'number' }),
  },

  display(cell, column) {
    const geo = geoCell(cell);
    if (!geo) return '';
    return exportFormat(column.settings) === 'geojson' ? JSON.stringify(geo.geometry) : toWkt(geo.geometry);
  },
  formula: {
    type: () => 'text',
    value: ({ cell }) => {
      const geo = geoCell(cell);
      return geo ? geoSummary(geo) : null;
    },
  },
  mirror: {
    kind: 'text',
    text: (cell) => {
      const geo = geoCell(cell);
      return geo ? geoSummary(geo) : null;
    },
  },
  transfer: { mapped: true },
};
