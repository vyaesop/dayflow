/// Read-only "Board info" columns computed from the item itself:
/// `item_id`, `creation_log`, `last_updated` and `auto_number`.
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show FieldKind, ViewContext;
import 'column_type_definition.dart';

class ItemIdColumnType extends ColumnTypeDefinition {
  const ItemIdColumnType() : super('item_id');

  @override
  IconData get pickerIcon => Icons.tag_rounded;
  @override
  bool get boardInfo => true;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeItemId(l10n.term.item.one, l10n.term.item.oneCap);
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeItemId(l10n.term.item.one, l10n.term.item.oneCap);
  @override
  double get defaultWidth => 120;
  @override
  Widget? chip(CellChipRequest r) => itemIdCellChip(r);
  @override
  FieldKind get fieldKind => FieldKind.number;
  @override
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) => asNum(item.serial);
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);
}

class CreationLogColumnType extends ColumnTypeDefinition {
  const CreationLogColumnType() : super('creation_log');

  @override
  IconData get pickerIcon => Icons.history_rounded;
  @override
  bool get boardInfo => true;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeCreationLog;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeCreationLog;
  @override
  double get defaultWidth => 220;
  @override
  Widget? chip(CellChipRequest r) => creationLogCellChip(r);
  @override
  FieldKind get fieldKind => FieldKind.date;
  @override
  String? dateValue(BoardItem item, Map<String, dynamic>? cell) => localYmd(item.createdAt);
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => dateOf(item, column);
}

class LastUpdatedColumnType extends ColumnTypeDefinition {
  const LastUpdatedColumnType() : super('last_updated');

  @override
  IconData get pickerIcon => Icons.update_rounded;
  @override
  bool get boardInfo => true;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeLastUpdated;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeLastUpdated;
  @override
  double get defaultWidth => 220;
  @override
  Widget? chip(CellChipRequest r) => lastUpdatedCellChip(r);
  @override
  FieldKind get fieldKind => FieldKind.date;
  @override
  String? dateValue(BoardItem item, Map<String, dynamic>? cell) => localYmd(item.updatedAt);
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => dateOf(item, column);
}

class AutoNumberColumnType extends ColumnTypeDefinition {
  const AutoNumberColumnType() : super('auto_number');

  @override
  IconData get pickerIcon => Icons.format_list_numbered_rounded;
  @override
  bool get boardInfo => true;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeAutoNumber;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeAutoNumber;
  @override
  double get defaultWidth => 100;
  @override
  Widget? chip(CellChipRequest r) => autoNumberCellChip(r);
  @override
  FieldKind get fieldKind => FieldKind.number;

  /// 1-based position among the board's top-level items.
  @override
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) => ctx.indexByItemId[item.id];
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);
}
