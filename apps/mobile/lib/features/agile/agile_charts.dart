/// Agile report charts (fl_chart). Each chart is a pure widget over a report
/// model so it can be tested with fixtures. Colours come from the theme
/// tokens (light and dark), every chart carries a text legend, and the chart
/// area exposes a one-sentence summary to screen readers (the drawing itself
/// is excluded from semantics).
library;

import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import 'agile_models.dart';

// ------------------------------------------------------------------ palette

/// Chart colours resolved for the current brightness.
class AgileChartColors {
  const AgileChartColors._(this.isDark);

  factory AgileChartColors.of(BuildContext context) => AgileChartColors._(Theme.of(context).brightness == Brightness.dark);

  final bool isDark;

  Color get primary => DfColors.primary;
  Color get scope => DfColors.accentAmber;
  Color get completed => DfColors.statusGreen;
  Color get committed => isDark ? DfColors.borderStrongDark : DfColors.primaryBorder;
  Color get created => DfColors.statusBlue;
  Color get resolved => DfColors.statusGreen;
  Color get ideal => isDark ? DfColors.textTertiaryDark : DfColors.textTertiary;
  Color get grid => isDark ? DfColors.borderDark : DfColors.border;
  Color get axis => isDark ? DfColors.textSecondaryDark : DfColors.textSecondary;
  Color get tooltip => isDark ? DfColors.surfaceAltDark : DfColors.textPrimary;
}

/// "13" / "13.5" in the active locale.
String formatAmount(BuildContext context, num value) =>
    DfFormat.number(context, value, decimals: value == value.roundToDouble() ? 0 : 1);

/// "points" / the organisation's plural item noun.
String unitLabel(BuildContext context, String unit) =>
    unit == 'count' ? context.term.item.many : context.l10n.agileUnitPoints;

Duration _animation(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) == true ? Duration.zero : const Duration(milliseconds: 250);

TextStyle _axisStyle(BuildContext context) =>
    (Theme.of(context).textTheme.labelSmall ?? const TextStyle(fontSize: 11)).copyWith(color: AgileChartColors.of(context).axis);

/// Every n-th label so about [target] fit.
int _every(int count, {int target = 5}) => math.max(1, (count / target).ceil());

String _dayLabel(BuildContext context, DateTime day) =>
    formatCompactDay(day, locale: context.localeTag, prefs: CalendarPrefs.of(context));

double _niceMax(double value) {
  if (value <= 0) return 4;
  final magnitude = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  for (final step in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (value <= step * magnitude) return step * magnitude;
  }
  return 10 * magnitude;
}

FlTitlesData _titles(
  BuildContext context, {
  required String Function(int index) bottom,
  required int count,
  double reserved = 28,
  int? every,
}) {
  final style = _axisStyle(context);
  final step = every ?? _every(count);
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 36,
        getTitlesWidget: (value, meta) {
          if (value != meta.min && value != meta.max && value != (meta.min + meta.max) / 2) return const SizedBox.shrink();
          return SideTitleWidget(meta: meta, child: Text(formatAmount(context, value), style: style));
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: reserved,
        interval: 1,
        getTitlesWidget: (value, meta) {
          final i = value.round();
          if (value != i || i < 0 || i >= count || i % step != 0) return const SizedBox.shrink();
          return SideTitleWidget(
            meta: meta,
            child: Text(bottom(i), style: style, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
          );
        },
      ),
    ),
  );
}

FlGridData _grid(BuildContext context) {
  final c = AgileChartColors.of(context);
  return FlGridData(
    drawVerticalLine: false,
    getDrawingHorizontalLine: (_) => FlLine(color: c.grid, strokeWidth: 1),
  );
}

// ------------------------------------------------------------------- shells

/// One legend entry.
class ChartLegendEntry {
  const ChartLegendEntry(this.label, this.color, {this.dashed = false});

