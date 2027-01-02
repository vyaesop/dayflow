import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_errors.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_misc.dart';
import 'dashboard_models.dart';

/// Bars beyond this fold into "Other", so a chart stays readable.
const _maxBars = 8;

/// The title to show: the person's own, or one that says what is measured.
String dashboardWidgetTitle(BuildContext context, DashboardWidgetConfig w) {
  if (w.title.isNotEmpty) return w.title;
  final l10n = context.l10n;
  return switch (w.type) {
    'number' => dashboardMetricLabel(context, w.metric ?? 'count'),
    'chart' => dashboardGroupLabel(context, w.groupBy ?? 'status'),
    'battery' => l10n.boardDashboardStatus,
    _ => l10n.boardDashboardComingUp,
  };
}

String dashboardMetricLabel(BuildContext context, String metric) {
  final l10n = context.l10n;
  return switch (metric) {
    'done' => l10n.boardDashboardDone,
    'overdue' => l10n.boardDashboardOverdue,
    'sum' => l10n.dashMetricSum,
    'average' => l10n.dashMetricAverage,
    _ => l10n.dashMetricCount(context.term.item.manyCap),
  };
}

String dashboardGroupLabel(BuildContext context, String groupBy) {
  final l10n = context.l10n;
  return switch (groupBy) {
    'person' => l10n.dashByPerson,
    'board' => context.term.board.oneCap,
    'group' => context.term.group.oneCap,
    _ => l10n.boardDashboardStatus,
  };
}

/// One dashboard card. [data] is null while loading.
class DashboardWidgetCard extends StatelessWidget {
  const DashboardWidgetCard({super.key, required this.config, required this.data, this.error, this.menu});

  final DashboardWidgetConfig config;
  final DashboardWidgetData? data;

  /// Why [data] is missing, when loading it failed.
  final Object? error;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final data = this.data;
    return DfCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text(dashboardWidgetTitle(context, config), maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleSmall),
          ),
          ?menu,
        ]),
        const SizedBox(height: DfSpacing.xs),
        if (data == null && error != null)
          Text(context.apiErrorText(error!), style: text.bodySmall)
        else if (data == null)
          const SizedBox(height: 48, child: Center(child: LinearProgressIndicator()))
        else ...[
          switch (config.type) {
            'number' => _Number(config: config, data: data),
            'battery' => _Battery(slices: data.slices),
            'upcoming' => _Upcoming(items: data.items),
            _ when config.chart == 'pie' && config.groupBy == 'status' => _Donut(slices: data.slices),
            _ => _Bars(config: config, slices: data.slices),
          },
          if (data.unavailableBoards > 0)
            Padding(
              padding: const EdgeInsets.only(top: DfSpacing.xs),
              child: Text(
                context.l10n.dashUnavailableBoards(data.unavailableBoards, context.term.board.many),
                style: text.labelSmall,
              ),
            ),
        ],
      ]),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.config, required this.data});

  final DashboardWidgetConfig config;
  final DashboardWidgetData data;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final value = data.value ?? 0;
    final total = data.total;
    final late = config.metric == 'overdue' && value > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (late) ...[
          const Icon(Icons.warning_amber_rounded, color: DfColors.danger, size: 24),
          const SizedBox(width: DfSpacing.xxs),
        ],
        Flexible(
          child: Text(
            DfFormat.number(context, double.parse(value.toStringAsFixed(2))),
            style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ]),
      if (total != null && total > 0)
        Text(
          '${context.l10n.boardDashboardDoneOf(value.round(), total)} · '
          '${NumberFormat.percentPattern(context.localeTag).format(value / total)}',
          style: text.bodySmall,
        ),
    ]);
  }
}

String _sliceLabel(BuildContext context, DashboardSlice slice, {required String groupBy}) {
  final l10n = context.l10n;
  if (slice.key == null) return groupBy == 'person' ? l10n.dashUnassigned : l10n.cellStatusNone;
  final label = slice.label ?? '';
  return label.isEmpty ? l10n.workloadFormerMember : label;
}

/// One measure across categories: a single hue, each bar labelled directly.
/// Status bars keep the colour people gave the label.
class _Bars extends StatelessWidget {
  const _Bars({required this.config, required this.slices});

