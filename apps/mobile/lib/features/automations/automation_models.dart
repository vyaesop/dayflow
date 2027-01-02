import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../board/view_engine.dart' show FilterGroup;

// ------------------------------------------------------------- vocabulary

/// Every trigger the engine supports, in picker order (docs/api/automations.md).
const automationTriggerTypes = [
  'item_created',
  'subitem_created',
  'status_changed',
  'column_changed',
  'person_assigned',
  'item_moved_to_group',
  'update_posted',
  'date_arrives',
  'recurring',
  'file_version_added',
  'item_archived',
  'approval_approved',
  'approval_rejected',
  'approval_step_reached',
];

/// Every action, in picker order.
const automationActionTypes = [
  'notify',
  'set_column',
  'clear_column',
  'assign_creator',
  'move_to_group',
  'move_to_board',
  'duplicate_item',
  'create_item',
  'create_subitem',
  'archive_item',
  'delete_item',
  'create_update',
  'submit_for_approval',
];

/// Triggers without an item: actions need a `create_item` first; no conditions.
const itemlessTriggers = {'recurring'};

/// Clock-driven triggers: there is no "person who triggered".
const scheduledTriggers = {'recurring', 'date_arrives'};

/// Actions after which the item has left the board.
const terminalActions = {'move_to_board', 'archive_item', 'delete_item'};

/// Actions that act on "the item".
const itemActions = {
  'set_column',
  'clear_column',
  'assign_creator',
  'move_to_group',
  'move_to_board',
  'duplicate_item',
  'create_subitem',
  'archive_item',
  'delete_item',
  'create_update',
  'submit_for_approval',
};

/// What may follow an `item_archived` trigger.
const archivedItemActions = {'notify', 'create_item', 'delete_item'};

const maxAutomationActions = 10;
const maxAutomationConditions = 20;
const maxTemplateLength = 2000;

DateTime? _date(Object? raw) => raw is String ? DateTime.tryParse(raw)?.toLocal() : null;

Map<String, dynamic> _map(Object? raw) => raw is Map<String, dynamic> ? raw : <String, dynamic>{};

// ------------------------------------------------------------------ rules

class AutomationRule {
  const AutomationRule({
    required this.id,
    required this.boardId,
    required this.name,
    required this.trigger,
    required this.conditions,
    required this.actions,
    this.timezone = 'UTC',
    this.recipeKey,
    this.enabled = true,
    this.disabledReason,
    this.disabledMessage,
    this.createdByName,
    this.lastRunAt,
    this.lastRunStatus,
    this.runCount = 0,
    this.successCount = 0,
    this.failureCount = 0,
    this.nextRunAt,
  });

  final String id;
  final String boardId;
  final String name;

  /// `{type, config}`.
  final Map<String, dynamic> trigger;
  final FilterGroup? conditions;
  final List<Map<String, dynamic>> actions;
  final String timezone;
  final String? recipeKey;
  final bool enabled;

  /// `creator_lost_access` / `invalid_config` when the system switched it off.
  final String? disabledReason;
  final String? disabledMessage;
  final String? createdByName;
  final DateTime? lastRunAt;
  final String? lastRunStatus;
  final int runCount;
  final int successCount;
  final int failureCount;
  final DateTime? nextRunAt;

  String get triggerType => trigger['type'] as String? ?? '';
  Map<String, dynamic> get triggerConfig => _map(trigger['config']);

  factory AutomationRule.fromJson(Map<String, dynamic> json) {
    final conditions = json['conditions'];
    return AutomationRule(
      id: json['id'] as String,
      boardId: json['boardId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      trigger: _map(json['trigger']),
      conditions: conditions is Map<String, dynamic> ? FilterGroup.fromJson(conditions) : null,
      actions: [for (final a in (json['actions'] as List<dynamic>? ?? const [])) if (a is Map<String, dynamic>) a],
      timezone: json['timezone'] as String? ?? 'UTC',
      recipeKey: json['recipeKey'] as String?,
      enabled: json['enabled'] != false,
      disabledReason: json['disabledReason'] as String?,
      disabledMessage: json['disabledMessage'] as String?,
      createdByName: _map(json['createdBy'])['fullName'] as String?,
      lastRunAt: _date(json['lastRunAt']),
      lastRunStatus: json['lastRunStatus'] as String?,
      runCount: (json['runCount'] as num?)?.toInt() ?? 0,
      successCount: (json['successCount'] as num?)?.toInt() ?? 0,
      failureCount: (json['failureCount'] as num?)?.toInt() ?? 0,
      nextRunAt: _date(json['nextRunAt']),
    );
  }
}

/// The editable form of a rule (builder state). [toJson] is the create /
/// update body.
class RuleDraft {
  RuleDraft({
    this.name = '',
    this.triggerType = 'status_changed',
    Map<String, dynamic>? triggerConfig,
    this.conditions = const FilterGroup(),
    List<Map<String, dynamic>>? actions,
    this.timezone = 'UTC',
    this.enabled = true,
  })  : triggerConfig = triggerConfig ?? <String, dynamic>{},
        actions = actions ?? <Map<String, dynamic>>[];

