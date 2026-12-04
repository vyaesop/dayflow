/// Pure logic of `geo` cells: parsing GeoJSON geometry, short summaries and
/// the editor's draft (tap to place a point or add vertices, undo, save).
///
/// A `geo` cell is `{geometry: {type, coordinates}, label?, bbox?}` with
/// GeoJSON coordinates in `[lng, lat]` order. `bbox` is computed by the
/// server; the client never sends it.
library;

import 'package:latlong2/latlong.dart';

import '../../l10n/l10n.dart';

/// Vertex limit the server enforces per geometry.
const maxGeoVertices = 10000;

/// The shapes of one geometry, ready to draw. Polygons keep their outer ring
/// only (holes are not drawn), without the closing position.
class GeoShapes {
  const GeoShapes({this.points = const [], this.lines = const [], this.polygons = const []});

  final List<LatLng> points;
  final List<List<LatLng>> lines;
  final List<List<LatLng>> polygons;

  bool get isEmpty => points.isEmpty && lines.isEmpty && polygons.isEmpty;

  /// Every position, for camera fitting.
  List<LatLng> get allPositions => [...points, for (final l in lines) ...l, for (final p in polygons) ...p];

  int get partCount => points.length + lines.length + polygons.length;
}

LatLng? _position(Object? raw) {
  if (raw is! List || raw.length < 2) return null;
  final lng = raw[0];
  final lat = raw[1];
  if (lng is! num || lat is! num) return null;
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
  return LatLng(lat.toDouble(), lng.toDouble());
}

List<LatLng> _positions(Object? raw) {
  if (raw is! List) return const [];
  return [for (final p in raw) ?_position(p)];
}

/// Outer ring of a polygon's coordinates, without the closing position.
List<LatLng> _outerRing(Object? rings) {
  if (rings is! List || rings.isEmpty) return const [];
  final ring = _positions(rings.first);
  if (ring.length > 1 && ring.first == ring.last) return ring.sublist(0, ring.length - 1);
  return ring;
}

/// Shapes of a GeoJSON geometry map, or null when it is not one.
GeoShapes? geoShapesOfGeometry(Object? geometry) {
  if (geometry is! Map) return null;
  final c = geometry['coordinates'];
  final shapes = switch (geometry['type']) {
    'Point' => GeoShapes(points: [?_position(c)]),
    'MultiPoint' => GeoShapes(points: _positions(c)),
    'LineString' => GeoShapes(lines: [_positions(c)]),
    'MultiLineString' => GeoShapes(lines: [if (c is List) for (final l in c) _positions(l)]),
    'Polygon' => GeoShapes(polygons: [_outerRing(c)]),
    'MultiPolygon' => GeoShapes(polygons: [if (c is List) for (final p in c) _outerRing(p)]),
    _ => null,
  };
  if (shapes == null) return null;
  final cleaned = GeoShapes(
    points: shapes.points,
    lines: [for (final l in shapes.lines) if (l.length >= 2) l],
    polygons: [for (final p in shapes.polygons) if (p.length >= 3) p],
  );
  return cleaned.isEmpty ? null : cleaned;
}

/// Shapes of a `geo` cell (`geometry`) or a `location` cell with `lat`/`lng`
/// (a point); null when the cell has nothing to draw.
GeoShapes? geoShapesOfCell(Object? cell) {
  if (cell is! Map) return null;
  if (cell['geometry'] != null) return geoShapesOfGeometry(cell['geometry']);
  final lat = cell['lat'];
  final lng = cell['lng'];
  if (lat is num && lng is num) {
    final point = _position([lng, lat]);
    return point == null ? null : GeoShapes(points: [point]);
  }
  return null;
}

String _coord(double v) => v.toStringAsFixed(2);

/// Chip text: the label, else "Point 9.03, 38.74" / "Polygon · 5 points" /
/// "Line · 3 points" / "4 shapes". Null when the cell holds no geometry.
String? geoSummary(AppLocalizations l10n, Map<String, dynamic>? cell) {
  final label = cell?['label'];
  final shapes = geoShapesOfCell(cell);
  if (shapes == null) return null;
  if (label is String && label.trim().isNotEmpty) return label.trim();
  if (shapes.partCount > 1) return l10n.geoSummaryShapes(shapes.partCount);
  if (shapes.points.isNotEmpty) {
    final p = shapes.points.first;
    return l10n.geoSummaryPoint(_coord(p.latitude), _coord(p.longitude));
  }
  if (shapes.lines.isNotEmpty) return l10n.geoSummaryLine(shapes.lines.first.length);
  return l10n.geoSummaryPolygon(shapes.polygons.first.length);
}