  final DashboardWidgetConfig config;
  final List<DashboardSlice> slices;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return const _Nothing();
    final text = Theme.of(context).textTheme;
    final groupBy = config.groupBy ?? 'status';
    final folded = slices.length > _maxBars;
    final shown = folded ? slices.take(_maxBars - 1) : slices;
    final rest = folded ? slices.skip(_maxBars - 1).fold(0, (sum, s) => sum + s.count) : 0;
    final bars = [
      for (final s in shown)
        (
          label: _sliceLabel(context, s, groupBy: groupBy),
          count: s.count,
          color: s.key == null
              ? DfColors.statusGrey
              : groupBy == 'status'
                  ? DfColors.token(s.color ?? '')
                  : DfColors.primary,
        ),
      if (folded) (label: context.l10n.dashOther, count: rest, color: DfColors.statusGrey),
    ];
    final max = bars.fold(1, (m, b) => math.max(m, b.count));
    return Column(children: [
      for (final bar in bars)
        Tooltip(
          message: '${bar.label}: ${bar.count}',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(flex: 2, child: Text(bar.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall)),
              const SizedBox(width: DfSpacing.xs),
              Expanded(
                flex: 3,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: bar.count / max,
                  child: Container(
                    height: 14,
                    decoration: BoxDecoration(
                      color: bar.color,
                      borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: DfSpacing.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(DfFormat.number(context, bar.count), textAlign: TextAlign.end, style: text.labelMedium),
              ),
            ]),
          ),
        ),
    ]);
  }
}

class _Battery extends StatelessWidget {
  const _Battery({required this.slices});

  final List<DashboardSlice> slices;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return const _Nothing();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 20,
          child: Row(children: [
            for (final (i, s) in slices.indexed) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: s.count,
                child: Tooltip(
                  message: '${_sliceLabel(context, s, groupBy: 'status')}: ${s.count}',
                  child: ColoredBox(color: DfColors.token(s.color ?? ''), child: const SizedBox.expand()),
                ),
              ),
            ],
          ]),
        ),
      ),
      const SizedBox(height: DfSpacing.sm),
      _Legend(slices: slices),
    ]);
  }
}

class _Donut extends StatelessWidget {
  const _Donut({required this.slices});

  final List<DashboardSlice> slices;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return const _Nothing();
    final total = slices.fold(0, (sum, s) => sum + s.count);
    return Wrap(spacing: DfSpacing.lg, runSpacing: DfSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
      SizedBox(
        width: 120,
        height: 120,
        child: CustomPaint(
          painter: _DonutPainter([for (final s in slices) (value: s.count, color: DfColors.token(s.color ?? ''))]),
          child: Center(child: Text(DfFormat.number(context, total), style: Theme.of(context).textTheme.titleLarge)),
        ),
      ),
      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: _Legend(slices: slices)),
    ]);
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.slices);

  final List<({int value, Color color})> slices;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 20.0;
    final total = slices.fold(0, (sum, s) => sum + s.value);
    if (total == 0) return;
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    // A 2px gap between neighbours; none around a single slice.
    final gap = slices.length > 1 ? 2 / radius : 0.0;
    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = s.value / total * 2 * math.pi;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.01),
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => true;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.slices});

  final List<DashboardSlice> slices;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xxs, children: [
      for (final s in slices)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: DfColors.token(s.color ?? ''), borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: DfSpacing.xxs),
          Flexible(child: Text('${_sliceLabel(context, s, groupBy: 'status')} · ${s.count}', style: text.bodySmall)),
        ]),
    ]);
  }
}

class _Upcoming extends StatelessWidget {
  const _Upcoming({required this.items});

  final List<DashboardUpcoming> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const _Nothing();
    final text = Theme.of(context).textTheme;
    return Column(children: [
      for (final item in items)
        InkWell(
          onTap: () => context.push('/items/${item.itemId}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: DfSpacing.xxs),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
                  Text(item.boardName, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.labelSmall),
                ]),
              ),
              const SizedBox(width: DfSpacing.xs),
              Text(DfFormat.monthDay(context, item.date), style: text.labelMedium),
            ]),
          ),
        ),
    ]);
  }
}

class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: DfSpacing.sm),
        child: Text(context.l10n.dashNothing, style: Theme.of(context).textTheme.bodySmall),
      );
}
