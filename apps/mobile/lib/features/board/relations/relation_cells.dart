/// Cell renderers of the relation and computed column types: dependency,
/// connect boards, mirror, formula, progress and time tracking.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../../l10n/terminology.dart';
import '../../../ui/widgets/df_avatar.dart';
import '../../../ui/widgets/df_misc.dart';
import 'relations_api.dart';

TextStyle? _small(BuildContext context) => Theme.of(context).textTheme.bodySmall;

List<({String id, String name})> _linkedItems(Map<String, dynamic>? value) => [
      for (final i in (value?['items'] as List<dynamic>? ?? const []))
        if (i is Map && i['id'] != null) (id: '${i['id']}', name: '${i['name'] ?? ''}'),
    ];

List<String> _ids(Object? raw) => [for (final e in (raw is List ? raw : const [])) if (e != null) '$e'];

/// Names of linked items, or "N items" when the value carries ids only
/// (realtime `cell.changed` for link columns sends `{itemIds}`).
Widget? _linkChip(BuildContext context, Map<String, dynamic>? value, {Widget? trailing, int restricted = 0}) {
  final items = _linkedItems(value);
  final ids = _ids(value?['itemIds']);
  if (items.isEmpty && ids.isEmpty && restricted == 0) return null;
  final l10n = context.l10n;
  final label = items.isNotEmpty
      ? items.first.name + (items.length > 1 ? ' +${items.length - 1}' : '')
      : ids.isNotEmpty
          ? l10n.connectColItems(ids.length, context.term.item.one, context.term.item.many)
          : '';
  return Row(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.link_rounded, size: 14, color: DfColors.textSecondary),
    const SizedBox(width: 4),
    if (label.isNotEmpty)
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small(context))),
    if (restricted > 0) ...[
      const SizedBox(width: 4),
      Tooltip(
        message: l10n.connectColRestricted(restricted),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline_rounded, size: 12, color: DfColors.textTertiary),
          Text('$restricted', style: _small(context)?.copyWith(color: DfColors.textTertiary)),
        ]),
      ),
    ],
    ?trailing,
  ]);
}

/// Dependency: the blockers, with a warning when some end after this item starts.
Widget? dependencyChip(BuildContext context, Map<String, dynamic>? value) {
  final conflicts = _ids(value?['conflicts']);
  final names = {for (final i in _linkedItems(value)) i.id: i.name};
  return _linkChip(
    context,
    value,
    trailing: conflicts.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Tooltip(
              message: '${context.l10n.dependencyColConflicts(conflicts.length, context.term.item.one)}: '
                  '${conflicts.map((id) => names[id] ?? '?').join(', ')}',
              child: const Icon(Icons.warning_amber_rounded, key: ValueKey('dependency-conflict'), size: 16, color: DfColors.statusAmber),
            ),
          ),
  );
}

/// Connect boards: linked names plus the links the reader cannot see.
Widget? connectBoardsChip(BuildContext context, Map<String, dynamic>? value) =>
    _linkChip(context, value, restricted: (value?['restrictedCount'] as num?)?.toInt() ?? 0);

// ------------------------------------------------------------------ formula

/// Formula result: text/number/date/boolean, or an error code (`#REF!`)
/// with the message as tooltip.
Widget? formulaChip(BuildContext context, Map<String, dynamic>? value) {
  if (value == null) return null;
  final display = '${value['display'] ?? value['value'] ?? ''}';
  if (value['type'] == 'error') {
    final error = value['error'] is Map ? value['error'] as Map : const {};
    final code = '${error['code'] ?? display}';
    return Tooltip(
      message: '${error['message'] ?? code}',
      child: Container(
        key: const ValueKey('formula-error'),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: DfColors.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(DfRadius.sm),
        ),
        child: Text(code, style: _small(context)?.copyWith(color: DfColors.danger, fontWeight: FontWeight.w600)),
      ),
    );
  }
  if (value['type'] == 'boolean') {
    final on = value['value'] == true;
    return Icon(on ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
        size: 18, color: on ? DfColors.success : DfColors.textTertiary);
  }
  if (display.isEmpty) return null;
  return Text(display, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small(context));
}

// ------------------------------------------------------------------- mirror

String mirrorAggregationLabel(AppLocalizations l10n, String aggregation) => switch (aggregation) {
      'sum' => l10n.mirrorColAggSum,
      'avg' => l10n.mirrorColAggAvg,
      'min' => l10n.mirrorColAggMin,
      'max' => l10n.mirrorColAggMax,
      'count' => l10n.mirrorColAggCount,
      'list' => l10n.mirrorColAggList,
      'battery' => l10n.mirrorColAggBattery,
      'earliest' => l10n.mirrorColAggEarliest,
      'latest' => l10n.mirrorColAggLatest,
      'range' => l10n.mirrorColAggRange,
      'union' => l10n.mirrorColAggUnion,
      'join' => l10n.mirrorColAggJoin,
      _ => aggregation,
    };