// ----------------------------------------------------------------- editing

enum GeoDrawMode { point, line, polygon }

/// Rounds to 6 decimals (about 0.1 m) so values stay small on the wire.
double _round(double v) => (v * 1e6).roundToDouble() / 1e6;

/// Wraps a longitude into [-180, 180] and clamps a latitude to [-90, 90]
/// (a tap on a repeated world copy can fall outside).
LatLng normalizeLatLng(LatLng p) {
  var lng = p.longitude;
  if (lng < -180 || lng > 180) lng = ((lng + 180) % 360 + 360) % 360 - 180;
  return LatLng(p.latitude.clamp(-90.0, 90.0), lng);
}

List<double> _lngLat(LatLng p) => [_round(p.longitude), _round(p.latitude)];

/// The geo editor's working copy: a mode and the placed vertices.
class GeoDraft {
  GeoDraft({this.mode = GeoDrawMode.point, List<LatLng>? vertices}) : vertices = vertices ?? [];

  /// Starts from an existing cell: its first point / line / polygon.
  factory GeoDraft.fromCell(Map<String, dynamic>? cell) {
    final shapes = geoShapesOfGeometry(cell?['geometry']);
    if (shapes == null) return GeoDraft();
    if (shapes.polygons.isNotEmpty) return GeoDraft(mode: GeoDrawMode.polygon, vertices: [...shapes.polygons.first]);
    if (shapes.lines.isNotEmpty) return GeoDraft(mode: GeoDrawMode.line, vertices: [...shapes.lines.first]);
    return GeoDraft(vertices: [shapes.points.first]);
  }

  GeoDrawMode mode;
  final List<LatLng> vertices;

  /// Switching mode keeps the vertices (a point keeps only the last one).
  void setMode(GeoDrawMode next) {
    mode = next;
    if (next == GeoDrawMode.point && vertices.length > 1) {
      final last = vertices.last;
      vertices
        ..clear()
        ..add(last);
    }
  }

  /// A tap on the map: moves the point, or appends a vertex.
  void tap(LatLng at) {
    final p = normalizeLatLng(at);
    if (mode == GeoDrawMode.point) {
      vertices
        ..clear()
        ..add(p);
    } else if (vertices.length < maxGeoVertices - 1) {
      vertices.add(p);
    }
  }

  void undo() {
    if (vertices.isNotEmpty) vertices.removeLast();
  }

  void clear() => vertices.clear();

  int get minVertices => switch (mode) {
        GeoDrawMode.point => 1,
        GeoDrawMode.line => 2,
        GeoDrawMode.polygon => 3,
      };

  bool get isEmpty => vertices.isEmpty;

  /// Enough vertices for the mode's geometry.
  bool get isComplete => vertices.length >= minVertices;

  /// GeoJSON geometry (polygon ring closed), or null when incomplete.
  Map<String, dynamic>? toGeometry() {
    if (!isComplete) return null;
    return switch (mode) {
      GeoDrawMode.point => {'type': 'Point', 'coordinates': _lngLat(vertices.last)},
      GeoDrawMode.line => {
          'type': 'LineString',
          'coordinates': [for (final v in vertices) _lngLat(v)],
        },
      GeoDrawMode.polygon => {
          'type': 'Polygon',
          'coordinates': [
            [for (final v in vertices) _lngLat(v), _lngLat(vertices.first)],
          ],
        },
    };
  }

  /// The cell value to write: `{geometry, label?}`, or null (clear) when
  /// nothing was placed.
  Map<String, dynamic>? toCell({String? label}) {
    final geometry = toGeometry();
    if (geometry == null) return null;
    final trimmed = label?.trim() ?? '';
    return {'geometry': geometry, if (trimmed.isNotEmpty) 'label': trimmed};
  }
}
