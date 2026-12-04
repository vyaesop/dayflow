/// The `geo` cell's chip and its map-picker editor.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/settings/org_settings.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../board/cell_editors.dart' show CellEditRequest, CellEditResult, CellChipRequest;
import 'geo_value.dart';
import 'map_tiles.dart';

/// Grid / item-card chip: the label or a short summary of the geometry.
Widget? geoCellChip(CellChipRequest r) {
  final summary = geoSummary(r.context.l10n, r.value);
  if (summary == null) return null;
  final shapes = geoShapesOfCell(r.value);
  final icon = shapes != null && shapes.points.isEmpty ? Icons.map_outlined : Icons.place_outlined;
  return GeoChip(icon: icon, label: summary);
}

class GeoChip extends StatelessWidget {
  const GeoChip({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: DfColors.textSecondary),
        const SizedBox(width: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
        ),
      ]),
    );
  }
}

/// Opens the map picker for a `geo` cell.
Future<CellEditResult> editGeoCell(CellEditRequest r) async {
  final picked = await showGeoEditor(r.context, title: r.column.title, initial: r.current);
  if (picked == null) return (changed: false, value: null, refresh: false);
  return (changed: true, value: picked.value, refresh: false);
}

/// The map picker as a near-full-height sheet. Returns null when dismissed,
/// else the value to write (`value: null` clears the cell).
Future<({Map<String, dynamic>? value})?> showGeoEditor(
  BuildContext context, {
  required String title,
  Map<String, dynamic>? initial,
}) {
  final settings = context.org.maps;
  return showModalBottomSheet<({Map<String, dynamic>? value})>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Dragging pans the map, not the sheet.
    enableDrag: false,
    builder: (sheetContext) => SizedBox(
      height: MediaQuery.sizeOf(sheetContext).height * 0.92,
      child: GeoEditorSheet(title: title, initial: initial, settings: settings),
    ),
  );
}

class GeoEditorSheet extends StatefulWidget {
  const GeoEditorSheet({super.key, required this.title, this.initial, this.settings = const MapSettings()});

  final String title;
  final Map<String, dynamic>? initial;
  final MapSettings settings;

  @override
  State<GeoEditorSheet> createState() => GeoEditorSheetState();
}

class GeoEditorSheetState extends State<GeoEditorSheet> {
  late final GeoDraft draft = GeoDraft.fromCell(widget.initial);
  late final _label = TextEditingController(text: widget.initial?['label'] as String? ?? '');

  bool get _hadValue => widget.initial?['geometry'] != null;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  /// A tap on the map (public so tests can place vertices directly).
  void placeAt(LatLng at) => setState(() => draft.tap(at));

  void _save() {
    if (draft.isEmpty) {
      Navigator.pop(context, (value: null));
      return;
    }
    Navigator.pop(context, (value: draft.toCell(label: _label.text)));
  }

  String _hint(AppLocalizations l10n) {
    final n = draft.vertices.length;
    return switch (draft.mode) {
      GeoDrawMode.point => n == 0 ? l10n.geoHintPoint : l10n.geoHintPointMove,
      GeoDrawMode.line => l10n.geoHintLine(n),
      GeoDrawMode.polygon => l10n.geoHintPolygon(n),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final vertices = draft.vertices;
    final canSave = draft.isComplete || (draft.isEmpty && _hadValue);

    final MapOptions options;
    if (vertices.length >= 2) {
      options = MapOptions(
        initialCameraFit: CameraFit.coordinates(coordinates: [...vertices], padding: const EdgeInsets.all(48), maxZoom: 16),
        maxZoom: widget.settings.maxZoom.toDouble(),
        onTap: (_, at) => placeAt(at),
      );
    } else {
      options = MapOptions(
        initialCenter: vertices.firstOrNull ?? defaultMapCenter,
        initialZoom: vertices.isEmpty ? 4 : 14,
        maxZoom: widget.settings.maxZoom.toDouble(),
        onTap: (_, at) => placeAt(at),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.xs, 0),
          child: Row(children: [
            Expanded(child: Text(widget.title, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.commonClose,
              onPressed: () => Navigator.pop(context),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
          child: SegmentedButton<GeoDrawMode>(
            key: const ValueKey('geo-mode'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: GeoDrawMode.point, icon: const Icon(Icons.place_outlined, size: 18), label: Text(l10n.geoModePoint)),
              ButtonSegment(value: GeoDrawMode.line, icon: const Icon(Icons.timeline_rounded, size: 18), label: Text(l10n.geoModeLine)),
              ButtonSegment(
                value: GeoDrawMode.polygon,
                icon: const Icon(Icons.pentagon_outlined, size: 18),
                label: Text(l10n.geoModePolygon),
              ),
            ],
            selected: {draft.mode},
            onSelectionChanged: (s) => setState(() => draft.setMode(s.first)),
          ),
        ),
        const SizedBox(height: DfSpacing.xs),
        Expanded(
          child: ClipRect(
            child: FlutterMap(
              key: const ValueKey('geo-map'),
              options: options,
              children: [
                ...baseMapLayers(widget.settings),
                if (draft.mode == GeoDrawMode.polygon && vertices.length >= 3)
                  PolygonLayer(polygons: [
                    Polygon(
                      points: [...vertices],
                      color: DfColors.primary.withValues(alpha: 0.25),
                      borderColor: DfColors.primary,
                      borderStrokeWidth: 2,
                    ),
                  ]),
                if (draft.mode != GeoDrawMode.point && vertices.length >= 2)
                  PolylineLayer(polylines: [Polyline(points: [...vertices], color: DfColors.primary, strokeWidth: 3)]),
                MarkerLayer(markers: [
                  if (draft.mode == GeoDrawMode.point && vertices.isNotEmpty)
                    Marker(
                      point: vertices.last,
                      width: 36,
                      height: 36,
                      alignment: Alignment.topCenter,
                      child: const Icon(Icons.place_rounded, size: 36, color: DfColors.primary),
                    )
                  else
                    for (final v in vertices)
                      Marker(
                        point: v,
                        width: 14,
                        height: 14,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: DfColors.primary, width: 3),
                          ),
                        ),
                      ),
                ]),
                MapAttribution(settings: widget.settings),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
          child: Row(children: [
            Expanded(child: Text(_hint(l10n), key: const ValueKey('geo-hint'), style: text.bodySmall)),
            IconButton(
              key: const ValueKey('geo-undo'),
              icon: const Icon(Icons.undo_rounded),
              tooltip: l10n.geoUndo,
              onPressed: vertices.isEmpty ? null : () => setState(draft.undo),
            ),
            IconButton(
              key: const ValueKey('geo-clear'),
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: l10n.commonClear,
              onPressed: vertices.isEmpty ? null : () => setState(draft.clear),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
          child: TextField(
            key: const ValueKey('geo-label'),
            controller: _label,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: l10n.geoLabel, hintText: l10n.geoLabelHint),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(DfSpacing.md),
          child: DfButton(
            key: const ValueKey('geo-save'),
            label: l10n.commonSave,
            onPressed: canSave ? _save : null,
          ),
        ),
      ]),
    );
  }
}