  final String label;
  final Color color;
  final bool dashed;
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.entries});

  final List<ChartLegendEntry> entries;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xxs, children: [
      for (final e in entries)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: e.dashed ? 14 : 10,
            height: e.dashed ? 2 : 10,
            decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(e.dashed ? 1 : 3)),
          ),
          const SizedBox(width: DfSpacing.xxs),
          Text(e.label, style: style),
        ]),
    ]);
  }
}

/// The plot area: a fixed height, the summary as its semantics label.
class _Plot extends StatelessWidget {
  const _Plot({required this.summary, required this.child});

  final String summary;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      image: true,
      label: summary,
      child: ExcludeSemantics(child: SizedBox(height: 200, child: Padding(padding: const EdgeInsets.only(top: DfSpacing.xs, right: DfSpacing.xs), child: child))),
    );
  }
}

/// Shown instead of a chart without data.
class ChartEmpty extends StatelessWidget {
  const ChartEmpty({super.key, required this.message, this.icon = Icons.insights_outlined});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 32, color: AgileChartColors.of(context).ideal),
          const SizedBox(height: DfSpacing.xs),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- burndown

enum BurnMode { burndown, burnup }

/// Burndown (remaining vs the ideal line) or burnup (scope and completed),
/// with scope changes marked as dashed vertical lines.
class BurnChart extends StatelessWidget {
  const BurnChart({super.key, required this.report, required this.mode});

  final BurndownReport report;
  final BurnMode mode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (report.isEmpty) return ChartEmpty(message: l10n.agileReportNoSprintData);
    final c = AgileChartColors.of(context);
    final days = report.days;
    final unit = unitLabel(context, report.unit);
    List<FlSpot> spots(double? Function(BurndownDay d) pick) => [
          for (final (i, d) in days.indexed)
            if (pick(d) case final v?) FlSpot(i.toDouble(), v),
        ];
    LineChartBarData line(List<FlSpot> s, Color color, {List<int>? dash, bool fill = false}) => LineChartBarData(
          spots: s,
          color: color,
          barWidth: dash == null ? 2.5 : 1.5,
          dashArray: dash,
          isCurved: false,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: fill, color: color.withValues(alpha: 0.12)),
        );

    final bars = mode == BurnMode.burndown
        ? [
            line([for (final (i, d) in days.indexed) FlSpot(i.toDouble(), d.ideal)], c.ideal, dash: const [6, 4]),
            line(spots((d) => d.remaining), c.primary, fill: true),
          ]
        : [
            line(spots((d) => d.scope), c.scope),
            line(spots((d) => d.completed), c.completed, fill: true),
          ];
    final values = [
      for (final d in days) ...[d.ideal, d.scope ?? 0, d.completed ?? 0, d.remaining ?? 0],
    ];
    // Scope changes per day, drawn as markers.
    final changeDays = <int>{};
    for (final change in report.scopeChanges) {
      final day = DateTime(change.at.year, change.at.month, change.at.day);
      final index = days.indexWhere((d) => d.date == day);
      if (index >= 0) changeDays.add(index);
    }
    final summary = mode == BurnMode.burndown
        ? l10n.agileBurndownSummary(formatAmount(context, report.remainingAtEnd), formatAmount(context, report.committed), unit)
        : l10n.agileBurnupSummary(formatAmount(context, report.completedAtEnd), formatAmount(context, report.scopeAtEnd), unit);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Plot(
        summary: summary,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, days.length - 1).toDouble(),
            minY: 0,
            maxY: _niceMax(values.fold(0.0, math.max)),
            lineBarsData: bars,
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, count: days.length, bottom: (i) => _dayLabel(context, days[i].date)),
            extraLinesData: ExtraLinesData(verticalLines: [
              for (final i in changeDays) VerticalLine(x: i.toDouble(), color: c.scope.withValues(alpha: 0.7), strokeWidth: 1, dashArray: const [3, 3]),
            ]),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => c.tooltip,
                getTooltipItems: (touched) => [
                  for (final s in touched)
                    LineTooltipItem(
                      '${_dayLabel(context, days[s.x.round()].date)}: ${formatAmount(context, s.y)}',
                      const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
          duration: _animation(context),
        ),
      ),
      const SizedBox(height: DfSpacing.xs),
      ChartLegend(entries: [
        if (mode == BurnMode.burndown) ...[
          ChartLegendEntry(l10n.agileSeriesRemaining, c.primary),
          ChartLegendEntry(l10n.agileSeriesIdeal, c.ideal, dashed: true),
        ] else ...[
          ChartLegendEntry(l10n.agileSeriesScope, c.scope),
          ChartLegendEntry(l10n.agileSeriesCompleted, c.completed),
        ],
        if (changeDays.isNotEmpty) ChartLegendEntry(l10n.agileSeriesScopeChange, c.scope, dashed: true),
      ]),
      if (report.added > 0 || report.removed > 0) ...[
        const SizedBox(height: DfSpacing.xxs),
        Text(
          l10n.agileScopeChanges(formatAmount(context, report.added), formatAmount(context, report.removed), unit),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ]);
  }
}

