/// Numeric columns: `number` and `rating`.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show ColumnSummary, FieldKind, NumberSummary, RatingSummary, ViewContext, formatNumberCell;
import 'column_type_definition.dart';

class NumberColumnType extends ColumnTypeDefinition {
  const NumberColumnType() : super('number');

  @override
  IconData get pickerIcon => Icons.numbers_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeNumber;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeNumber;
  @override
  double get defaultWidth => 120;
  @override
  Widget? chip(CellChipRequest r) => numberCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editNumberCell(r);
  @override
  FieldKind get fieldKind => FieldKind.number;
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);

  /// `settings.summary`: `sum` (default) | `avg` | `min` | `max` | `count`.
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final values = [for (final i in items) ?asNum(cellOf(i, column.id)?['number'])];
    if (values.isEmpty) return null;
    final mode = column.settings['summary'] as String? ?? 'sum';
    final num value = switch (mode) {
      'avg' => values.fold<num>(0, (s, v) => s + v) / values.length,
      'min' => values.reduce((a, b) => a < b ? a : b),
      'max' => values.reduce((a, b) => a > b ? a : b),
      'count' => values.length,
      _ => values.fold<num>(0, (s, v) => s + v),
    };
    final formatted = mode == 'count'
        ? NumberFormat.decimalPattern(locale).format(value)
        : formatNumberCell(column, value, locale: locale);
    final shown = mode == 'count' ? 'count' : (const {'sum', 'avg', 'min', 'max'}.contains(mode) ? mode : 'sum');
    return NumberSummary(value: value, mode: shown, formatted: formatted);
  }
}

class RatingColumnType extends ColumnTypeDefinition {
  const RatingColumnType() : super('rating');

  @override
  IconData get pickerIcon => Icons.star_border_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeRating;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeRating;
  @override
  double get defaultWidth => 130;
  @override
  Widget? chip(CellChipRequest r) => ratingCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editRatingCell(r);
  @override
  FieldKind get fieldKind => FieldKind.number;
  @override
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) => asNum(cell?['rating']);
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);

  /// Average rating, e.g. `★ 4.2`.
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final values = [for (final i in items) ?asNum(cellOf(i, column.id)?['rating'])];
    if (values.isEmpty) return null;
    final average = values.fold<num>(0, (s, v) => s + v) / values.length;
    final averageLabel = (NumberFormat.decimalPattern(locale)
          ..minimumFractionDigits = 1
          ..maximumFractionDigits = 1)
        .format(average);
    return RatingSummary(average: average, formatted: '★ $averageLabel');
  }
}