  String name;
  String triggerType;
  Map<String, dynamic> triggerConfig;
  FilterGroup conditions;
  List<Map<String, dynamic>> actions;
  String timezone;
  bool enabled;

  factory RuleDraft.fromRule(AutomationRule rule) => RuleDraft(
        name: rule.name,
        triggerType: rule.triggerType,
        triggerConfig: {...rule.triggerConfig},
        conditions: rule.conditions ?? const FilterGroup(),
        actions: [for (final a in rule.actions) _deepCopy(a)],
        timezone: rule.timezone,
        enabled: rule.enabled,
      );

  Map<String, dynamic> get trigger => {'type': triggerType, 'config': triggerConfig};

  Map<String, dynamic> toJson({bool includeName = true}) => {
        if (includeName && name.trim().isNotEmpty) 'name': name.trim(),
        'trigger': trigger,
        'conditions': itemlessTriggers.contains(triggerType) || conditions.isEmpty ? null : conditions.toJson(),
        'actions': actions,
        'timezone': timezone,
        'enabled': enabled,
      };
}

Map<String, dynamic> _deepCopy(Map<String, dynamic> source) => {
      for (final e in source.entries)
        e.key: switch (e.value) {
          final Map<String, dynamic> m => _deepCopy(m),
          final List<dynamic> l => [...l],
          final v => v,
        },
    };

// ------------------------------------------------------------------- runs

class AutomationRun {
  const AutomationRun({
    required this.id,
    required this.automationId,
    required this.status,
    this.reason,
    this.error,
    this.itemId,
    this.actions = const [],
    this.startedAt,
    this.finishedAt,
  });

  final String id;
  final String automationId;

  /// `running` · `succeeded` · `failed` · `skipped` · `stopped`.
  final String status;
  final String? reason;
  final String? error;
  final String? itemId;
  final List<Map<String, dynamic>> actions;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  factory AutomationRun.fromJson(Map<String, dynamic> json) => AutomationRun(
        id: json['id'] as String,
        automationId: json['automationId'] as String? ?? '',
        status: json['status'] as String? ?? 'running',
        reason: json['reason'] as String?,
        error: json['error'] as String?,
        itemId: json['itemId'] as String?,
        actions: [for (final a in (json['actions'] as List<dynamic>? ?? const [])) if (a is Map<String, dynamic>) a],
        startedAt: _date(json['startedAt']),
        finishedAt: _date(json['finishedAt']),
      );
}

// ---------------------------------------------------------------- recipes

class RecipeField {
  const RecipeField({
    required this.key,
    required this.type,
    this.columnTypes = const [],
    this.dependsOn,
    this.placeholder = '',
    this.optional = false,
    this.defaultValue,
  });

  final String key;

  /// `column` `status_label` `group` `board_group` `users` `text` `days`
  /// `time` `frequency` `weekdays` `day_of_month`.
  final String type;
  final List<String> columnTypes;
  final String? dependsOn;
  final String placeholder;
  final bool optional;
  final Object? defaultValue;

  factory RecipeField.fromJson(Map<String, dynamic> json) => RecipeField(
        key: json['key'] as String,
        type: json['type'] as String? ?? 'text',
        columnTypes: [for (final t in (json['columnTypes'] as List<dynamic>? ?? const [])) '$t'],
        dependsOn: json['dependsOn'] as String?,
        placeholder: json['placeholder'] as String? ?? '',
        optional: json['optional'] == true,
        defaultValue: json['default'],
      );
}

class Recipe {
  const Recipe({required this.key, required this.category, required this.sentence, required this.fields});

  final String key;
  final String category;

  /// English template, e.g. `When {status} changes to {label}, notify {people}`.
  final String sentence;
  final List<RecipeField> fields;

  RecipeField? field(String key) => fields.where((f) => f.key == key).firstOrNull;

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
        key: json['key'] as String,
        category: json['category'] as String? ?? 'items',
        sentence: json['sentence'] as String? ?? '',
        fields: [
          for (final f in (json['fields'] as List<dynamic>? ?? const []))
            if (f is Map<String, dynamic>) RecipeField.fromJson(f),
        ],
      );
}