// ---------------------------------------------------------------- velocity

/// Committed vs completed per closed sprint, with the average completed.
class VelocityChart extends StatelessWidget {
  const VelocityChart({super.key, required this.report});

  final VelocityReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (report.isEmpty) return ChartEmpty(message: l10n.agileReportNoClosedSprints);
    final c = AgileChartColors.of(context);
    final sprints = report.sprints;
    final unit = unitLabel(context, report.unit);
    final maxY = _niceMax([for (final s in sprints) math.max(s.committed, s.completed)].fold(0.0, math.max));
    String label(int i) {
      final s = sprints[i];
      // Ethiopian-calendar organisations: the EFY period under the name.
      return s.period == null ? s.name : '${s.name}\n${s.period!.label}';
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Plot(
        summary: l10n.agileVelocitySummary(sprints.length, formatAmount(context, report.averageCompleted), unit),
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, count: sprints.length, bottom: label, reserved: sprints.any((s) => s.period != null) ? 40 : 28, every: _every(sprints.length, target: 8)),
            extraLinesData: ExtraLinesData(horizontalLines: [
              HorizontalLine(y: report.averageCompleted, color: c.completed.withValues(alpha: 0.8), strokeWidth: 1, dashArray: const [6, 4]),
            ]),
            barGroups: [
              for (final (i, s) in sprints.indexed)
                BarChartGroupData(x: i, barsSpace: 3, barRods: [
                  BarChartRodData(toY: s.committed, color: c.committed, width: 10, borderRadius: BorderRadius.circular(3)),
                  BarChartRodData(toY: s.completed, color: c.completed, width: 10, borderRadius: BorderRadius.circular(3)),
                ]),
            ],
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => c.tooltip,
                getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                  '${sprints[groupIndex].name}\n${rodIndex == 0 ? l10n.agileSeriesCommitted : l10n.agileSeriesCompleted}: ${formatAmount(context, rod.toY)}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
          duration: _animation(context),
        ),
      ),
      const SizedBox(height: DfSpacing.xs),
      ChartLegend(entries: [
        ChartLegendEntry(l10n.agileSeriesCommitted, c.committed),
        ChartLegendEntry(l10n.agileSeriesCompleted, c.completed),
        ChartLegendEntry(l10n.agileSeriesAverage(formatAmount(context, report.averageCompleted)), c.completed, dashed: true),
      ]),
    ]);
  }
}

// --------------------------------------------------------- cumulative flow

/// Stacked areas of items per status over time: done at the bottom, "no
/// status" on top.
class CumulativeFlowChart extends StatelessWidget {
  const CumulativeFlowChart({super.key, required this.report});

  final CumulativeFlowReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (report.isEmpty) return ChartEmpty(message: l10n.agileReportNoData);
    final c = AgileChartColors.of(context);
    final days = report.days;
    final named = report.labels.where((l) => l.id != 'none').toList().reversed.toList();
    final none = report.labels.where((l) => l.id == 'none');
    final order = [...named, ...none];
    Color colorOf(FlowLabel l) => l.id == 'none' ? c.ideal : DfColors.token(l.color);
    String nameOf(FlowLabel l) => l.id == 'none' ? l10n.agileNoStatus : l.label;

