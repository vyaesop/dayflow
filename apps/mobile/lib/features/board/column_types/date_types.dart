/// Calendar columns: `date` (a day, optional time) and `timeline` (a range).
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show ColumnSummary, FieldKind, ViewContext;
import 'column_type_definition.dart';

class DateColumnType extends ColumnTypeDefinition {
  const DateColumnType() : super('date');

  @override
  IconData get pickerIcon => Icons.event_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeDate;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeDate;
  @override
  double get defaultWidth => 120;
  @override
  Widget? chip(CellChipRequest r) => dateCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editDateCell(r);
  @override
  FieldKind get fieldKind => FieldKind.date;

  /// `YYYY-MM-DD HH:mm` when a time is set, so times order within a day.
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) {
    final cell = cellOf(item, column.id);
    final date = dateOf(item, column);
    if (date == null) return null;
    final time = cell?['time'];
    return time is String && time.isNotEmpty ? '$date $time' : date;
  }

  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final dates = [for (final i in items) ?dateOf(i, column)]..sort();
    return dates.isEmpty ? null : dateRangeSummary(dates.first, dates.last, locale);
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintDate;
}

class TimelineColumnType extends ColumnTypeDefinition {
  const TimelineColumnType() : super('timeline');

  @override
  IconData get pickerIcon => Icons.date_range_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeTimeline;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeTimeline;
  @override
  double get defaultWidth => 180;
  @override
  Widget? chip(CellChipRequest r) => timelineCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editTimelineCell(r);
  @override
  FieldKind get fieldKind => FieldKind.date;

  /// Filters and sorting use the range start.
  @override
  String? dateValue(BoardItem item, Map<String, dynamic>? cell) {
    final from = cell?['from'];
    return from is String && from.isNotEmpty ? from : null;
  }

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => dateOf(item, column);

  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final froms = <String>[];
    final tos = <String>[];
    for (final item in items) {
      final cell = cellOf(item, column.id);
      final from = cell?['from'];
      final to = cell?['to'];
      if (from is String && from.isNotEmpty) froms.add(from);
      if (to is String && to.isNotEmpty) tos.add(to);
    }
    if (froms.isEmpty && tos.isEmpty) return null;
    froms.sort();
    tos.sort();
    final from = froms.isEmpty ? tos.first : froms.first;
    final to = tos.isEmpty ? froms.last : tos.last;
    return dateRangeSummary(from, to, locale);
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintTimeline;
}