// ---------------------------------------------------------------- dry run

class DryRunResult {
  const DryRunResult({
    required this.itemId,
    required this.conditionsMet,
    this.conditions = const [],
    this.actions = const [],
    this.fireAt,
    this.warnings = const [],
  });

  final String? itemId;
  final bool conditionsMet;

  /// `{id, field, operator, matched}`.
  final List<Map<String, dynamic>> conditions;

  /// `{index, type, summary, preview}`.
  final List<Map<String, dynamic>> actions;
  final DateTime? fireAt;
  final List<String> warnings;

  factory DryRunResult.fromJson(Map<String, dynamic> json) => DryRunResult(
        itemId: json['itemId'] as String?,
        conditionsMet: json['conditionsMet'] != false,
        conditions: [for (final c in (json['conditions'] as List<dynamic>? ?? const [])) if (c is Map<String, dynamic>) c],
        actions: [for (final a in (json['actions'] as List<dynamic>? ?? const [])) if (a is Map<String, dynamic>) a],
        fireAt: _date(json['fireAt']),
        warnings: [for (final w in (json['warnings'] as List<dynamic>? ?? const [])) '$w'],
      );
}

// ------------------------------------------------------------- repository

class AutomationRepository {
  AutomationRepository(this._api);

  final ApiClient _api;

  Future<List<Recipe>> recipes() async =>
      [for (final r in await _api.getList('/automations/recipes')) Recipe.fromJson(r as Map<String, dynamic>)];

  Future<List<AutomationRule>> list(String boardId) async => [
        for (final r in await _api.getList('/boards/$boardId/automations')) AutomationRule.fromJson(r as Map<String, dynamic>),
      ];

  Future<AutomationRule> create(String boardId, Map<String, dynamic> body) async =>
      AutomationRule.fromJson(await _api.post('/boards/$boardId/automations', body: body));

  Future<AutomationRule> createFromRecipe(String boardId, String key, Map<String, dynamic> params) =>
      create(boardId, {'recipe': {'key': key, 'params': params}});

  Future<AutomationRule> update(String ruleId, Map<String, dynamic> body) async =>
      AutomationRule.fromJson(await _api.patch('/automations/$ruleId', body: body));

  Future<AutomationRule> setEnabled(String ruleId, bool enabled) async =>
      AutomationRule.fromJson(await _api.post('/automations/$ruleId/${enabled ? 'enable' : 'disable'}'));

  Future<void> delete(String ruleId) => _api.delete('/automations/$ruleId');

  Future<List<AutomationRun>> runs(String ruleId, {DateTime? before}) async => [
        for (final r in await _api.getList('/automations/$ruleId/runs', query: {
          'limit': 50,
          if (before != null) 'before': before.toUtc().toIso8601String(),
        }))
          AutomationRun.fromJson(r as Map<String, dynamic>),
      ];

  Future<List<AutomationRun>> boardRuns(String boardId, {DateTime? before}) async => [
        for (final r in await _api.getList('/boards/$boardId/automation-runs', query: {
          'limit': 50,
          if (before != null) 'before': before.toUtc().toIso8601String(),
        }))
          AutomationRun.fromJson(r as Map<String, dynamic>),
      ];

  /// Dry-runs an unsaved rule (the builder's draft).
  Future<DryRunResult> testDraft(String boardId, Map<String, dynamic> rule, String itemId) async =>
      DryRunResult.fromJson(await _api.post('/boards/$boardId/automations/test', body: {'rule': rule, 'itemId': itemId}));

  /// Dry-runs a saved rule.
  Future<DryRunResult> testSaved(String ruleId, String itemId) async =>
      DryRunResult.fromJson(await _api.post('/automations/$ruleId/test', body: {'itemId': itemId}));
}

final automationRepositoryProvider = Provider<AutomationRepository>((ref) => AutomationRepository(ApiClient.instance));

final boardAutomationsProvider = FutureProvider.autoDispose.family<List<AutomationRule>, String>(
  (ref, boardId) => ref.watch(automationRepositoryProvider).list(boardId),
);

final automationRecipesProvider = FutureProvider.autoDispose<List<Recipe>>(
  (ref) => ref.watch(automationRepositoryProvider).recipes(),
);

/// Run log of one rule (`rule:<id>`) or of the whole board (`board:<id>`).
final automationRunsProvider = FutureProvider.autoDispose.family<List<AutomationRun>, String>((ref, key) {
  final repo = ref.watch(automationRepositoryProvider);
  final id = key.substring(key.indexOf(':') + 1);
  return key.startsWith('rule:') ? repo.runs(id) : repo.boardRuns(id);
});
