/// User-list columns: `people` (assignees) and `vote` (who voted).
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show ColumnSummary, FieldKind, PeopleSummary, ViewContext;
import 'column_type_definition.dart';

class PeopleColumnType extends ColumnTypeDefinition {
  const PeopleColumnType() : super('people');

  @override
  IconData get pickerIcon => Icons.person_outline_rounded;
  @override
  String label(AppLocalizations l10n) => l10n.colTypePeople;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypePeople;
  @override
  double get defaultWidth => 120;
  @override
  Widget? chip(CellChipRequest r) => peopleCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editPeopleCell(r);
  @override
  FieldKind get fieldKind => FieldKind.people;
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) =>
      peopleSortKey(item, column, ctx);

  @override
  ColumnSummary? summarize(BoardColumn column, List<BoardItem> items, {String? locale}) {
    final distinct = {for (final i in items) ...cellUserIds(i, column)};
    return distinct.isEmpty ? null : PeopleSummary(distinct: distinct.length);
  }

  @override
  bool get hasFooterSummaryToggle => true;
  @override
  String footerHint(AppLocalizations l10n) => l10n.colSettingsFooterHintPeople;
}

class VoteColumnType extends ColumnTypeDefinition {
  const VoteColumnType() : super('vote');

  @override
  IconData get pickerIcon => Icons.thumb_up_alt_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeVote;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeVote;
  @override
  double get defaultWidth => 120;
  @override
  Widget? chip(CellChipRequest r) => voteCellChip(r);
  @override
  Future<CellEditResult> edit(CellEditRequest r) => editVoteCell(r);
  @override
  FieldKind get fieldKind => FieldKind.people;
  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) =>
      peopleSortKey(item, column, ctx);
}
