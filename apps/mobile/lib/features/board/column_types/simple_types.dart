/// Single-purpose columns: `checkbox` and `files`.
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show CheckboxSummary, ColumnSummary, FieldKind, ViewContext;
import 'column_type_definition.dart';

class CheckboxColumnType extends ColumnTypeDefinition {
  const CheckboxColumnType() : super('checkbox');

  @override
  IconData get pickerIcon => Icons.check_box_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeCheckbox;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeCheckbox;
  @override
  double get defaultWidth => 100;
  @override
  Widget? chip(CellChipRequest r) => checkboxCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editCheckboxCell(r);
  @override
  FieldKind get fieldKind => FieldKind.checkbox;

  /// Checked first.
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) =>
      cellChecked(item, column) ? 0 : 1;

  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    if (items.isEmpty) return null;
    return CheckboxSummary(checked: items.where((i) => cellChecked(i, column)).length, total: items.length);
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintCheckbox;
}

class FilesColumnType extends ColumnTypeDefinition {
  const FilesColumnType() : super('files');

  @override
  IconData get pickerIcon => Icons.attach_file_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeFiles;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeFiles;
  @override
  double get defaultWidth => 140;
  @override
  Widget? chip(CellChipRequest r) => filesCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editFilesCell(r);
  @override
  FieldKind get fieldKind => FieldKind.files;

  /// Number of files; empty cells sort last.
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) {
    final files = cellFileIds(item, column);
    return files.isEmpty ? null : files.length;
  }
}
