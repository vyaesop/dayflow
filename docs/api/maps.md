# Maps: geography column, map view, GeoJSON

Generic platform features for anything with a place: projects, parcels,
assets, incidents. Everything is under `/v1` and behind the **`maps`**
feature flag (Settings → Features). When the flag is off, the endpoints and
new map views answer `403 {code:"feature_disabled", feature:"maps"}`.
Existing geography cells are kept.

## Geography column (`geo`)

A cell holds one GeoJSON geometry (RFC 7946, WGS 84, positions are
`[longitude, latitude]`) and an optional label:

```jsonc
{
  "geometry": { "type": "Polygon", "coordinates": [[[38.79, 8.99], [38.80, 8.99], [38.80, 9.00], [38.79, 9.00], [38.79, 8.99]]] },
  "label": "Plot 14/B",
  "bbox": [38.79, 8.99, 38.80, 9.00]          // computed by the server: [minLng, minLat, maxLng, maxLat]
}
```

Writes (`PUT /items/:id/columns/:columnId {value}`, item create `values`,
automations, imports) accept `{geometry, label?}`, a bare geometry, or a
GeoJSON `Feature` (`properties.label`/`name` become the label). `null`
clears the cell. Validation (`400`):

- types: `Point`, `LineString`, `Polygon`, `MultiPoint`, `MultiLineString`, `MultiPolygon`;
- longitude −180…180, latitude −90…90, finite numbers; altitude is dropped;
- a line needs ≥ 2 positions; a polygon ring ≥ 4 positions and must be closed
  (first position = last);
- at most **10,000** vertices per cell; label ≤ 200 characters.

Column settings: `{ "exportFormat": "wkt" | "geojson" }` (default `wkt`).

| Capability | Behaviour |
| --- | --- |
| Filter (`geo` kind) | `is_empty`, `is_not_empty`, `within_bbox` with value `[minLng, minLat, maxLng, maxLat]` — the geometry's bounding box lies entirely inside (edges inclusive). Compiled to SQL on the stored bbox (no PostGIS needed). |
| Sort | Not supported (a sort on it keeps board order). |
| CSV / Excel export, automation templates | WKT, e.g. `POINT (38.74 9.03)`; GeoJSON geometry text with `exportFormat: geojson`. |
| Spreadsheet import | WKT, GeoJSON text, or `lat, lng`. Header hints: `geometry`, `wkt`, `geojson`, `shape`, `footprint`. |
| Formula / mirror | The label, else WKT for points, else `Polygon (5 points)`. |

The older `location` column (`{address, lat?, lng?}`) is unchanged; map views
draw its cells with coordinates as points.

## Map view (`type: "map"`)

`POST /boards/:id/views {type:"map", name, config}`. Config keys, besides the
usual `filters`:

| Key | Meaning |
| --- | --- |
| `geoColumnIds` | Geography/location columns drawn as layers (absent = all). Each must be a `geo` or `location` column of the board. |
| `colorColumnId` | A status or dropdown column; shapes take its label colour. |

The client draws the board's items (after the view's filters), opens the item
on tap, fits the map to the items, toggles layers, and lets editors draw a
point/line/polygon on an item (an ordinary cell write).

## Tiles and overlays (organisation settings)

`GET /account/settings` returns, and admins `PATCH`, a `maps` section:

```jsonc
"maps": {
  "tileUrl": "https://tile.openstreetmap.org/{z}/{x}/{y}.png",   // must contain {z} {x} {y}; https://… or /path
  "tileAttribution": "© OpenStreetMap contributors",
  "maxZoom": 19,                                                  // 1–22
  "wmsUrl": null,                                                 // optional WMS overlay, e.g. the commission's GIS
  "wmsLayers": null                                               // comma-separated layer names
}
```

`null` resets a key to its default. Changes are audit-logged
(`account.settings_updated`).

> **Production: self-host the tiles.** The default points at OpenStreetMap's
> public tile server. That is fine for evaluation only: every map view then
> sends tile requests (with the viewer's IP and the area being viewed) to a
> third party, which conflicts with data-sovereignty requirements such as
> Ethiopia's Personal Data Protection Proclamation, and OSM's
> [tile usage policy](https://operations.osmfoundation.org/policies/tiles/)
> forbids heavy or production use. Run your own tile server (e.g. an
> OpenStreetMap tile stack, or a [PMTiles](https://docs.protomaps.com/) file
> rendered to raster tiles behind your own host) and set `tileUrl` to it —
> a same-origin path such as `/tiles/{z}/{x}/{y}.png` works. Keep the
> attribution text accurate for the data you serve. No other map data leaves
> the deployment: geometries are drawn client-side and never sent to the
> tile server.

## GeoJSON import / export

### `GET /boards/:id/geojson?columnId=&viewId=`

`application/geo+json` FeatureCollection of the items with a value in the
geography column (`columnId`, default the board's first one). `viewId`
applies that view's filters and hidden columns. Column permissions apply as
on the board. API tokens need `boards:read`.

```jsonc
{
  "type": "FeatureCollection",
  "dayflow": { "boardId": "…", "columnId": "…", "columnTitle": "Parcel" },
  "features": [
    {
      "type": "Feature",
      "id": "<item id>",
      "geometry": { "type": "Point", "coordinates": [38.74, 9.03] },
      "properties": { "name": "Bole parcel", "group": "Phase 1", "label": "Plot 14/B", "Status": "Working on it", "Budget": "1200" }
    }
  ]
}
```

Properties are the display text of every other item column (column titles
as keys; a title that collides with `name`/`group`/`label`/`id` or another
column gets ` (<column id>)` appended).

### `POST /boards/:id/geojson`

Body: `{ featureCollection, columnId?, groupId?, nameProperty? }` (or the
FeatureCollection itself as the body). Creates one item per Feature in
`groupId` (default: the first group), through the normal item write path
(validation, activity, automations, webhooks). API tokens need `boards:write`.

- The geometry goes to the geography column, `properties.label` to its label.
- The item name is `properties[nameProperty ?? "name"]` (else `Name`, `title`,
  `label`, else `Feature <n>`).
- Other properties map to writable columns by title (case-insensitive) or id
  and are converted like spreadsheet imports (status/dropdown by label text,
  dates, numbers, WKT for other geography columns).
- At most 2,000 features per request.

Response `201 { created, itemIds, errors: [{feature, message}] }` — invalid
geometries skip their feature; unmappable property values are reported but
the item is still created. An export imported into a board with the same
columns re-exports identically (ids aside).

Import bodies may be up to 4 MB (Vercel stops at 4.5 MB). The app sends 100
features per request; the menu is on the map view.
