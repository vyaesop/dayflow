/// Client models of the agile API (`docs/api/agile.md`): board agile
/// settings, item types, sprints, the ranked backlog, releases and the report
/// series. Parsing is lenient (missing fields get defaults) so an older API
/// never crashes a screen.
library;

import 'package:flutter/material.dart';

double _d(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);
double? _dn(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
int _i(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
List<String> _ids(Object? v) => v is List ? [for (final e in v) if (e != null) e.toString()] : const [];
Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};
List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? [for (final e in v) if (e is Map<String, dynamic>) e] : const [];

/// Parses `YYYY-MM-DD` (or an ISO timestamp) to a local calendar day.
DateTime? parseDay(Object? v) {
  if (v is! String || v.isEmpty) return null;
  final parsed = DateTime.tryParse(v);
  if (parsed == null) return null;
  return v.length <= 10 ? DateTime(parsed.year, parsed.month, parsed.day) : parsed.toLocal();
}

/// `YYYY-MM-DD` of a calendar day.
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------- settings

/// Icons an item type may carry (the API stores a slug).
const itemTypeIcons = <String, IconData>{
  'epic': Icons.bolt_rounded,
  'story': Icons.bookmark_rounded,
  'task': Icons.check_box_rounded,
  'bug': Icons.bug_report_rounded,
  'subtask': Icons.subdirectory_arrow_right_rounded,
  'feature': Icons.star_rounded,
  'improvement': Icons.trending_up_rounded,
  'spike': Icons.science_rounded,
  'chore': Icons.build_rounded,
  'question': Icons.help_rounded,
};

/// Colour tokens an item type may use (the label palette).
const itemTypeColors = ['blue', 'purple', 'green', 'pink', 'amber', 'red', 'teal', 'indigo', 'grey'];

IconData itemTypeIcon(String? icon) => itemTypeIcons[icon] ?? Icons.check_box_rounded;

class ItemTypeDef {
  const ItemTypeDef({
    required this.id,
    required this.name,
    this.icon = 'task',
    this.color = 'grey',
    this.requiredColumnIds = const [],
  });

  final String id;
  final String name;
  final String icon;
  final String color;
  final List<String> requiredColumnIds;

  factory ItemTypeDef.fromJson(Map<String, dynamic> json) => ItemTypeDef(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        icon: json['icon'] as String? ?? 'task',
        color: json['color'] as String? ?? 'grey',
        requiredColumnIds: _ids(json['requiredColumnIds']),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'icon': icon, 'color': color, 'requiredColumnIds': requiredColumnIds};

  ItemTypeDef copyWith({String? name, String? icon, String? color, List<String>? requiredColumnIds}) => ItemTypeDef(
        id: id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        requiredColumnIds: requiredColumnIds ?? this.requiredColumnIds,
      );
}

/// A slug for a new item type id from its name ("User story" → `user-story`).
String itemTypeSlug(String name, Iterable<String> taken) {
  var base = name.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  if (base.isEmpty) base = 'type';
  if (base.length > 32) base = base.substring(0, 32);
  final used = taken.toSet();
  var id = base;
  for (var n = 2; used.contains(id); n++) {
    id = '$base-$n';
  }
  return id;
}

class AgileSettings {
  const AgileSettings({
    this.sprintsEnabled = false,
    this.sprintColumnId,
    this.estimateColumnId,
    this.itemTypeColumnId,
    this.statusColumnId,
    this.itemTypes = const [],
    this.defaultItemTypeId,
    this.reportStatusColumnId,
    this.doneLabelIds = const [],
  });

  final bool sprintsEnabled;
  final String? sprintColumnId;
  final String? estimateColumnId;
  final String? itemTypeColumnId;
  final String? statusColumnId;
  final List<ItemTypeDef> itemTypes;
  final String? defaultItemTypeId;
  final String? reportStatusColumnId;
  final List<String> doneLabelIds;

  ItemTypeDef? type(String? id) => id == null ? null : itemTypes.where((t) => t.id == id).firstOrNull;

  factory AgileSettings.fromJson(Map<String, dynamic> json) => AgileSettings(
        sprintsEnabled: json['sprintsEnabled'] == true,
        sprintColumnId: json['sprintColumnId'] as String?,
        estimateColumnId: json['estimateColumnId'] as String?,
        itemTypeColumnId: json['itemTypeColumnId'] as String?,
        statusColumnId: json['statusColumnId'] as String?,
        itemTypes: [for (final t in _maps(json['itemTypes'])) ItemTypeDef.fromJson(t)],
        defaultItemTypeId: json['defaultItemTypeId'] as String?,
        reportStatusColumnId: json['reportStatusColumnId'] as String?,
        doneLabelIds: _ids(json['doneLabelIds']),
      );
}

/// One top-level item as `/agile/items` and the backlog describe it.
class AgileItem {
  const AgileItem({
    required this.itemId,
    required this.name,
    this.serial = 0,
    this.groupId,
    this.rank,
    this.typeId,
    this.sprintId,
    this.estimate,
    this.statusLabelId,
    this.done = false,
    this.fixVersionIds = const [],
    this.missingRequiredColumnIds = const [],
  });

  final String itemId;
  final String name;
  final int serial;
  final String? groupId;
  final double? rank;
  final String? typeId;
  final String? sprintId;
  final double? estimate;
  final String? statusLabelId;
  final bool done;
  final List<String> fixVersionIds;

  /// Required cells of the item's type that are empty (grandfathered items).
  final List<String> missingRequiredColumnIds;

  bool get flagged => missingRequiredColumnIds.isNotEmpty;

  factory AgileItem.fromJson(Map<String, dynamic> json) => AgileItem(
        itemId: json['itemId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        serial: _i(json['serial']),
        groupId: json['groupId'] as String?,
        rank: _dn(json['rank']),
        typeId: json['typeId'] as String?,
        sprintId: json['sprintId'] as String?,
        estimate: _dn(json['estimate']),
        statusLabelId: json['statusLabelId'] as String?,
        done: json['done'] == true,
        fixVersionIds: _ids(json['fixVersionIds']),
        missingRequiredColumnIds: _ids(json['missingRequiredColumnIds']),
      );

  AgileItem withSprint(String? sprintId) => AgileItem(
        itemId: itemId,
        name: name,
        serial: serial,
        groupId: groupId,
        rank: rank,
        typeId: typeId,
        sprintId: sprintId,
        estimate: estimate,
        statusLabelId: statusLabelId,
        done: done,
        fixVersionIds: fixVersionIds,
        missingRequiredColumnIds: missingRequiredColumnIds,
      );
}

// ----------------------------------------------------------------- sprints

enum SprintState { planned, active, closed }

SprintState _state(Object? v) => switch (v) {
      'active' => SprintState.active,
      'closed' => SprintState.closed,
      _ => SprintState.planned,
    };

class Sprint {
  const Sprint({
    required this.id,
    required this.name,
    this.goal,
    this.state = SprintState.planned,
    this.startDate,
    this.endDate,
    this.completedAt,
    this.capacityPoints,
    this.itemCount = 0,
    this.points = 0,
    this.unestimatedCount = 0,
    this.doneCount = 0,
    this.donePoints = 0,
    this.items = const [],
  });

  final String id;
  final String name;
  final String? goal;
  final SprintState state;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? completedAt;
  final double? capacityPoints;
  final int itemCount;
  final double points;
  final int unestimatedCount;
  final int doneCount;
  final double donePoints;

  /// Ranked items (backlog payload only).
  final List<AgileItem> items;

  bool get isActive => state == SprintState.active;
  bool get isPlanned => state == SprintState.planned;
  bool get isClosed => state == SprintState.closed;

  double get overCapacityBy => capacityPoints != null && points > capacityPoints! ? points - capacityPoints! : 0;

  /// Days until the end date, from [today] (0 on the last day, negative when overdue).
  int? daysLeft(DateTime today) {
    final end = endDate;
    if (end == null) return null;
    final t = DateTime(today.year, today.month, today.day);
    return DateTime(end.year, end.month, end.day).difference(t).inDays;
  }

  factory Sprint.fromJson(Map<String, dynamic> json) {
    final items = [for (final i in _maps(json['items'])) AgileItem.fromJson(i)];
    final done = items.where((i) => i.done);
    return Sprint(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      goal: json['goal'] as String?,
      state: _state(json['state']),
      startDate: parseDay(json['startDate']),
      endDate: parseDay(json['endDate']),
      completedAt: parseDay(json['completedAt']),
      capacityPoints: _dn(json['capacityPoints']),
      itemCount: json.containsKey('itemCount') ? _i(json['itemCount']) : _i(json['count']),
      points: _d(json['points']),
      unestimatedCount: _i(json['unestimatedCount']),
      // The backlog payload has no done totals: derive them from its items.
      doneCount: json.containsKey('doneCount') ? _i(json['doneCount']) : done.length,
      donePoints:
          json.containsKey('donePoints') ? _d(json['donePoints']) : done.fold(0.0, (s, i) => s + (i.estimate ?? 0).clamp(0, double.infinity)),
      items: items,
    );
  }
}

class BacklogData {
  const BacklogData({
    this.sprintsEnabled = false,
    this.sprints = const [],
    this.backlog = const [],
    this.backlogPoints = 0,
    this.backlogUnestimated = 0,
  });

  final bool sprintsEnabled;

  /// Open sprints, the active one first.
  final List<Sprint> sprints;
  final List<AgileItem> backlog;
  final double backlogPoints;
  final int backlogUnestimated;

  Sprint? get activeSprint => sprints.where((s) => s.isActive).firstOrNull;

  factory BacklogData.fromJson(Map<String, dynamic> json) {
    final backlog = _map(json['backlog']);
    return BacklogData(
      sprintsEnabled: json['sprintsEnabled'] == true,
      sprints: [for (final s in _maps(json['sprints'])) Sprint.fromJson(s)],
      backlog: [for (final i in _maps(backlog['items'])) AgileItem.fromJson(i)],
      backlogPoints: _d(backlog['points']),
      backlogUnestimated: _i(backlog['unestimatedCount']),
    );
  }
}

// ---------------------------------------------------------------- releases

class Release {
  const Release({
    required this.id,
    required this.name,
    this.description,
    this.startDate,
    this.releaseDate,
    this.released = false,
    this.releasedAt,
    this.itemCount = 0,
    this.doneCount = 0,
  });

  final String id;
  final String name;
  final String? description;
  final DateTime? startDate;
  final DateTime? releaseDate;
  final bool released;
  final DateTime? releasedAt;
  final int itemCount;
  final int doneCount;

  double get progress => itemCount == 0 ? 0 : doneCount / itemCount;

  factory Release.fromJson(Map<String, dynamic> json) => Release(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        description: json['description'] as String?,
        startDate: parseDay(json['startDate']),
        releaseDate: parseDay(json['releaseDate']),
        released: json['released'] == true,
        releasedAt: parseDay(json['releasedAt']),
        itemCount: _i(json['itemCount']),
        doneCount: _i(json['doneCount']),
      );
}

class ReleaseNoteItem {
  const ReleaseNoteItem({required this.itemId, required this.name, this.serial = 0, this.statusLabel, this.statusColor, this.done = false});

  final String itemId;
  final String name;
  final int serial;
  final String? statusLabel;
  final String? statusColor;
  final bool done;

  factory ReleaseNoteItem.fromJson(Map<String, dynamic> json) {
    final status = json['status'] is Map<String, dynamic> ? json['status'] as Map<String, dynamic> : null;
    return ReleaseNoteItem(
      itemId: json['itemId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      serial: _i(json['serial']),
      statusLabel: status?['label'] as String?,
      statusColor: status?['color'] as String?,
      done: json['done'] == true,
    );
  }
}

class ReleaseNoteGroup {
  const ReleaseNoteGroup({this.typeId, required this.name, this.icon = 'task', this.color = 'grey', this.items = const []});

  /// Null for the untyped "Other" group.
  final String? typeId;
  final String name;
  final String icon;
  final String color;
  final List<ReleaseNoteItem> items;

  factory ReleaseNoteGroup.fromJson(Map<String, dynamic> json) => ReleaseNoteGroup(
        typeId: json['typeId'] as String?,
        name: json['name'] as String? ?? '',
        icon: json['icon'] as String? ?? 'task',
        color: json['color'] as String? ?? 'grey',
        items: [for (final i in _maps(json['items'])) ReleaseNoteItem.fromJson(i)],
      );
}

class ReleaseNotes {
  const ReleaseNotes({required this.release, this.totalItems = 0, this.doneItems = 0, this.groups = const [], this.markdown = ''});

  final Release release;
  final int totalItems;
  final int doneItems;
  final List<ReleaseNoteGroup> groups;
  final String markdown;

  factory ReleaseNotes.fromJson(Map<String, dynamic> json) {
    final totals = _map(json['totals']);
    return ReleaseNotes(
      release: Release.fromJson(_map(json['release'])),
      totalItems: _i(totals['items']),
      doneItems: _i(totals['done']),
      groups: [for (final g in _maps(json['groups'])) ReleaseNoteGroup.fromJson(g)],
      markdown: json['markdown'] as String? ?? '',
    );
  }

  /// Plain-text rendering ("Release 1.2\n\nStory\n- Login (#12)\n…").
  String plainText({String Function(ReleaseNoteGroup g)? groupName}) {
    final blocks = [
      release.name,
      for (final g in groups.where((g) => g.items.isNotEmpty))
        [groupName?.call(g) ?? g.name, for (final i in g.items) '- ${i.name} (#${i.serial})'].join('\n'),
    ];
    return '${blocks.join('\n\n')}\n';
  }
}

// ----------------------------------------------------------------- reports

class BurndownDay {
  const BurndownDay({required this.date, this.scope, this.completed, this.remaining, required this.ideal});

  final DateTime date;
  final double? scope;
  final double? completed;
  final double? remaining;
  final double ideal;
}

class ScopeChange {
  const ScopeChange({required this.at, required this.itemId, required this.kind, required this.delta});

  final DateTime at;
  final String itemId;

  /// `added` | `removed` | `estimate`.
  final String kind;
  final double delta;
}

class BurndownReport {
  const BurndownReport({
    this.unit = 'points',
    this.committed = 0,
    this.scopeAtEnd = 0,
    this.completedAtEnd = 0,
    this.remainingAtEnd = 0,
    this.added = 0,
    this.removed = 0,
    this.days = const [],
    this.scopeChanges = const [],
  });

  final String unit;
  final double committed;
  final double scopeAtEnd;
  final double completedAtEnd;
  final double remainingAtEnd;
  final double added;
  final double removed;
  final List<BurndownDay> days;
  final List<ScopeChange> scopeChanges;

  bool get isEmpty => days.isEmpty;

  factory BurndownReport.fromJson(Map<String, dynamic> json) => BurndownReport(
        unit: json['unit'] as String? ?? 'points',
        committed: _d(json['committed']),
        scopeAtEnd: _d(json['scopeAtEnd']),
        completedAtEnd: _d(json['completedAtEnd']),
        remainingAtEnd: _d(json['remainingAtEnd']),
        added: _d(json['added']),
        removed: _d(json['removed']),
        days: [
          for (final d in _maps(json['days']))
            if (parseDay(d['date']) case final date?)
              BurndownDay(date: date, scope: _dn(d['scope']), completed: _dn(d['completed']), remaining: _dn(d['remaining']), ideal: _d(d['ideal'])),
        ],
        scopeChanges: [
          for (final c in _maps(json['scopeChanges']))
            if (DateTime.tryParse(c['at'] as String? ?? '') case final at?)
              ScopeChange(at: at.toLocal(), itemId: c['itemId'] as String? ?? '', kind: c['kind'] as String? ?? 'added', delta: _d(c['delta'])),
        ],
      );
}

/// A fiscal period (EFY quarter / EC month, or the Gregorian equivalents).
class FiscalPeriod {
  const FiscalPeriod({required this.key, required this.label, this.monthKey, this.monthLabel});

  final String key;
  final String label;
  final String? monthKey;
  final String? monthLabel;

  static FiscalPeriod? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return FiscalPeriod(
      key: json['key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      monthKey: json['monthKey'] as String?,
      monthLabel: json['monthLabel'] as String?,
    );
  }
}

class VelocityEntry {
  const VelocityEntry({required this.sprintId, required this.name, this.committed = 0, this.completed = 0, this.completedAt, this.period});

  final String sprintId;
  final String name;
  final double committed;
  final double completed;
  final DateTime? completedAt;

  /// Ethiopian-calendar organisations: the fiscal period of the completion day.
  final FiscalPeriod? period;
}

class VelocityReport {
  const VelocityReport({this.unit = 'points', this.sprints = const [], this.averageCompleted = 0, this.averageCommitted = 0});

  final String unit;
  final List<VelocityEntry> sprints;
  final double averageCompleted;
  final double averageCommitted;

  bool get isEmpty => sprints.isEmpty;

  factory VelocityReport.fromJson(Map<String, dynamic> json) => VelocityReport(
        unit: json['unit'] as String? ?? 'points',
        averageCompleted: _d(json['averageCompleted']),
        averageCommitted: _d(json['averageCommitted']),
        sprints: [
          for (final s in _maps(json['sprints']))
            VelocityEntry(
              sprintId: s['sprintId'] as String? ?? '',
              name: s['name'] as String? ?? '',
              committed: _d(s['committed']),
              completed: _d(s['completed']),
              completedAt: parseDay(s['completedAt']),
              period: FiscalPeriod.fromJson(s['period']),
            ),
        ],
      );
}

class FlowLabel {
  const FlowLabel({required this.id, required this.label, required this.color});

  final String id;
  final String label;
  final String color;
}

class CumulativeFlowReport {
  const CumulativeFlowReport({this.labels = const [], this.days = const []});

  /// Status labels in column order, then `none` (no status).
  final List<FlowLabel> labels;
  final List<({DateTime date, Map<String, int> counts})> days;

  bool get isEmpty => days.isEmpty || days.every((d) => d.counts.values.every((c) => c == 0));

  factory CumulativeFlowReport.fromJson(Map<String, dynamic> json) => CumulativeFlowReport(
        labels: [
          for (final l in _maps(json['labels']))
            FlowLabel(id: l['id'] as String? ?? '', label: l['label'] as String? ?? '', color: l['color'] as String? ?? 'grey'),
        ],
        days: [
          for (final d in _maps(json['days']))
            if (parseDay(d['date']) case final date?)
              (date: date, counts: {for (final e in _map(d['counts']).entries) e.key: _i(e.value)}),
        ],
      );
}

class Distribution {
  const Distribution({this.count = 0, this.min, this.max, this.mean, this.p50, this.p75, this.p85, this.p95, this.histogram = const []});

  final int count;
  final double? min;
  final double? max;
  final double? mean;
  final double? p50;
  final double? p75;
  final double? p85;
  final double? p95;
  final List<({int days, int count})> histogram;

  factory Distribution.fromJson(Map<String, dynamic> json) => Distribution(
        count: _i(json['count']),
        min: _dn(json['min']),
        max: _dn(json['max']),
        mean: _dn(json['mean']),
        p50: _dn(json['p50']),
        p75: _dn(json['p75']),
        p85: _dn(json['p85']),
        p95: _dn(json['p95']),
        histogram: [for (final h in _maps(json['histogram'])) (days: _i(h['days']), count: _i(h['count']))],
      );
}

class CycleTimeReport {
  const CycleTimeReport({this.cycle = const Distribution(), this.lead = const Distribution()});

  final Distribution cycle;
  final Distribution lead;

  factory CycleTimeReport.fromJson(Map<String, dynamic> json) => CycleTimeReport(
        cycle: Distribution.fromJson(_map(json['cycle'])),
        lead: Distribution.fromJson(_map(json['lead'])),
      );
}

class CreatedResolvedPeriod {
  const CreatedResolvedPeriod({required this.key, required this.label, required this.created, required this.resolved});

  final String key;
  final String label;
  final int created;
  final int resolved;
}

class CreatedVsResolvedReport {
  const CreatedVsResolvedReport({
    this.totalCreated = 0,
    this.totalResolved = 0,
    this.days = const [],
    this.calendar,
    this.groupBy,
    this.periods = const [],
  });

  final int totalCreated;
  final int totalResolved;
  final List<({DateTime date, int created, int resolved})> days;

  /// `ethiopian` / `gregorian` when [periods] were requested.
  final String? calendar;
  final String? groupBy;
  final List<CreatedResolvedPeriod> periods;

  bool get isEmpty => totalCreated == 0 && totalResolved == 0 && days.every((d) => d.created == 0 && d.resolved == 0);

  factory CreatedVsResolvedReport.fromJson(Map<String, dynamic> json) {
    final totals = _map(json['totals']);
    final days = [
      for (final d in _maps(json['days']))
        if (parseDay(d['date']) case final date?) (date: date, created: _i(d['created']), resolved: _i(d['resolved'])),
    ];
    return CreatedVsResolvedReport(
      totalCreated: totals.containsKey('created') ? _i(totals['created']) : days.fold(0, (s, d) => s + d.created),
      totalResolved: totals.containsKey('resolved') ? _i(totals['resolved']) : days.fold(0, (s, d) => s + d.resolved),
      days: days,
      calendar: json['calendar'] as String?,
      groupBy: json['groupBy'] as String?,
      periods: [
        for (final p in _maps(json['periods']))
          CreatedResolvedPeriod(
            key: p['key'] as String? ?? '',
            label: p['label'] as String? ?? '',
            created: _i(p['created']),
            resolved: _i(p['resolved']),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ errors

/// What the API answered for a refused start: another sprint is active.
const sprintAlreadyActive = 'sprint_already_active';

/// A release still has unresolved items and no decision was sent.
const releaseHasUnresolvedItems = 'release_has_unresolved_items';
