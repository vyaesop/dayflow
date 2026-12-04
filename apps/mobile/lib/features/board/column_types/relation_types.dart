/// Relation and computed column types (docs/api/relations.md):
/// `dependency`, `connect_boards` (link cells written as `{itemIds}`),
/// `mirror`, `formula`, `progress` (read-only, computed by the server) and
/// `time_tracking` (timer and entry endpoints).
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_errors.dart';
import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/terminology.dart';
import '../../../ui/widgets/df_misc.dart';
import '../cell_editors.dart' show CellEditResult;
import '../relations/formula_editor.dart';
import '../relations/link_item_picker.dart';
import '../relations/relation_cells.dart';
import '../relations/relation_settings.dart';
import '../relations/relations_api.dart';
import '../relations/time_tracking.dart';
import '../view_engine.dart' show ColumnSummary, FieldKind, NumberSummary, ViewContext;
import 'column_type_definition.dart';

const CellEditResult _dismissed = (changed: false, value: null, refresh: false);

List<({String id, String name})> _linked(Map<String, dynamic>? cell) => [
      for (final i in (cell?['items'] as List<dynamic>? ?? const []))
        if (i is Map && i['id'] != null) (id: '${i['id']}', name: '${i['name'] ?? ''}'),
    ];

/// First linked name, lower-cased (sort key of link columns).
Comparable<Object>? _firstName(BoardItem item, BoardColumn column) {
  final first = _linked(cellOf(item, column.id)).firstOrNull;
  return first?.name.toLowerCase();
}

/// Writes a link cell itself (so the refetch shows names) and reports errors.
Future<CellEditResult> _writeLinks(CellEditRequest r, List<String> ids) async {
  try {
    await RelationsApi.instance.writeCell(r.item.id, r.column.id, ids.isEmpty ? null : {'itemIds': ids});
    return (changed: false, value: null, refresh: true);
  } catch (e) {
    if (r.context.mounted) {
      showDfToast(r.context, r.context.apiErrorText(e, columns: r.boardColumns), icon: Icons.error_outline_rounded);
    }
    return _dismissed;
  }
}

String _number(num value, String? locale) => NumberFormat.decimalPattern(locale).format(value);

// -------------------------------------------------------------- dependency

class DependencyColumnType extends ColumnTypeDefinition {
  const DependencyColumnType() : super('dependency');

  @override
  IconData get pickerIcon => Icons.device_hub_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeDependency;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeDependency;
  @override
  double get defaultWidth => 180;
  @override
  bool get allowedOnSubitems => false;

  @override
  Widget? chip(CellChipRequest r) => dependencyChip(r.context, r.value);

  /// Picks blockers among the board's items; a cycle answers 400.
  @override
  Future<CellEditResult> edit(CellEditRequest r) async {
    final l10n = r.context.l10n;
    String boardId;
    try {
      boardId = RelationColumnDirectory.boardOf(r.column.id) ?? await RelationsApi.instance.boardIdOfItem(r.item.id);
    } catch (e) {
      if (r.context.mounted) showDfToast(r.context, r.context.apiErrorText(e), icon: Icons.error_outline_rounded);
      return _dismissed;
    }
    if (!r.context.mounted) return _dismissed;
    final picked = await showLinkItemPicker(
      r.context,
      title: l10n.dependencyColPickTitle(r.item.name),
      boardIds: [boardId],
      selected: _linked(r.current),
      excludeItemId: r.item.id,
    );
    if (picked == null || !r.context.mounted) return _dismissed;
    return _writeLinks(r, picked);
  }

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => _firstName(item, column);

  @override
  bool get hasSettingsSheet => true;
  @override
  Future<Map<String, dynamic>?> editSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
      editDependencySettings(context, column, board);
}

// ---------------------------------------------------------- connect boards

class ConnectBoardsColumnType extends ColumnTypeDefinition {
  const ConnectBoardsColumnType() : super('connect_boards');

  @override
  IconData get pickerIcon => Icons.link_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeConnectBoards(l10n.term.board.many, l10n.term.board.manyCap);
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeConnectBoards(l10n.term.board.many, l10n.term.board.manyCap);
  @override
  double get defaultWidth => 200;
  @override
  bool get allowedOnSubitems => false;

  @override
  Widget? chip(CellChipRequest r) => connectBoardsChip(r.context, r.value);

  /// Picks items on the connected boards; links the writer cannot see are kept by the server.
  @override
  Future<CellEditResult> edit(CellEditRequest r) async {
    final boardIds = asIds(r.column.settings['boardIds']);
    if (boardIds.isEmpty) {
      showDfToast(r.context, r.context.l10n.connectColNoBoards(r.context.term.board.many, r.context.term.board.manyCap), icon: Icons.info_outline_rounded);
      return _dismissed;
    }
    final picked = await showLinkItemPicker(
      r.context,
      title: r.column.title,
      boardIds: boardIds,
      selected: _linked(r.current),
      excludeItemId: r.item.id,
      multiple: r.column.settings['allowMultiple'] != false,
    );
    if (picked == null || !r.context.mounted) return _dismissed;
    return _writeLinks(r, picked);
  }

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => _firstName(item, column);

  @override
  bool get hasSettingsSheet => true;
  @override
  Future<Map<String, dynamic>?> editSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
      editConnectBoardsSettings(context, column, board);
}

// ------------------------------------------------------------------ mirror

class MirrorColumnType extends ColumnTypeDefinition {
  const MirrorColumnType() : super('mirror');

