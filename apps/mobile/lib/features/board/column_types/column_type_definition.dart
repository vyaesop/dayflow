/// The contract every board column type implements on the client.
///
/// A column type (`status`, `number`, ...) is described by one
/// [ColumnTypeDefinition] subclass registered in `ColumnTypes`
/// (`column_type_registry.dart`). The board grid, item card/detail, cell
/// editors, filters, sorting and footer summaries look the definition up
/// instead of switching on `column.type`.
///
/// Every member has a default that reproduces how an unknown type behaved
/// before the registry existed, so a definition only overrides what it needs.
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../../item/item_repository.dart';
import '../cell_editors.dart' show CellEditResult, editUnsupportedCell;
import '../view_engine.dart' show ColumnSummary, DateRangeSummary, FieldKind, ViewContext, formatYmd;

/// What a cell renderer gets: the cell's raw value plus its surroundings.
class CellChipRequest {
  const CellChipRequest({
    required this.context,
    required this.column,
    required this.item,
    required this.value,
    required this.members,
    this.autoNumber,
  });

  final BuildContext context;
  final BoardColumn column;
  final BoardItem item;

  /// `item.values[column.id]` when it is a map, else null.
  final Map<String, dynamic>? value;
  final List<BoardMember> members;

  /// 1-based index of the item in the current board order (`auto_number`).
  final int? autoNumber;
}

/// What a cell editor gets. [current] is the cell's current raw value.
class CellEditRequest {
  const CellEditRequest({
    required this.context,
    required this.column,
    required this.item,
    required this.current,
    required this.members,
    this.meUserId,
    this.files,
    this.boardColumns = const [],
  });

  final BuildContext context;
  final BoardColumn column;
  final BoardItem item;
  final Map<String, dynamic>? current;
  final List<BoardMember> members;
  final String? meUserId;

  /// The board's other columns, when known — lets editors name them (the
  /// status picker explains "fill in Story points first").
  final List<BoardColumn> boardColumns;

  /// Needed by the Files editor; other editors ignore it.
  final ItemRepository? files;
}

/// What an item-card panel gets ([ColumnTypeDefinition.detailPanel]).
class CellDetailPanelRequest {
  const CellDetailPanelRequest({
    required this.context,
    required this.column,
    required this.itemId,
    required this.value,
    required this.members,
    required this.onChanged,
  });

  final BuildContext context;
  final BoardColumn column;
  final String itemId;
  final Map<String, dynamic>? value;
  final List<BoardMember> members;

  /// Call after the panel changed the item on the server (refetch).
  final VoidCallback onChanged;
}

abstract class ColumnTypeDefinition {
  const ColumnTypeDefinition(this.id);

  /// The wire id stored in `columns.type` (e.g. `long_text`).
  final String id;

  // ------------------------------------------------------------ catalog

  /// Icon in the "Add column" picker. Null keeps the type out of the picker
  /// (types the API knows but mobile cannot create yet).
  IconData? get pickerIcon => null;

  /// Read-only "Board info" type (listed in its own picker section).
  bool get boardInfo => false;

  /// False for item-level-only types (dependency, connect boards, mirror):
  /// the subitem column picker leaves them out.
  bool get allowedOnSubitems => true;

  /// Icon next to the column's name (column list, filter/sort fields).
  IconData get icon => pickerIcon ?? Icons.view_column_outlined;

  /// Display name ("Long text"). Strings live in `lib/l10n/app_*.arb`
  /// (`colType*` keys).
  String label(AppLocalizations l10n) => id.replaceAll('_', ' ');

  /// Lower-case name for use inside a sentence ("long text"); `boardColumnType*`
  /// keys.
  String sentenceLabel(AppLocalizations l10n) => id;

  // --------------------------------------------------------------- grid

  /// Grid width before the user resizes the column.
  double get defaultWidth => 160;

  /// Cell renderer: the value as a compact chip, or null when unset.
  Widget? chip(CellChipRequest r) => null;

  /// A full-width panel that replaces the cell row in the item card (e.g. an
  /// approval's steps and actions), or null for the ordinary row.
  Widget? detailPanel(CellDetailPanelRequest r) => null;

  /// Cell editor: opens the type's editor and returns the new value.
  Future<CellEditResult> edit(CellEditRequest r) => editUnsupportedCell(r);

  // ------------------------------------------------- filters and sorting

  /// Filter kind (which operators apply), or null when the type cannot be
  /// filtered.
  FieldKind? get fieldKind => null;

  /// Raw text of a text-kind cell.
  Object? textValue(Map<String, dynamic> cell) => cell['text'];

  /// The values a choice filter offers for this type (instead of the
  /// column's status labels / options), or null.
  List<({String id, String label, String? color})>? filterOptions(BoardColumn column, AppLocalizations l10n) => null;

  /// Choice ids that include people (an approval's awaited approvers): the
  /// dynamic `me` in a filter matches the viewer, as for People columns.
  bool get resolvesMe => false;

