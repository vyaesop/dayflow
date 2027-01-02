import 'package:flutter/painting.dart';

import '../../core/models/models.dart';
import '../../l10n/l10n.dart';

// Localized activity sentences. `ActivityEntry.description` and
// `.boardDescription` in the model are English-only fragments meant to follow
// the actor's name; these build whole sentences (actor included) so
// translators can put the actor wherever their grammar wants it.

/// Item-scoped wording ("Alex renamed it to "Final""), as in the item panel.
String activityDescription(AppLocalizations l10n, ActivityEntry entry, String actor) {
  final payload = entry.payload;
  String p(String key) => '${payload[key] ?? ''}';
  return switch (entry.event) {
    'item_created' =>
      payload['parentItemId'] != null ? l10n.activitySubitemAdded(actor, l10n.term.subitem.one, l10n.term.subitem.oneCap) : l10n.activityItemCreated(actor, l10n.term.item.one, l10n.term.item.oneCap),
    'item_renamed' => l10n.activityItemRenamedTo(actor, p('to')),
    'item_moved' => l10n.activityItemMoved(actor, l10n.term.group.one, l10n.term.group.oneCap),
    'item_moved_to_board' => l10n.activityItemMovedToBoard(actor, l10n.term.board.one, l10n.term.board.oneCap),
    'item_duplicated' => l10n.activityItemDuplicated(actor, l10n.term.item.one, l10n.term.item.oneCap),
    'item_archived' => l10n.activityItemArchived(actor),
    'item_trashed' => l10n.activityItemTrashed(actor),
    'item_restored' => l10n.activityItemRestored(actor),
    'column_value_changed' => entry.columnTitle != null
        ? l10n.activityColumnValueChanged(actor, entry.columnTitle!)
        : l10n.activityValueChanged(actor),
    'board_created' => l10n.activityBoardCreated(actor, l10n.term.board.one, l10n.term.board.oneCap),
    'board_renamed' => l10n.activityBoardRenamed(actor, p('to'), l10n.term.board.one, l10n.term.board.oneCap),
    'board_archived' => l10n.activityBoardArchived(actor, l10n.term.board.one, l10n.term.board.oneCap),
    'board_trashed' => l10n.activityBoardTrashed(actor, l10n.term.board.one, l10n.term.board.oneCap),
    'board_restored' => l10n.activityBoardRestored(actor, l10n.term.board.one, l10n.term.board.oneCap),
    'group_created' => l10n.activityGroupCreated(actor, l10n.term.group.one, l10n.term.group.oneCap),
    'group_renamed' => l10n.activityGroupRenamed(actor, p('to'), l10n.term.group.one, l10n.term.group.oneCap),
    'group_deleted' => l10n.activityGroupDeleted(actor, l10n.term.group.one, l10n.term.group.oneCap),
    'column_created' => l10n.activityColumnCreated(actor, p('title')),
    'column_renamed' => l10n.activityColumnRenamed(actor, p('to')),
    'column_moved' => l10n.activityColumnMoved(actor),
    'column_deleted' => l10n.activityColumnDeleted(actor, p('title')),
    'member_added' => l10n.activityMemberAdded(actor),
    'member_removed' => l10n.activityMemberRemoved(actor),
    'activity_undone' => l10n.activityUndone(actor),
    'file_version_added' => l10n.activityFileVersionAdded(actor, _int(payload['versionNumber']), p('fileName')),
    'file_version_restored' => l10n.activityFileVersionRestored(
        actor, _int(payload['restoredFromVersionNumber']), _int(payload['versionNumber']), p('fileName')),
    'approval_action' => approvalActivityText(l10n, entry.payload, actor),
    _ => l10n.activityOther(actor, entry.event.replaceAll('_', ' ')),
  };
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

/// Board-feed wording: names the item when there is one ("Alex archived "Spec"").
String activityBoardDescription(AppLocalizations l10n, ActivityEntry entry, String actor) {
  final item = entry.itemName;
  final payload = entry.payload;
  switch (entry.event) {
    case 'item_renamed':
      return l10n.activityFeedItemRenamed(actor, '${payload['from'] ?? ''}', '${payload['to'] ?? ''}');
    case 'item_duplicated':
      return l10n.activityFeedItemDuplicated(actor, '${payload['name'] ?? ''}');
  }
  if (item == null) return activityDescription(l10n, entry, actor);
  return switch (entry.event) {
    'item_created' => payload['parentItemId'] != null
        ? l10n.activityFeedSubitemAdded(actor, item, l10n.term.subitem.one, l10n.term.subitem.oneCap)
        : l10n.activityFeedItemCreated(actor, item),
    'item_moved' => l10n.activityFeedItemMoved(actor, item, l10n.term.group.one, l10n.term.group.oneCap),
    'item_archived' => l10n.activityFeedItemArchived(actor, item),
    'item_trashed' => l10n.activityFeedItemTrashed(actor, item),
    'item_restored' => l10n.activityFeedItemRestored(actor, item),
    'column_value_changed' => entry.columnTitle != null
        ? l10n.activityFeedColumnValueChanged(actor, entry.columnTitle!, item)
        : l10n.activityFeedValueChanged(actor, item),
    _ => activityDescription(l10n, entry, actor),
  };
}

/// Splits a sentence built by [sentence] around the actor's name so the name
/// can be styled (bold) wherever the translation puts it.
List<InlineSpan> activityActorSpans(
  String Function(String actor) sentence,
  String actor, {
  TextStyle? actorStyle,
  TextStyle? style,
}) {
  const mark = '\u0001';
  final parts = sentence(mark).split(mark);
  return [
    for (var i = 0; i < parts.length; i++) ...[
      if (i > 0) TextSpan(text: actor, style: actorStyle),
      if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: style),
    ],
  ];
}

/// "Ann approved Sign-off" — an approval column action (`approval_action`).
String approvalActivityText(AppLocalizations l10n, Map<String, dynamic> payload, String actor) {
  final column = '${payload['columnTitle'] ?? ''}';
  return switch (payload['action']) {
    'resubmit' => l10n.activityApprovalResubmit(actor, column),
    'approve' => l10n.activityApprovalApprove(actor, column),
    'reject' => l10n.activityApprovalReject(actor, column),
    'withdraw' => l10n.activityApprovalWithdraw(actor, column),
    'reassign' => l10n.activityApprovalReassign(actor, column),
    _ => l10n.activityApprovalSubmit(actor, column),
  };
}