    // Running totals per day, bottom series first.
    final stacks = <List<double>>[];
    for (final (k, label) in order.indexed) {
      stacks.add([
        for (final (i, d) in days.indexed) (k == 0 ? 0.0 : stacks[k - 1][i]) + (d.counts[label.id] ?? 0),
      ]);
    }
    final top = stacks.isEmpty ? 0.0 : stacks.last.fold(0.0, math.max);
    final latest = days.last.counts;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Plot(
        summary: l10n.agileFlowSummary(
          [for (final l in report.labels) '${nameOf(l)} ${latest[l.id] ?? 0}'].join(', '),
        ),
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, days.length - 1).toDouble(),
            minY: 0,
            maxY: _niceMax(top),
            lineBarsData: [
              for (final (k, label) in order.indexed)
                LineChartBarData(
                  spots: [for (final (i, v) in stacks[k].indexed) FlSpot(i.toDouble(), v)],
                  color: colorOf(label),
                  barWidth: 1,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(show: k == 0, color: colorOf(label).withValues(alpha: 0.55)),
                ),
            ],
            betweenBarsData: [
              for (var k = 1; k < order.length; k++)
                BetweenBarsData(fromIndex: k - 1, toIndex: k, color: colorOf(order[k]).withValues(alpha: 0.55)),
            ],
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, count: days.length, bottom: (i) => _dayLabel(context, days[i].date)),
            lineTouchData: const LineTouchData(enabled: false),
          ),
          duration: _animation(context),
        ),
      ),
      const SizedBox(height: DfSpacing.xs),
      ChartLegend(entries: [for (final l in report.labels) ChartLegendEntry(nameOf(l), colorOf(l))]),
    ]);
  }
}

// --------------------------------------------------------------- cycle time

/// Histogram of days to done, with the percentiles as figures.
class CycleTimeChart extends StatelessWidget {
  const CycleTimeChart({super.key, required this.distribution, required this.lead});

  final Distribution distribution;

  /// Lead time (creation → done) rather than cycle time.
  final bool lead;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = distribution;
    if (d.count == 0 || d.histogram.isEmpty) return ChartEmpty(message: l10n.agileReportNoDoneItems);
    final c = AgileChartColors.of(context);
    final buckets = [...d.histogram]..sort((a, b) => a.days.compareTo(b.days));
    final maxY = _niceMax(buckets.map((b) => b.count.toDouble()).fold(0.0, math.max));
    String days(double? v) => v == null ? '—' : l10n.agileDays(formatAmount(context, v));
    final color = lead ? c.created : c.primary;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: DfSpacing.xs, runSpacing: DfSpacing.xxs, children: [
        _Stat(label: 'p50', value: days(d.p50)),
        _Stat(label: 'p85', value: days(d.p85)),
        _Stat(label: 'p95', value: days(d.p95)),
        _Stat(label: l10n.agileStatItems, value: '${d.count}'),
      ]),
      _Plot(
        summary: l10n.agileCycleSummary(lead ? l10n.agileLeadTime : l10n.agileCycleTime, d.count, days(d.p50), days(d.p85), days(d.p95)),
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, count: buckets.length, bottom: (i) => '${buckets[i].days}', every: _every(buckets.length, target: 10)),
            barGroups: [
              for (final (i, b) in buckets.indexed)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: b.count.toDouble(),
                    // Buckets past the 85th percentile stand out.
                    color: d.p85 != null && b.days > d.p85! ? c.scope : color,
                    width: math.max(4, math.min(18, 240 / buckets.length)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ]),
            ],
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => c.tooltip,
                getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                  '${days(buckets[groupIndex].days.toDouble())}: ${rod.toY.round()}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
          duration: _animation(context),
        ),
      ),
      const SizedBox(height: DfSpacing.xs),
      ChartLegend(entries: [
        ChartLegendEntry(l10n.agileSeriesItemsByDays, color),
        ChartLegendEntry(l10n.agileSeriesAboveP85, c.scope),
      ]),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs, vertical: DfSpacing.xxs),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        borderRadius: BorderRadius.circular(DfRadius.sm),
      ),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$label ', style: text.labelSmall),
        TextSpan(text: value, style: text.titleSmall),
      ])),
    );
  }
}