/// Mirror: read-only, rendered per result kind.
Widget? mirrorChip(BuildContext context, Map<String, dynamic>? value, List<BoardMember> members) {
  if (value == null) return null;
  final display = '${value['display'] ?? ''}';
  switch (value['kind']) {
    case 'status' when value['aggregation'] == 'battery':
      final battery = [
        for (final b in (value['battery'] as List<dynamic>? ?? const []))
          if (b is Map) (color: '${b['color'] ?? 'grey'}', count: (b['count'] as num?)?.toInt() ?? 0),
      ];
      final total = battery.fold<int>(0, (s, b) => s + b.count);
      if (total == 0) return null;
      return Tooltip(
        message: context.l10n.mirrorColDone((value['done'] as num?)?.toInt() ?? 0, (value['total'] as num?)?.toInt() ?? total),
        child: ClipRRect(
          key: const ValueKey('mirror-battery'),
          borderRadius: BorderRadius.circular(DfRadius.sm),
          child: SizedBox(
            width: 96,
            height: 14,
            child: Row(children: [
              for (final b in battery)
                if (b.count > 0) Expanded(flex: b.count, child: ColoredBox(color: DfColors.token(b.color))),
            ]),
          ),
        ),
      );
    case 'status':
      final labels = [
        for (final l in (value['labels'] as List<dynamic>? ?? const []))
          if (l is Map) (label: '${l['label'] ?? ''}', color: '${l['color'] ?? 'grey'}'),
      ];
      if (labels.isEmpty) return null;
      return Row(key: const ValueKey('mirror-labels'), mainAxisSize: MainAxisSize.min, children: [
        for (final l in labels.take(2))
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: DfStatusPill(label: l.label, colorToken: l.color, height: 22, width: 64),
          ),
        if (labels.length > 2) Text('+${labels.length - 2}', style: _small(context)),
      ]);
    case 'people':
      final ids = _ids(value['userIds']);
      if (ids.isEmpty) return null;
      return Row(key: const ValueKey('mirror-people'), mainAxisSize: MainAxisSize.min, children: [
        for (final id in ids.take(3))
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: DfAvatar(
              name: members.where((m) => m.userId == id).firstOrNull?.fullName ?? '?',
              seed: id,
              imageUrl: members.where((m) => m.userId == id).firstOrNull?.avatarUrl,
              size: 22,
            ),
          ),
        if (ids.length > 3) Text('+${ids.length - 3}', style: _small(context)),
      ]);
    case 'date':
      if (display.isEmpty) return null;
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.event_outlined, size: 14, color: DfColors.textSecondary),
        const SizedBox(width: 4),
        Flexible(child: Text(display, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small(context))),
      ]);
    default:
      // number and text kinds: the server's formatted display.
      if (display.isEmpty) return null;
      return Text(display, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small(context));
  }
}

// ----------------------------------------------------------------- progress

/// Progress: a bar with the percentage.
Widget? progressChip(BuildContext context, Map<String, dynamic>? value) {
  final percent = (value?['percent'] as num?)?.toDouble();
  if (percent == null) return null;
  final shown = percent == percent.roundToDouble() ? percent.toStringAsFixed(0) : percent.toStringAsFixed(1);
  return Row(key: const ValueKey('progress-bar'), mainAxisSize: MainAxisSize.min, children: [
    SizedBox(
      width: 72,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(DfRadius.sm),
        child: LinearProgressIndicator(
          value: (percent / 100).clamp(0.0, 1.0),
          minHeight: 8,
          backgroundColor: DfColors.statusGrey.withValues(alpha: 0.4),
          color: percent >= 100 ? DfColors.success : DfColors.primary,
        ),
      ),
    ),
    const SizedBox(width: 6),
    Text('$shown%', style: _small(context)),
  ]);
}

// ------------------------------------------------------------ time tracking

/// Time tracking total, ticking every second while a timer runs.
class TimeTrackingChip extends StatefulWidget {
  const TimeTrackingChip({super.key, required this.value, this.clock});

  final TimeTrackingValue value;

  /// Injected clock (tests).
  final DateTime Function()? clock;

  @override
  State<TimeTrackingChip> createState() => _TimeTrackingChipState();
}

class _TimeTrackingChipState extends State<TimeTrackingChip> {
  Timer? _ticker;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(TimeTrackingChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.value.isRunning) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final running = widget.value.isRunning;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(running ? Icons.timer_rounded : Icons.timer_outlined,
          size: 14, color: running ? DfColors.success : DfColors.textSecondary),
      const SizedBox(width: 4),
      Text(
        formatDuration(widget.value.secondsAt(_now())),
        key: const ValueKey('time-tracking-total'),
        style: _small(context)?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
          color: running ? DfColors.success : null,
        ),
      ),
    ]);
  }
}
