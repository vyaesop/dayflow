import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../models/models.dart';
import 'api_exception.dart';

/// Machine-readable parts of an API error body (`{statusCode, code, message, path, …}`).
extension ApiExceptionDetails on ApiException {
  /// The error `code` (`workflow_condition_failed`, `feature_disabled`, …), when the server sent one.
  String? get code {
    final raw = data?['code'];
    return raw is String && raw.isNotEmpty ? raw : null;
  }

  /// The field a validation error points at (`trigger.toLabelId`, `actions.1.groupId`).
  String? get path {
    final raw = data?['path'];
    return raw is String && raw.isNotEmpty ? raw : null;
  }
}

/// Looks up column titles and status label names for messages that carry ids.
class ApiErrorNames {
  const ApiErrorNames({this.columns = const []});

  /// The board's columns (both scopes); empty = ids are not shown by name.
  final List<BoardColumn> columns;

  String? column(String id) => columns.where((c) => c.id == id).firstOrNull?.title;

  String? label(String? columnId, String labelId) {
    for (final column in columns) {
      if (columnId != null && column.id != columnId) continue;
      final hit = column.statusLabels.where((l) => l.id == labelId).firstOrNull;
      if (hit != null) return hit.label;
    }
    return null;
  }
}

/// Turns an API failure into a message in the user's language: known error
/// `code`s get a localized sentence (with column and label names when
/// [names] knows them); anything else falls back to the server's message.
String localizeApiError(AppLocalizations l10n, Object error, {ApiErrorNames names = const ApiErrorNames()}) {
  final e = ApiException.from(error);
  final data = e.data ?? const <String, dynamic>{};
  final code = e.code;
  if (code == null) {
    // A bare 409 from an older server is still a version conflict.
    return e.isConflict && data['item'] is Map ? l10n.errStaleVersion : e.message;
  }

  String columnList(Object? ids) {
    final titles = [
      for (final id in (ids is List ? ids : const []))
        if (id != null) names.column('$id') ?? l10n.errUnknownColumn,
    ];
    return titles.isEmpty ? l10n.errUnknownColumn : titles.join(', ');
  }

  String labelName(Object? id) {
    if (id == null || id == '') return l10n.errNoStatus;
    final columnId = data['columnId'] as String?;
    return names.label(columnId, '$id') ?? '$id';
  }

  return switch (code) {
    'stale_version' => l10n.errStaleVersion,
    'file_locked' => l10n.errFileLocked,
    'feature_disabled' => l10n.errFeatureDisabled,
    'approval_locked' => l10n.errApprovalLocked(columnList([data['approvalColumnId']])),
    'approval_not_an_approver' => l10n.errApprovalNotApprover,
    'approval_self_approval' => l10n.errApprovalSelfApproval,
    'approval_forbidden' => l10n.errApprovalForbidden,
    'approval_invalid_state' => l10n.errApprovalInvalidState,
    'approval_not_configured' => l10n.errApprovalNotConfigured,
    'approval_no_approvers' => l10n.errApprovalNoApprovers,
    'approval_comment_required' => l10n.errApprovalCommentRequired,
    'workflow_transition_not_allowed' =>
      l10n.errWorkflowTransition(labelName(data['fromLabelId']), labelName(data['toLabelId'])),
    'workflow_condition_failed' => _conditionFailures(l10n, data['failures'], columnList),
    'item_type_required_columns' => l10n.errRequiredColumns(columnList(data['missingColumnIds'])),
    'account_read_only' => l10n.errAccountReadOnly,
    'board_viewer' => l10n.errBoardViewer(l10n.term.board.one, l10n.term.board.oneCap),
    'board_view_only' => l10n.errBoardViewOnly(l10n.term.board.one, l10n.term.board.oneCap),
    'board_structure_locked' => l10n.errBoardStructureLocked(l10n.term.group.many, l10n.term.group.manyCap),
    'board_assigned_rows_only' => l10n.errBoardAssignedRowsOnly,
    'board_owner_required' => l10n.errBoardOwnerRequired(l10n.term.board.one, l10n.term.board.oneCap),
    'column_edit_restricted' => l10n.errColumnEditRestricted,
    'column_view_restricted' => l10n.errColumnViewRestricted,
    'workspace_closed' => l10n.errWorkspaceClosed(l10n.term.workspace.one, l10n.term.workspace.oneCap),
    'workspace_owner_required' => l10n.errWorkspaceOwnerRequired(l10n.term.workspace.one, l10n.term.workspace.oneCap),
    'team_manager_required' => l10n.errTeamManagerRequired,
    'admin_required' || 'admin_only' => l10n.errAdminRequired,
    'automation_creator_lost_access' => l10n.errAutomationCreatorLostAccess(l10n.term.board.one, l10n.term.board.oneCap),
    'rate_limited' => l10n.errRateLimited,
    'link_cycle' => l10n.errLinkCycle,
    'link_max_depth' => l10n.errLinkMaxDepth((data['maxDepth'] as num?)?.toInt() ?? 5),
    'link_has_parent' => l10n.errLinkHasParent(l10n.term.item.one, l10n.term.item.oneCap),
    'link_duplicate' => l10n.errLinkDuplicate(l10n.term.item.many, l10n.term.item.manyCap),
    // Identity, security and platform settings (admin console, account security).
    'invalid_cidr' => l10n.admErrInvalidCidr(((data['invalid'] as List<dynamic>?) ?? const []).join(', ')),
    'ip_allowlist_excludes_you' => l10n.admErrExcludesYou('${data['yourIp'] ?? '?'}'),
    'oidc_discovery_failed' => l10n.admErrOidcDiscovery,
    'metadata_invalid' => l10n.admErrSamlMetadata,
    'no_verified_domain' => l10n.admErrNoVerifiedDomain,
    'txt_record_not_found' => l10n.admErrTxtNotFound,
    'domain_claimed' => l10n.admErrDomainClaimed,
    'last_verified_domain' => l10n.admErrLastVerifiedDomain,
    'challenge_failed' => l10n.admErrWebhookChallenge,
    'invalid_url' => l10n.admErrInvalidUrl,
    'invalid_code' => l10n.acctErrInvalidCode,
    '2fa_locked' => l10n.acctErr2faLocked,
    'invalid_password' => l10n.acctErrInvalidPassword,
    // Plans and documents.
    'plan_limit_seats' => l10n.billErrSeats((data['limit'] as num?)?.toInt() ?? 0),
    'plan_limit_boards' => l10n.billErrBoards((data['limit'] as num?)?.toInt() ?? 0, l10n.term.board.many),
    'trial_used' => l10n.billErrTrialUsed,
    'seats_fixed' => l10n.billErrSeatsFixed,
    'seats_too_few' => l10n.billErrSeatsTooFew,
    'invoice_expired' => l10n.billErrInvoiceExpired,
    'document_changed' => l10n.docErrChanged,
    _ => e.message,
  };
}

