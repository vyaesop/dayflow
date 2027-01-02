/// The board `map` view: items with a geometry (`geo` columns, and
/// `location` cells that carry lat/lng) as markers, lines and polygons over
/// the organisation's tiles.
///
/// View config keys: `geoColumnIds` (layers shown; default all),
/// `colorColumnId` (a status or dropdown column whose label colour colours
/// the shapes) and the usual `filters`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/models.dart';
import '../../core/settings/org_settings.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/board_controller.dart';
import '../board/view_engine.dart';
import 'geo_editor.dart';
import 'geo_value.dart';
import 'geojson_transfer.dart';
import 'map_tiles.dart';

/// Column types the map can draw.
bool isMapLayerType(String type) => type == 'geo' || type == 'location';

/// Column types whose label colour can colour the shapes.
bool isMapColorType(String type) => type == 'status' || type == 'dropdown';

/// One item's geometry in one layer column, with its colour.
class MapFeature {
  const MapFeature({required this.item, required this.column, required this.shapes, required this.color});

  final BoardItem item;
  final BoardColumn column;
  final GeoShapes shapes;
  final Color color;
}

/// Colour of [item] by [colorColumn]'s label (grey when unset).
Color mapItemColor(BoardItem item, BoardColumn? colorColumn) {
  if (colorColumn == null) return DfColors.statusGrey;
  final cell = item.values[colorColumn.id];
  if (cell is! Map) return DfColors.statusGrey;
  String? token;
  if (colorColumn.type == 'status') {
    final id = cell['labelId'];
    token = colorColumn.statusLabels.where((l) => l.id == id).firstOrNull?.color;
  } else {
    final ids = cell['optionIds'];
    final id = ids is List && ids.isNotEmpty ? ids.first : null;
    token = colorColumn.options.where((o) => o['id'] == id).firstOrNull?['color'] as String?;
  }
  return token == null ? DfColors.statusGrey : DfColors.token(token);
}

/// The layer columns [config] selects (`geoColumnIds`; all when unset).
List<BoardColumn> mapLayerColumns(BoardDetail board, Map<String, dynamic> config) {
  final all = board.itemColumns.where((c) => isMapLayerType(c.type)).toList();
  final ids = config['geoColumnIds'];
  if (ids is! List || ids.isEmpty) return all;
  final chosen = all.where((c) => ids.contains(c.id)).toList();
  return chosen.isEmpty ? all : chosen;
}

/// The colour column [config] names, when it still exists and fits.
BoardColumn? mapColorColumn(BoardDetail board, Map<String, dynamic> config) {
  final id = config['colorColumnId'];
  return board.itemColumns.where((c) => c.id == id && isMapColorType(c.type)).firstOrNull;
}

/// Features of [items] in [layers], coloured by [colorColumn].
List<MapFeature> mapFeatures(List<BoardItem> items, List<BoardColumn> layers, BoardColumn? colorColumn) => [
      for (final item in items)
        for (final column in layers)
          if (geoShapesOfCell(item.values[column.id]) case final shapes?)
            MapFeature(item: item, column: column, shapes: shapes, color: mapItemColor(item, colorColumn)),
    ];

// ------------------------------------------------------------------ screen

class MapScreen extends ConsumerWidget {
  const MapScreen({super.key, required this.boardId, this.viewId});

  final String boardId;
  final String? viewId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(boardControllerProvider(boardId));
    final controller = ref.read(boardControllerProvider(boardId).notifier);
    final auth = ref.watch(authControllerProvider);
    final meUserId = auth is SignedIn ? auth.me.id : null;
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final board = state.value;
    final view = board?.views.where((v) => v.id == viewId).firstOrNull;