  /// Selected label/option ids of a choice-kind cell.
  List<String> choiceIds(Map<String, dynamic> cell) => asStringList(cell['optionIds']);

  /// `YYYY-MM-DD` of a date-kind cell in the local calendar, or null.
  String? dateValue(BoardItem item, Map<String, dynamic>? cell) {
    final date = cell?['date'];
    return date is String && date.isNotEmpty ? date : null;
  }

  /// Numeric value of a number-kind cell, or null.
  num? numberValue(BoardItem item, Map<String, dynamic>? cell, ViewContext ctx) => asNum(cell?['number']);

  /// Whether a files-kind cell (emptiness filters only) holds a value.
  bool hasValue(BoardItem item, BoardColumn column) => cellFileIds(item, column).isNotEmpty;

  /// Offered by the sort sheet.
  bool get sortable => true;

  /// Sort key, or null when the item has no value (sorts last).
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) =>
      textOf(item, column)?.toLowerCase();

  // Convenience wrappers over the hooks above.

  String? textOf(BoardItem item, BoardColumn column) {
    final cell = cellOf(item, column.id);
    if (cell == null) return null;
    final text = textValue(cell)?.toString();
    return text == null || text.isEmpty ? null : text;
  }

  List<String> choiceIdsOf(BoardItem item, BoardColumn column) {
    final cell = cellOf(item, column.id);
    return cell == null ? const [] : choiceIds(cell);
  }

  String? dateOf(BoardItem item, BoardColumn column) => dateValue(item, cellOf(item, column.id));

  num? numberOf(BoardItem item, BoardColumn column, ViewContext ctx) =>
      numberValue(item, cellOf(item, column.id), ctx);

  // ------------------------------------------------------------ summary

  /// Footer summary over [items], or null (no summary for the type / nothing
  /// to summarise). `settings.summary == 'none'` is handled by the caller.
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) => null;

  // ----------------------------------------------------- settings sheet

  /// The settings sheet offers a "Show footer summary" switch.
  bool get hasFooterSummaryToggle => false;

  /// Subtitle of that switch.
  String footerHint(AppLocalizations l10n) => '';

  /// The type has its own settings sheet ([editSettings]) instead of the
  /// generic one, shown when the column is created and from its settings.
  bool get hasSettingsSheet => false;

  /// Opens the type's settings sheet for [column] on [board] (a column with
  /// an empty id while it is being created). Returns the settings changes
  /// (null values remove keys) or null when cancelled.
  Future<Map<String, dynamic>?> editSettings(BuildContext context, BoardColumn column, BoardDetail board) async => null;
}

/// Definition used for a type no definition is registered for: every hook
/// keeps its default.
class FallbackColumnType extends ColumnTypeDefinition {
  const FallbackColumnType(super.id);
}

// -------------------------------------------------------------- helpers

/// The cell map of [item] for [columnId], or null.
Map<String, dynamic>? cellOf(BoardItem item, String columnId) {
  final raw = item.values[columnId];
  return raw is Map<String, dynamic> ? raw : null;
}

DateTime? asDateTime(Object? v) => v is DateTime ? v : (v is String ? DateTime.tryParse(v) : null);

num? asNum(Object? v) => v is num ? v : (v is String ? num.tryParse(v.trim()) : null);

List<String> asStringList(Object? v) {
  if (v is List) return [for (final e in v) if (e != null) e.toString()];
  if (v is String && v.isNotEmpty) return [v];
  return const [];
}

List<String> cellUserIds(BoardItem item, BoardColumn column) => asStringList(cellOf(item, column.id)?['userIds']);

bool cellChecked(BoardItem item, BoardColumn column) => cellOf(item, column.id)?['checked'] == true;

List<String> cellFileIds(BoardItem item, BoardColumn column) => asStringList(cellOf(item, column.id)?['fileIds']);

/// Local `YYYY-MM-DD` of a timestamp, or null.
String? localYmd(Object? at) {
  final parsed = asDateTime(at);
  return parsed == null ? null : formatYmd(parsed.toLocal());
}

/// Index of [id] in the column's `settings.options`, or null.
int? optionIndex(BoardColumn column, String? id) {
  if (id == null) return null;
  final options = (column.settings['options'] as List<dynamic>? ?? const []);
  final index = options.indexWhere((o) => o is Map && o['id'] == id);
  return index < 0 ? null : index;
}

/// People sort key: the first user's display name, lower-cased.
Comparable<Object>? peopleSortKey(BoardItem item, BoardColumn column, ViewContext ctx) {
  final id = cellUserIds(item, column).firstOrNull;
  return id == null ? null : (ctx.memberNames[id] ?? id).toLowerCase();
}

DateRangeSummary dateRangeSummary(String from, String to, String? locale) {
  String label(String ymd) {
    final parsed = DateTime.tryParse(ymd);
    return parsed == null ? ymd : formatCompactDay(parsed, locale: locale);
  }
  return DateRangeSummary(from: from, to: to, formatted: from == to ? label(from) : '${label(from)} – ${label(to)}');
}
