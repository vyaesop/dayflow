/// Choice columns: `status` (one label), `dropdown` (one option) and `tags`
/// (several options).
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show ColumnSummary, FieldKind, StatusSummary, ViewContext;
import 'column_type_definition.dart';

class StatusColumnType extends ColumnTypeDefinition {
  const StatusColumnType() : super('status');

  @override
  IconData get pickerIcon => Icons.donut_large_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeStatus;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeStatus;
  @override
  double get defaultWidth => 140;
  @override
  Widget? chip(CellChipRequest r) => statusCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editStatusCell(r);
  @override
  FieldKind get fieldKind => FieldKind.choice;

  @override
  List<String> choiceIds(Map<String, dynamic> cell) {
    final id = cell['labelId'];
    return id is String && id.isNotEmpty ? [id] : const [];
  }

  /// Label order; ids no longer among the labels sort last.
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) {
    final id = choiceIdsOf(item, column).firstOrNull;
    if (id == null) return null;
    final index = column.statusLabels.indexWhere((l) => l.id == id);
    return index < 0 ? null : index;
  }

  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    if (items.isEmpty) return null;
    final counts = <String, int>{};
    for (final item in items) {
      final id = choiceIdsOf(item, column).firstOrNull;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    final ordered = <String, int>{};
    for (final label in column.statusLabels) {
      final count = counts.remove(label.id);
      if (count != null) ordered[label.id] = count;
    }
    ordered.addAll(counts); // labels no longer in settings keep their count
    return StatusSummary(counts: ordered, total: items.length);
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintStatus(l10n.term.group.one, l10n.term.group.oneCap);
}

/// Shared behaviour of `dropdown` and `tags`.
abstract class _OptionsColumnType extends ColumnTypeDefinition {
  const _OptionsColumnType(super.id);

  @override
  Widget? chip(CellChipRequest r) => optionsCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editOptionsCell(r);
  @override
  FieldKind get fieldKind => FieldKind.choice;

  /// Option order of the first selected option.
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) =>
      optionIndex(column, choiceIdsOf(item, column).firstOrNull);
}

class DropdownColumnType extends _OptionsColumnType {
  const DropdownColumnType() : super('dropdown');

  @override
  IconData get pickerIcon => Icons.arrow_drop_down_circle_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeDropdown;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeDropdown;
}

class TagsColumnType extends _OptionsColumnType {
  const TagsColumnType() : super('tags');

  @override
  IconData get pickerIcon => Icons.sell_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeTags;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeTags;
  @override
  double get defaultWidth => 190;
}