  @override
  IconData get pickerIcon => Icons.flip_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeMirror;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeMirror;
  @override
  double get defaultWidth => 170;
  @override
  bool get allowedOnSubitems => false;

  @override
  Widget? chip(CellChipRequest r) => mirrorChip(r.context, r.value, r.members);

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) {
    final cell = cellOf(item, column.id);
    if (cell == null) return null;
    if (column.settings['resultKind'] == 'number') return asNum(cell['number']);
    final display = '${cell['display'] ?? ''}';
    return display.isEmpty ? null : display.toLowerCase();
  }

  /// Mirrored numbers sum their `number`.
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final values = [
      for (final i in items)
        if (cellOf(i, column.id)?['kind'] == 'number') ?asNum(cellOf(i, column.id)?['number']),
    ];
    if (values.isEmpty) return null;
    final sum = values.fold<num>(0, (s, v) => s + v);
    return NumberSummary(value: sum, mode: 'sum', formatted: _number(sum, locale));
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintMirror(l10n.term.group.one, l10n.term.group.oneCap);

  @override
  bool get hasSettingsSheet => true;
  @override
  Future<Map<String, dynamic>?> editSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
      editMirrorSettings(context, column, board);
}

// ----------------------------------------------------------------- formula

class FormulaColumnType extends ColumnTypeDefinition {
  const FormulaColumnType() : super('formula');

  @override
  IconData get pickerIcon => Icons.functions_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeFormula;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeFormula;
  @override
  double get defaultWidth => 150;

  @override
  Widget? chip(CellChipRequest r) => formulaChip(r.context, r.value);

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) {
    final cell = cellOf(item, column.id);
    if (cell == null || cell['type'] == 'error') return null;
    if (column.settings['resultType'] == 'number') return asNum(cell['value']);
    final display = '${cell['display'] ?? cell['value'] ?? ''}';
    return display.isEmpty ? null : display.toLowerCase();
  }

  /// Number results sum like a number column.
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final values = [
      for (final i in items)
        if (cellOf(i, column.id)?['type'] == 'number') ?asNum(cellOf(i, column.id)?['value']),
    ];
    if (values.isEmpty) return null;
    final sum = values.fold<num>(0, (s, v) => s + v);
    return NumberSummary(value: sum, mode: 'sum', formatted: _number(sum, locale));
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintFormula(l10n.term.group.one, l10n.term.group.oneCap);

  @override
  bool get hasSettingsSheet => true;
  @override
  Future<Map<String, dynamic>?> editSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
      showFormulaEditor(context, boardId: board.id, column: column, columns: board.columns);
}

// ---------------------------------------------------------------- progress

class ProgressColumnType extends ColumnTypeDefinition {
  const ProgressColumnType() : super('progress');

  @override
  IconData get pickerIcon => Icons.linear_scale_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeProgress;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeProgress;
  @override
  double get defaultWidth => 150;

  @override
  Widget? chip(CellChipRequest r) => progressChip(r.context, r.value);

  @override
  FieldKind get fieldKind => FieldKind.number;
  @override
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) => asNum(cell?['percent']);
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);

  /// Average percent.
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final values = [for (final i in items) ?asNum(cellOf(i, column.id)?['percent'])];
    if (values.isEmpty) return null;
    final avg = values.fold<num>(0, (s, v) => s + v) / values.length;
    final formatted = (NumberFormat.decimalPattern(locale)..maximumFractionDigits = 1).format(avg);
    return NumberSummary(value: avg, mode: 'avg', formatted: '$formatted%');
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintProgress(l10n.term.group.one, l10n.term.group.oneCap);

  @override
  bool get hasSettingsSheet => true;
  @override
  Future<Map<String, dynamic>?> editSettings(BuildContext context, BoardColumn column, BoardDetail board) =>
      editProgressSettings(context, column, board);
}

// ----------------------------------------------------------- time tracking

class TimeTrackingColumnType extends ColumnTypeDefinition {
  const TimeTrackingColumnType() : super('time_tracking');

  @override
  IconData get pickerIcon => Icons.timer_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeTimeTracking;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeTimeTracking;
  @override
  double get defaultWidth => 130;

  @override
  Widget? chip(CellChipRequest r) {
    final value = TimeTrackingValue.fromCell(r.value);
    if (r.value == null || (value.totalSeconds == 0 && !value.isRunning && value.entryCount == 0)) return null;
    return TimeTrackingChip(value: value);
  }

  /// Opens the timer sheet; its actions write through the time entry endpoints.
  @override
  Future<CellEditResult> edit(CellEditRequest r) async {
    final changed = await showTimeTrackingSheet(r.context, itemId: r.item.id, column: r.column, cell: r.current, meUserId: r.meUserId);
    return (changed: false, value: null, refresh: changed);
  }

  @override
  FieldKind get fieldKind => FieldKind.number;
  @override
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) => asNum(cell?['totalSeconds']);
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) => numberOf(item, column, ctx);

  /// Total of `totalSeconds`, as `H:MM:SS`.
  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final values = [for (final i in items) ?asNum(cellOf(i, column.id)?['totalSeconds'])];
    if (values.isEmpty) return null;
    final sum = values.fold<num>(0, (s, v) => s + v);
    return NumberSummary(value: sum, mode: 'sum', formatted: formatDuration(sum.toInt()));
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintTimeTracking(l10n.term.group.one, l10n.term.group.oneCap);
}
