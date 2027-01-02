/// `geo`: a GeoJSON geometry (point, line or polygon) with an optional label.
/// Filters by emptiness only and does not sort.
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../../maps/geo_editor.dart';
import '../cell_editors.dart' show CellEditResult;
import '../view_engine.dart' show FieldKind, ViewContext;
import 'column_type_definition.dart';

class GeoColumnType extends ColumnTypeDefinition {
  const GeoColumnType() : super('geo');

  @override
  IconData get pickerIcon => Icons.map_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeGeo;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeGeo;
  @override
  double get defaultWidth => 180;
  @override
  Widget? chip(CellChipRequest r) => geoCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editGeoCell(r);

  /// Emptiness filters (is empty / is not empty).
  @override
  FieldKind get fieldKind => FieldKind.files;
  @override
  bool hasValue(BoardItem item, BoardColumn column) => cellOf(item, column.id)?['geometry'] is Map;

  /// Not sortable.
  @override
  bool get sortable => false;
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => null;
}
