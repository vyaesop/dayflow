import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/api/api_errors.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_misc.dart';
import '../admin/admin_common.dart' show saveAdminFile;
import '../board/board_controller.dart';

/// `GET`/`POST /boards/:id/geojson` (`docs/api/maps.md`).
class GeoJsonApi {
  GeoJsonApi(this._api);

  final ApiClient _api;

  Future<String> export(String boardId, {String? viewId}) =>
      _api.getText('/boards/$boardId/geojson${viewId != null ? '?viewId=$viewId' : ''}');

  /// Features per request, so a large file never outlasts the client timeout.
  static const batchSize = 100;

  Future<({int created, List<String> errors})> import(String boardId, Map<String, dynamic> collection) async {
    final features = collection['features'] as List<dynamic>;
    var created = 0;
    final errors = <String>[];
    for (var start = 0; start < features.length; start += batchSize) {
      final json = await _api.post('/boards/$boardId/geojson', body: {
        'featureCollection': {'type': 'FeatureCollection', 'features': features.skip(start).take(batchSize).toList()},
      });
      created += json['created'] as int? ?? 0;
      for (final e in (json['errors'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>()) {
        errors.add('#${start + (e['feature'] as int? ?? 0) + 1}: ${e['message']}');
      }
    }
    return (created: created, errors: errors);
  }
}

final geoJsonApiProvider = Provider<GeoJsonApi>((ref) => GeoJsonApi(ApiClient.instance));

/// Picks the file to import; overridden in widget tests.
final geoJsonPickerProvider = Provider<Future<List<int>?> Function()>(
  (ref) => () async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['geojson', 'json'], withData: true);
    return picked?.files.firstOrNull?.bytes;
  },
);

/// The FeatureCollection in [bytes], or null when the file is something else.
Map<String, dynamic>? parseFeatureCollection(List<int> bytes) {
  try {
    final json = jsonDecode(utf8.decode(bytes));
    return json is Map<String, dynamic> && json['type'] == 'FeatureCollection' && json['features'] is List ? json : null;
  } on FormatException {
    return null;
  }
}

/// Import/export entries of the map screen.
class GeoJsonMenu extends ConsumerStatefulWidget {
  const GeoJsonMenu({super.key, required this.board, this.viewId});

  final BoardDetail board;
  final String? viewId;

  @override
  ConsumerState<GeoJsonMenu> createState() => _GeoJsonMenuState();
}

class _GeoJsonMenuState extends ConsumerState<GeoJsonMenu> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    final body = await ref.read(geoJsonApiProvider).export(widget.board.id, viewId: widget.viewId);
    if (mounted) await saveAdminFile(context, ref, 'map.geojson', utf8.encode(body), isText: true);
  }

  Future<void> _import() async {
    final bytes = await ref.read(geoJsonPickerProvider)();
    if (bytes == null || !mounted) return;
    final l10n = context.l10n;
    final collection = parseFeatureCollection(bytes);
    if (collection == null) return showDfToast(context, l10n.mapGeoJsonInvalid, icon: Icons.error_outline_rounded);
    final ({int created, List<String> errors}) result;
    try {
      result = await ref.read(geoJsonApiProvider).import(widget.board.id, collection);
    } finally {
      // Earlier batches stay even when a later one fails.
      if (mounted) ref.invalidate(boardControllerProvider(widget.board.id));
    }
    if (!mounted) return;
    final term = context.term.item;
    final summary = l10n.mapGeoJsonImported(result.created, term.one, term.many);
    if (result.errors.isEmpty) return showDfToast(context, summary);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(summary),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(l10n.mapGeoJsonProblems),
              for (final e in result.errors.take(50)) Text(e, style: Theme.of(dialogContext).textTheme.bodySmall),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.commonClose))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!widget.board.itemColumns.any((c) => c.type == 'geo')) return const SizedBox.shrink();
    return PopupMenuButton<Future<void> Function()>(
      key: const ValueKey('map-geojson-menu'),
      enabled: !_busy,
      onSelected: _run,
      itemBuilder: (_) => [
        PopupMenuItem(value: _export, child: Text(l10n.mapGeoJsonExport)),
        if (widget.board.canCreateItems) PopupMenuItem(value: _import, child: Text(l10n.mapGeoJsonImport)),
      ],
    );
  }
}