    Future<void> guard(Future<void> Function() action) async {
      try {
        await action();
      } on ApiException catch (e) {
        if (context.mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
      }
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.pop()),
        centerTitle: false,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(board?.name ?? l10n.boardViewTypeMap, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (board != null) Text(view?.name ?? l10n.boardViewTypeMap, style: text.labelSmall),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_rows_outlined),
            tooltip: l10n.boardTableViewTooltip,
            onPressed: () => context.pushReplacement('/boards/$boardId'),
          ),
          if (board != null) GeoJsonMenu(board: board, viewId: view?.id),
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$error', style: text.bodySmall),
            const SizedBox(height: DfSpacing.md),
            DfButton(
              label: l10n.commonTryAgain,
              variant: DfButtonVariant.tonal,
              expand: false,
              onPressed: () => ref.invalidate(boardControllerProvider(boardId)),
            ),
          ]),
        ),
        data: (board) => BoardMapView(
          board: board,
          config: view?.config ?? const {},
          settings: context.org.maps,
          meUserId: meUserId,
          onOpenItem: (item) => context.push('/items/${item.id}'),
          onConfigChanged: view == null || !board.canEdit
              ? null
              : (config) => guard(() => controller.updateViewConfig(view.id, config)),
          onWriteGeo: (itemId, columnId, value) =>
              guard(() => controller.setCell(itemId: itemId, columnId: columnId, value: value)),
          onAddGeoColumn: board.canEdit ? () => guard(() => controller.addColumn(type: 'geo', title: l10n.colTypeGeo)) : null,
        ),
      ),
    );
  }
}

/// The map itself, wired through callbacks (testable without providers).
class BoardMapView extends StatefulWidget {
  const BoardMapView({
    super.key,
    required this.board,
    required this.config,
    required this.onOpenItem,
    this.settings = const MapSettings(),
    this.meUserId,
    this.onConfigChanged,
    this.onWriteGeo,
    this.onAddGeoColumn,
  });

  final BoardDetail board;

  /// The view's raw config (filters, geoColumnIds, colorColumnId).
  final Map<String, dynamic> config;
  final MapSettings settings;
  final String? meUserId;
  final ValueChanged<BoardItem> onOpenItem;

  /// Persists a changed config; null when the viewer cannot edit the view.
  final ValueChanged<Map<String, dynamic>>? onConfigChanged;

  /// Writes a geo cell; null for read-only boards.
  final Future<void> Function(String itemId, String columnId, Map<String, dynamic>? value)? onWriteGeo;
  final VoidCallback? onAddGeoColumn;

  @override
  State<BoardMapView> createState() => _BoardMapViewState();
}

class _BoardMapViewState extends State<BoardMapView> {
  final _map = MapController();
  final _lineHits = LayerHitNotifier<String>(null);
  final _polygonHits = LayerHitNotifier<String>(null);

  /// Local overrides until the parent's config catches up.
  Set<String>? _visible;
  String? Function()? _colorColumnId;
  bool _wms = false;

