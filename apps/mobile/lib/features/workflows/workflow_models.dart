import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';

/// "Any label" in a transition's `from` / `to`.
const workflowAny = '*';

List<String> _strings(Object? raw) => [for (final v in (raw is List ? raw : const [])) if (v is String) v];

/// Who may take a transition (docs/api/agile.md, "Status workflows").
class TransitionConditions {
  const TransitionConditions({
    this.onlyAssignees = false,
    this.assigneeColumnId,
    this.onlyBoardOwners = false,
    this.requiredColumnIds = const [],
    this.notBlocked = false,
    this.approvedColumnIds = const [],
  });

  final bool onlyAssignees;

  /// The People column that defines "assignees"; null = any People column.
  final String? assigneeColumnId;
  final bool onlyBoardOwners;
  final List<String> requiredColumnIds;
  final bool notBlocked;
  final List<String> approvedColumnIds;

  bool get isEmpty =>
      !onlyAssignees && !onlyBoardOwners && requiredColumnIds.isEmpty && !notBlocked && approvedColumnIds.isEmpty;

  int get count =>
      (onlyAssignees ? 1 : 0) +
      (onlyBoardOwners ? 1 : 0) +
      (requiredColumnIds.isEmpty ? 0 : 1) +
      (notBlocked ? 1 : 0) +
      (approvedColumnIds.isEmpty ? 0 : 1);

  factory TransitionConditions.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const TransitionConditions();
    return TransitionConditions(
      onlyAssignees: json['onlyAssignees'] == true,
      assigneeColumnId: json['assigneeColumnId'] as String?,
      onlyBoardOwners: json['onlyBoardOwners'] == true,
      requiredColumnIds: _strings(json['requiredColumnIds']),
      notBlocked: json['notBlocked'] == true,
      approvedColumnIds: _strings(json['approvedColumnIds']),
    );
  }

  Map<String, dynamic> toJson() => {
        if (onlyAssignees) 'onlyAssignees': true,
        if (onlyAssignees && assigneeColumnId != null) 'assigneeColumnId': assigneeColumnId,
        if (onlyBoardOwners) 'onlyBoardOwners': true,
        if (requiredColumnIds.isNotEmpty) 'requiredColumnIds': requiredColumnIds,
        if (notBlocked) 'notBlocked': true,
        if (approvedColumnIds.isNotEmpty) 'approvedColumnIds': approvedColumnIds,
      };

  TransitionConditions copyWith({
    bool? onlyAssignees,
    String? Function()? assigneeColumnId,
    bool? onlyBoardOwners,
    List<String>? requiredColumnIds,
    bool? notBlocked,
    List<String>? approvedColumnIds,
  }) =>
      TransitionConditions(
        onlyAssignees: onlyAssignees ?? this.onlyAssignees,
        assigneeColumnId: assigneeColumnId != null ? assigneeColumnId() : this.assigneeColumnId,
        onlyBoardOwners: onlyBoardOwners ?? this.onlyBoardOwners,
        requiredColumnIds: requiredColumnIds ?? this.requiredColumnIds,
        notBlocked: notBlocked ?? this.notBlocked,
        approvedColumnIds: approvedColumnIds ?? this.approvedColumnIds,
      );
}

/// `from` (a label id or [workflowAny]) → `to` (label ids, or `[*]`).
class WorkflowTransition {
  const WorkflowTransition({required this.from, required this.to, this.conditions = const TransitionConditions()});

  final String from;
  final List<String> to;
  final TransitionConditions conditions;

  bool get toAny => to.contains(workflowAny);

  bool allows(String toLabelId) => toAny || to.contains(toLabelId);

  factory WorkflowTransition.fromJson(Map<String, dynamic> json) => WorkflowTransition(
        from: json['from'] as String? ?? workflowAny,
        to: json['to'] is String ? [json['to'] as String] : _strings(json['to']),
        conditions: TransitionConditions.fromJson(json['conditions'] as Map<String, dynamic>?),
      );

  Map<String, dynamic> toJson() => {
        'from': from,
        'to': toAny ? const [workflowAny] : to,
        if (!conditions.isEmpty) 'conditions': conditions.toJson(),
      };

  WorkflowTransition copyWith({String? from, List<String>? to, TransitionConditions? conditions}) =>
      WorkflowTransition(from: from ?? this.from, to: to ?? this.to, conditions: conditions ?? this.conditions);
}

class StatusWorkflow {
  const StatusWorkflow({
    this.enabled = true,
    this.initialLabelIds = const [],
    this.doneLabelIds = const [],
    this.allowClear = false,
    this.transitions = const [],
  });

  final bool enabled;

  /// Labels open from "no status" (empty = any); new items start at the first.
  final List<String> initialLabelIds;
  final List<String> doneLabelIds;
  final bool allowClear;
  final List<WorkflowTransition> transitions;

  factory StatusWorkflow.fromJson(Map<String, dynamic> json) => StatusWorkflow(
        enabled: json['enabled'] != false,
        initialLabelIds: _strings(json['initialLabelIds']),
        doneLabelIds: _strings(json['doneLabelIds']),
        allowClear: json['allowClear'] == true,
        transitions: [
          for (final t in (json['transitions'] as List<dynamic>? ?? const []))
            if (t is Map<String, dynamic>) WorkflowTransition.fromJson(t),
        ],
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'initialLabelIds': initialLabelIds,
        'doneLabelIds': doneLabelIds,
        'allowClear': allowClear,
        'transitions': [for (final t in transitions) t.toJson()],
      };