// ------------------------------------------------------- created vs resolved

/// Created vs resolved: bars per calendar period (Ethiopian months / EFY
/// quarters for EC organisations, labels from the API) when the report was
/// grouped, else the cumulative daily lines.
class CreatedResolvedChart extends StatelessWidget {
  const CreatedResolvedChart({super.key, required this.report});

  final CreatedVsResolvedReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (report.isEmpty) return ChartEmpty(message: l10n.agileReportNoData);
    final c = AgileChartColors.of(context);
    final summary = l10n.agileCreatedResolvedSummary(report.totalCreated, report.totalResolved);
    final legend = ChartLegend(entries: [
      ChartLegendEntry(l10n.agileSeriesCreated, c.created),
      ChartLegendEntry(l10n.agileSeriesResolved, c.resolved),
    ]);

    final Widget chart;
    if (report.periods.isNotEmpty) {
      final periods = report.periods;
      chart = BarChart(
        BarChartData(
          maxY: _niceMax(periods.map((p) => math.max(p.created, p.resolved).toDouble()).fold(0.0, math.max)),
          alignment: BarChartAlignment.spaceAround,
          gridData: _grid(context),
          borderData: FlBorderData(show: false),
          titlesData: _titles(context, count: periods.length, bottom: (i) => periods[i].label, reserved: 32, every: _every(periods.length, target: 6)),
          barGroups: [
            for (final (i, p) in periods.indexed)
              BarChartGroupData(x: i, barsSpace: 3, barRods: [
                BarChartRodData(toY: p.created.toDouble(), color: c.created, width: 9, borderRadius: BorderRadius.circular(2)),
                BarChartRodData(toY: p.resolved.toDouble(), color: c.resolved, width: 9, borderRadius: BorderRadius.circular(2)),
              ]),
          ],
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => c.tooltip,
              getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                '${periods[groupIndex].label}\n${rodIndex == 0 ? l10n.agileSeriesCreated : l10n.agileSeriesResolved}: ${rod.toY.round()}',
                const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ),
        duration: _animation(context),
      );
    } else {
      final days = report.days;
      var created = 0.0, resolved = 0.0;
      final createdSpots = <FlSpot>[], resolvedSpots = <FlSpot>[];
      for (final (i, d) in days.indexed) {
        created += d.created;
        resolved += d.resolved;
        createdSpots.add(FlSpot(i.toDouble(), created));
        resolvedSpots.add(FlSpot(i.toDouble(), resolved));
      }
      LineChartBarData line(List<FlSpot> s, Color color) =>
          LineChartBarData(spots: s, color: color, barWidth: 2.5, dotData: const FlDotData(show: false));
      chart = LineChart(
        LineChartData(
          minX: 0,
          maxX: math.max(1, days.length - 1).toDouble(),
          minY: 0,
          maxY: _niceMax(math.max(created, resolved)),
          lineBarsData: [line(createdSpots, c.created), line(resolvedSpots, c.resolved)],
          betweenBarsData: [BetweenBarsData(fromIndex: 0, toIndex: 1, color: c.created.withValues(alpha: 0.10))],
          gridData: _grid(context),
          borderData: FlBorderData(show: false),
          titlesData: _titles(context, count: days.length, bottom: (i) => _dayLabel(context, days[i].date)),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => c.tooltip,
              getTooltipItems: (touched) => [
                for (final s in touched)
                  LineTooltipItem(
                    '${s.barIndex == 0 ? l10n.agileSeriesCreated : l10n.agileSeriesResolved}: ${s.y.round()}',
                    const TextStyle(color: Colors.white, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
        duration: _animation(context),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Plot(summary: summary, child: chart),
      const SizedBox(height: DfSpacing.xs),
      legend,
    ]);
  }
}