  @override
  void dispose() {
    _lineHits.dispose();
    _polygonHits.dispose();
    _map.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _config => {
        ...widget.config,
        if (_visible != null) 'geoColumnIds': _visible!.toList(),
        if (_colorColumnId != null) 'colorColumnId': _colorColumnId!(),
      };

  void _persist() {
    final config = {..._config}..removeWhere((key, value) => value == null);
    widget.onConfigChanged?.call(config);
  }

  void _toggleLayer(BoardColumn column, Set<String> visible) {
    final next = {...visible};
    if (!next.remove(column.id)) next.add(column.id);
    setState(() => _visible = next);
    // An empty selection means "all" on the server: keep it local.
    if (next.isNotEmpty) _persist();
  }

  void _setColorColumn(String? id) {
    setState(() => _colorColumnId = () => id);
    _persist();
  }

  BoardItem? _itemById(String id) {
    for (final g in widget.board.groups) {
      for (final i in g.items) {
        if (i.id == id) return i;
      }
    }
    return null;
  }

  void _openHit(LayerHitNotifier<String> hits) {
    final id = hits.value?.hitValues.firstOrNull;
    final item = id == null ? null : _itemById(id);
    if (item != null) widget.onOpenItem(item);
  }

  void _fit(List<LatLng> positions) {
    if (positions.isEmpty) return;
    _map.fitCamera(CameraFit.coordinates(coordinates: positions, padding: const EdgeInsets.all(48), maxZoom: 16));
  }

  Future<void> _pickColorColumn(List<BoardColumn> candidates, BoardColumn? current) async {
    final l10n = context.l10n;
    final picked = await showModalBottomSheet<({String? id})>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(l10n.mapColorBy, style: Theme.of(sheetContext).textTheme.titleMedium),
          ),
          ListTile(
            leading: const Icon(Icons.circle, color: DfColors.statusGrey),
            title: Text(l10n.commonNone),
            trailing: current == null ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
            onTap: () => Navigator.pop(sheetContext, (id: null)),
          ),
          for (final c in candidates)
            ListTile(
              key: ValueKey('map-color-${c.id}'),
              leading: const Icon(Icons.palette_outlined),
              title: Text(c.title),
              trailing: current?.id == c.id ? const Icon(Icons.check_rounded, color: DfColors.primary) : null,
              onTap: () => Navigator.pop(sheetContext, (id: c.id)),
            ),
        ]),
      ),
    );
    if (picked != null && mounted) _setColorColumn(picked.id);
  }

  /// "Draw on an item": pick the column (when several) and the item, then
  /// open the geo editor and write the cell.
  Future<void> _drawOnItem(List<BoardItem> items, List<BoardColumn> geoColumns) async {
    final write = widget.onWriteGeo;
    if (write == null || geoColumns.isEmpty) return;
    final l10n = context.l10n;
    var column = geoColumns.first;
    if (geoColumns.length > 1) {
      final picked = await showModalBottomSheet<BoardColumn>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.all(DfSpacing.md),
              child: Text(l10n.mapDrawPickColumn, style: Theme.of(sheetContext).textTheme.titleMedium),
            ),
            for (final c in geoColumns)
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: Text(c.title),
                onTap: () => Navigator.pop(sheetContext, c),
              ),
          ]),
        ),
      );
      if (picked == null || !mounted) return;
      column = picked;
    }
    final missing = items.where((i) => geoShapesOfCell(i.values[column.id]) == null).toList();
    final placed = items.where((i) => geoShapesOfCell(i.values[column.id]) != null).toList();
    final item = await showModalBottomSheet<BoardItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final text = Theme.of(sheetContext).textTheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.95,
          builder: (_, scroll) => ListView(controller: scroll, children: [
            Padding(
              padding: const EdgeInsets.all(DfSpacing.md),
              child: Text(l10n.mapDrawPickItem(sheetContext.term.item.one), style: text.titleMedium),
            ),
            if (missing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
                child: Text(l10n.mapDrawWithoutGeometry, style: text.labelMedium),
              ),
            for (final i in missing)
              ListTile(
                key: ValueKey('map-draw-item-${i.id}'),
                leading: const Icon(Icons.add_location_alt_outlined),
                title: Text(i.name),
                onTap: () => Navigator.pop(sheetContext, i),
              ),
            if (placed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, 0),
                child: Text(l10n.mapDrawWithGeometry, style: text.labelMedium),
              ),
            for (final i in placed)
              ListTile(
                key: ValueKey('map-draw-item-${i.id}'),
                leading: const Icon(Icons.edit_location_alt_outlined),
                title: Text(i.name),
                onTap: () => Navigator.pop(sheetContext, i),
              ),
          ]),
        );
      },
    );
    if (item == null || !mounted) return;
    final cell = item.values[column.id];
    final result = await showGeoEditor(
      context,
      title: '${item.name} · ${column.title}',
      initial: cell is Map<String, dynamic> ? cell : null,
    );
    if (result == null) return;
    await write(item.id, column.id, result.value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final board = widget.board;
    final config = _config;
    final allLayers = board.itemColumns.where((c) => isMapLayerType(c.type)).toList();

    if (allLayers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DfSpacing.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.map_outlined, size: 48, color: DfColors.textTertiary),
            const SizedBox(height: DfSpacing.sm),
            Text(l10n.mapNoGeoColumns(context.term.board.one, context.term.board.oneCap), textAlign: TextAlign.center, style: text.bodyMedium),
            if (widget.onAddGeoColumn != null) ...[
              const SizedBox(height: DfSpacing.md),
              DfButton(
                key: const ValueKey('map-add-geo-column'),
                label: l10n.mapAddGeoColumn,
                expand: false,
                variant: DfButtonVariant.tonal,
                onPressed: widget.onAddGeoColumn,
              ),
            ],
          ]),
        ),
      );
    }

    final visible = _visible ?? mapLayerColumns(board, widget.config).map((c) => c.id).toSet();
    final layers = allLayers.where((c) => visible.contains(c.id)).toList();
    final colorCandidates = board.itemColumns.where((c) => isMapColorType(c.type)).toList();
    final colorColumn = mapColorColumn(board, config);

    final viewConfig = ViewConfig.fromJson(widget.config);
    final groups = applyView(board, viewConfig, ViewContext.forBoard(board, meUserId: widget.meUserId));
    final items = [for (final g in groups) ...g.items];
    final features = mapFeatures(items, layers, colorColumn);
    final positions = [for (final f in features) ...f.shapes.allPositions];
    final editableGeo = layers.where((c) => c.type == 'geo').toList();

    final markers = <Marker>[];
    final lines = <Polyline<String>>[];
    final polygons = <Polygon<String>>[];
    for (final f in features) {
      for (final (index, p) in f.shapes.points.indexed) {
        markers.add(Marker(
          point: p,
          width: 34,
          height: 34,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            key: ValueKey('map-marker-${f.item.id}-${f.column.id}-$index'),
            onTap: () => widget.onOpenItem(f.item),
            child: Semantics(
              button: true,
              label: f.item.name,
              child: Icon(Icons.place_rounded, size: 34, color: f.color, shadows: const [Shadow(blurRadius: 3, color: Colors.black26)]),
            ),
          ),
        ));
      }
      for (final l in f.shapes.lines) {
        lines.add(Polyline(points: l, color: f.color, strokeWidth: 4, hitValue: f.item.id));
      }
      for (final p in f.shapes.polygons) {
        polygons.add(Polygon(
          points: p,
          color: f.color.withValues(alpha: 0.3),
          borderColor: f.color,
          borderStrokeWidth: 2,
          hitValue: f.item.id,
        ));
      }
    }

    final options = MapOptions(
      initialCenter: defaultMapCenter,
      initialZoom: 3,
      initialCameraFit: positions.isEmpty
          ? null
          : CameraFit.coordinates(coordinates: positions, padding: const EdgeInsets.all(48), maxZoom: 16),
      maxZoom: widget.settings.maxZoom.toDouble(),
    );

    return Column(children: [
      SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
          children: [
            for (final column in allLayers)
              Padding(
                padding: const EdgeInsets.only(right: DfSpacing.xs),
                child: FilterChip(
                  key: ValueKey('map-layer-${column.id}'),
                  avatar: Icon(column.type == 'geo' ? Icons.map_outlined : Icons.place_outlined, size: 16),
                  label: Text(column.title),
                  selected: visible.contains(column.id),
                  showCheckmark: false,
                  onSelected: (_) => _toggleLayer(column, visible),
                ),
              ),
            if (colorCandidates.isNotEmpty)
              ActionChip(
                key: const ValueKey('map-color-by'),
                avatar: const Icon(Icons.palette_outlined, size: 16),
                label: Text(colorColumn == null ? l10n.mapColorBy : l10n.mapColorByColumn(colorColumn.title)),
                onPressed: () => _pickColorColumn(colorCandidates, colorColumn),
              ),
            if (viewConfig.hasFilters)
              Padding(
                padding: const EdgeInsets.only(left: DfSpacing.xs),
                child: Center(child: Text(l10n.boardKanbanFilteredByView, style: text.labelSmall)),
              ),
          ],
        ),
      ),
      Expanded(
        child: ClipRect(
          child: Stack(children: [
            FlutterMap(
              key: const ValueKey('board-map'),
              mapController: _map,
              options: options,
              children: [
                ...baseMapLayers(widget.settings, wms: _wms),
                if (polygons.isNotEmpty)
                  GestureDetector(
                    onTap: () => _openHit(_polygonHits),
                    child: PolygonLayer<String>(polygons: polygons, hitNotifier: _polygonHits),
                  ),
                if (lines.isNotEmpty)
                  GestureDetector(
                    onTap: () => _openHit(_lineHits),
                    child: PolylineLayer<String>(polylines: lines, hitNotifier: _lineHits),
                  ),
                MarkerLayer(markers: markers),
                MapAttribution(settings: widget.settings),
              ],
            ),
            Positioned(
              right: DfSpacing.sm,
              top: DfSpacing.sm,
              child: Column(children: [
                _MapButton(
                  key: const ValueKey('map-fit'),
                  icon: Icons.fit_screen_outlined,
                  tooltip: l10n.mapFitToItems(context.term.item.many),
                  onPressed: positions.isEmpty ? null : () => _fit(positions),
                ),
                if (widget.settings.hasWms) ...[
                  const SizedBox(height: DfSpacing.xs),
                  _MapButton(
                    key: const ValueKey('map-wms'),
                    icon: _wms ? Icons.layers_rounded : Icons.layers_outlined,
                    tooltip: l10n.mapWmsOverlay,
                    selected: _wms,
                    onPressed: () => setState(() => _wms = !_wms),
                  ),
                ],
                if (widget.onWriteGeo != null && editableGeo.isNotEmpty) ...[
                  const SizedBox(height: DfSpacing.xs),
                  _MapButton(
                    key: const ValueKey('map-draw'),
                    icon: Icons.edit_location_alt_outlined,
                    tooltip: l10n.mapDrawOnItem,
                    onPressed: () => _drawOnItem(items, editableGeo),
                  ),
                ],
              ]),
            ),
            if (colorColumn != null) Positioned(left: DfSpacing.sm, bottom: DfSpacing.sm, child: _Legend(column: colorColumn)),
            if (features.isEmpty)
              Positioned(
                left: DfSpacing.md,
                right: DfSpacing.md,
                top: DfSpacing.md,
                child: Center(
                  child: DfCard(
                    padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.sm),
                    child: Text(l10n.mapNothingPlaced(context.term.item.many), style: text.bodySmall),
                  ),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.selected = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected ? DfColors.primary : (isDark ? DfColors.surfaceDark : DfColors.surface),
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        icon: Icon(icon, color: selected ? DfColors.textOnColor : null),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}

/// Colour key of the colour-by column.
class _Legend extends StatelessWidget {
  const _Legend({required this.column});

  final BoardColumn column;

  @override
  Widget build(BuildContext context) {
    final entries = column.type == 'status'
        ? [for (final l in column.statusLabels) (label: l.label, color: l.color)]
        : [for (final o in column.options) (label: '${o['label'] ?? ''}', color: '${o['color'] ?? 'grey'}')];
    if (entries.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const ValueKey('map-legend'),
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.all(DfSpacing.xs),
      decoration: BoxDecoration(
        color: (isDark ? DfColors.surfaceDark : DfColors.surface).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(DfRadius.sm),
      ),
      child: Wrap(spacing: DfSpacing.xs, runSpacing: 2, children: [
        for (final e in entries)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 10, color: DfColors.token(e.color)),
            const SizedBox(width: 3),
            Text(e.label, style: Theme.of(context).textTheme.labelSmall),
          ]),
      ]),
    );
  }
}