/// One sentence per failed workflow condition, joined.
String _conditionFailures(AppLocalizations l10n, Object? failures, String Function(Object? ids) columnList) {
  final parts = <String>[];
  for (final f in (failures is List ? failures : const [])) {
    if (f is! Map) continue;
    parts.add(workflowFailureText(l10n, f, columnList));
  }
  return parts.isEmpty ? l10n.errWorkflowConditionFailed : parts.join(' ');
}

/// A single workflow condition failure (`{kind, columnIds?}`) as a sentence.
String workflowFailureText(AppLocalizations l10n, Map<dynamic, dynamic> failure, String Function(Object? ids) columnList) {
  return switch (failure['kind']) {
    'only_assignees' => l10n.errWorkflowOnlyAssignees,
    'only_board_owners' => l10n.errWorkflowOnlyOwners(l10n.term.board.one, l10n.term.board.oneCap),
    'required_columns' => l10n.errRequiredColumns(columnList(failure['columnIds'])),
    'blocked' => l10n.errWorkflowBlocked,
    'approval_required' => l10n.errWorkflowApprovalRequired(columnList(failure['columnIds'])),
    _ => l10n.errWorkflowConditionFailed,
  };
}

extension ApiErrorContext on BuildContext {
  /// [localizeApiError] in this context's language. Pass the board's
  /// [columns] so workflow and approval messages can name them.
  String apiErrorText(Object error, {List<BoardColumn> columns = const []}) =>
      localizeApiError(l10n, error, names: ApiErrorNames(columns: columns));
}
