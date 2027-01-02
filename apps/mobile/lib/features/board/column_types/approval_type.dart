/// The `approval` column: a multi-step approval chain. The cell is never
/// written directly — tapping it opens the approval panel, whose actions go
/// through the approval endpoints.
library;

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../l10n/l10n.dart';
import '../../approvals/approvals.dart';
import '../cell_editors.dart';
import '../view_engine.dart' show FieldKind, ViewContext;
import 'column_type_definition.dart';

class ApprovalColumnType extends ColumnTypeDefinition {
  const ApprovalColumnType() : super('approval');

  @override
  IconData get pickerIcon => Icons.verified_outlined;
  @override
  String label(AppLocalizations l10n) => l10n.colTypeApproval;
  @override
  String sentenceLabel(AppLocalizations l10n) => l10n.boardColumnTypeApproval;
  @override
  double get defaultWidth => 190;

  @override
  Widget? chip(CellChipRequest r) => approvalCellChip(r.context, r.column, r.value);

  @override
  Widget? detailPanel(CellDetailPanelRequest r) => ApprovalPanel(
        key: ValueKey('approval-${r.itemId}-${r.column.id}-${r.value?['round']}-${r.value?['state']}-${r.value?['step']}'),
        itemId: r.itemId,
        column: r.column,
        initialCell: r.value,
        members: r.members,
        onChanged: r.onChanged,
      );

  /// Opens the approval panel; the server changed the cell when an action ran.
  @override
  Future<CellEditResult> edit(CellEditRequest r) async {
    final changed = await showApprovalSheet(r.context, itemId: r.item.id, column: r.column, cell: r.current, members: r.members);
    return (changed: false, value: null, refresh: changed);
  }

  /// Filters as a choice of state, `step:N` and the awaited approvers (`me` included).
  @override
  FieldKind get fieldKind => FieldKind.choice;
  @override
  bool get resolvesMe => true;
  @override
  List<String> choiceIds(Map<String, dynamic> cell) => ApprovalValue.fromCell(cell).filterIds;

  /// An empty cell is `not_started` (as on the API), never "empty".
  @override
  List<String> choiceIdsOf(BoardItem item, BoardColumn column) => ApprovalValue.fromCell(cellOf(item, column.id)).filterIds;

  /// States, "pending at step N", and "awaiting me".
  @override
  List<({String id, String label, String? color})> filterOptions(BoardColumn column, AppLocalizations l10n) => [
        (id: 'me', label: l10n.myWorkAwaitingApproval, color: 'amber'),
        for (final state in const ['not_started', 'pending', 'approved', 'rejected'])
          (id: state, label: approvalStateLabel(l10n, state), color: approvalColorToken(state)),
        for (final (i, step) in approvalStepsOf(column).indexed)
          (id: 'step:$i', label: '${l10n.approvalStatePending} · ${step.name}', color: 'amber'),
      ];

  @override
  Comparable<Object>? sortKey(BoardItem item, BoardColumn column, ViewContext ctx) =>
      ApprovalValue.fromCell(cellOf(item, column.id)).sortKey;
}