  StatusWorkflow copyWith({
    bool? enabled,
    List<String>? initialLabelIds,
    List<String>? doneLabelIds,
    bool? allowClear,
    List<WorkflowTransition>? transitions,
  }) =>
      StatusWorkflow(
        enabled: enabled ?? this.enabled,
        initialLabelIds: initialLabelIds ?? this.initialLabelIds,
        doneLabelIds: doneLabelIds ?? this.doneLabelIds,
        allowClear: allowClear ?? this.allowClear,
        transitions: transitions ?? this.transitions,
      );

  /// Whether some rule from [from] (exactly, not via "any") reaches [to].
  bool hasDirect(String from, String to) => transitions.any((t) => t.from == from && t.allows(to));

  /// Turns the matrix cell [from] → [to] on or off. Turning on adds [to] to
  /// the first condition-free rule from [from] (or a new rule); turning off
  /// removes it from every rule from [from], expanding "any" into the other
  /// [labelIds] and dropping rules left with no targets.
  StatusWorkflow toggle(String from, String to, {required bool on, required List<String> labelIds}) {
    if (on) {
      if (hasDirect(from, to)) return this;
      final index = transitions.indexWhere((t) => t.from == from && t.conditions.isEmpty && !t.toAny);
      final next = [...transitions];
      if (index < 0) {
        next.add(WorkflowTransition(from: from, to: [to]));
      } else {
        next[index] = next[index].copyWith(to: [...next[index].to, to]);
      }
      return copyWith(transitions: next);
    }
    final next = <WorkflowTransition>[];
    for (final t in transitions) {
      if (t.from != from || !t.allows(to)) {
        next.add(t);
        continue;
      }
      final remaining = t.toAny ? labelIds.where((id) => id != to).toList() : t.to.where((id) => id != to).toList();
      if (remaining.isNotEmpty) next.add(t.copyWith(to: remaining));
    }
    return copyWith(transitions: next);
  }
}

/// `GET /items/:id/transitions` for one status column, as the caller.
class ItemTransitions {
  const ItemTransitions({
    required this.columnId,
    required this.hasWorkflow,
    required this.currentLabelId,
    required this.allowedLabelIds,
    required this.blocked,
    required this.canClear,
  });

  final String columnId;
  final bool hasWorkflow;
  final String? currentLabelId;
  final List<String> allowedLabelIds;

  /// Labels a rule reaches but whose conditions fail now → the failures.
  final Map<String, List<Map<String, dynamic>>> blocked;
  final bool canClear;

  factory ItemTransitions.fromJson(Map<String, dynamic> json) => ItemTransitions(
        columnId: json['columnId'] as String? ?? '',
        hasWorkflow: json['hasWorkflow'] == true,
        currentLabelId: json['currentLabelId'] as String?,
        allowedLabelIds: _strings(json['allowedLabelIds']),
        blocked: {
          for (final b in (json['blocked'] as List<dynamic>? ?? const []))
            if (b is Map<String, dynamic> && b['labelId'] is String)
              b['labelId'] as String: [
                for (final f in (b['failures'] as List<dynamic>? ?? const []))
                  if (f is Map<String, dynamic>) f,
              ],
        },
        canClear: json['canClear'] != false,
      );
}

/// Workflow endpoints (`/columns/:id/workflow`, `/items/:id/transitions`).
class WorkflowRepository {
  WorkflowRepository(this._api);

  final ApiClient _api;

  /// The column's workflow, or null when it has none.
  Future<StatusWorkflow?> fetch(String columnId) async {
    final json = await _api.get('/columns/$columnId/workflow');
    final raw = json['workflow'];
    return raw is Map<String, dynamic> ? StatusWorkflow.fromJson(raw) : null;
  }

  Future<StatusWorkflow> save(String columnId, StatusWorkflow workflow) async {
    final json = await _api.put('/columns/$columnId/workflow', body: workflow.toJson());
    final raw = json['workflow'];
    return raw is Map<String, dynamic> ? StatusWorkflow.fromJson(raw) : workflow;
  }

  Future<void> remove(String columnId) => _api.delete('/columns/$columnId/workflow');

  Future<ItemTransitions?> transitions(String itemId, String columnId) async {
    final json = await _api.get('/items/$itemId/transitions', query: {'columnId': columnId});
    final columns = json['columns'] as List<dynamic>? ?? const [];
    final hit = columns.whereType<Map<String, dynamic>>().where((c) => c['columnId'] == columnId).firstOrNull;
    return hit == null ? null : ItemTransitions.fromJson(hit);
  }
}

final workflowRepositoryProvider = Provider<WorkflowRepository>((ref) => WorkflowRepository(ApiClient.instance));

/// Loads the allowed next labels for a status cell. Set by `main.dart` to the
/// API; null (tests, previews) means "offer every label".
typedef ItemTransitionsLoader = Future<ItemTransitions?> Function(String itemId, String columnId);

ItemTransitionsLoader? itemTransitionsLoader;
