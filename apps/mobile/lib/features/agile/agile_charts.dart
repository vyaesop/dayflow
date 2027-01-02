/// Agile report charts, drawn with [CustomPainter] (no charting package:
/// the shapes are simple — lines, stacked areas, grouped bars). Each chart is
/// a pure widget over a report model so it can be tested with fixtures.
/// Colours come from the theme tokens (light and dark), axis labels are real
/// text widgets (calendar-aware via [formatCompactDay]), every chart carries a
/// text legend, and the plot exposes a one-sentence summary to screen readers
/// (the drawing itself is excluded from semantics).
library;

import 'dart:math' as math;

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
}

/// "13" / "13.5" in the active locale.
String formatAmount(BuildContext context, num value) => DfFormat.number(context, value, decimals: value == value.roundToDouble() ? 0 : 1);

/// "points" / the organisation's plural item noun.
String unitLabel(BuildContext context, String unit) => unit == 'count' ? context.term.item.many : context.l10n.agileUnitPoints;

String _dayLabel(BuildContext context, DateTime day) => formatCompactDay(day, locale: context.localeTag, prefs: CalendarPrefs.of(context));

/// Every n-th label so about [target] fit.
int _every(int count, {int target = 5}) => math.max(1, (count / target).ceil());

double _niceMax(double value) {
  if (value <= 0) return 4;
  final magnitude = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  for (final step in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (value <= step * magnitude) return step * magnitude;
  }
  return 10 * magnitude;
}

// ------------------------------------------------------------------ shells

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
    return Wrap(
      spacing: DfSpacing.sm,
      runSpacing: DfSpacing.xxs,
      children: [
        for (final e in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: e.dashed ? 14 : 10,
                height: e.dashed ? 2 : 10,
                decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(e.dashed ? 1 : 3)),
              ),
              const SizedBox(width: DfSpacing.xxs),
              Text(e.label, style: style),
            ],
          ),
      ],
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: AgileChartColors.of(context).ideal),
            const SizedBox(height: DfSpacing.xs),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Plot area with a y axis (0, half, max) and x labels under it. [bars]
/// centres x labels in slots; lines put them on points. The drawing is
/// excluded from semantics; [summary] describes it instead.
class _Frame extends StatelessWidget {
  const _Frame({required this.summary, required this.maxY, required this.xLabels, required this.painter, this.bars = false});

  final String summary;
  final double maxY;

  /// One per x position; null = no label there.
  final List<String?> xLabels;
  final CustomPainter painter;
  final bool bars;

  @override
  Widget build(BuildContext context) {
    final style = (Theme.of(context).textTheme.labelSmall ?? const TextStyle(fontSize: 11)).copyWith(
      color: AgileChartColors.of(context).axis,
    );
    final n = xLabels.length;
    return Semantics(
      container: true,
      image: true,
      label: summary,
      // Axis labels and drawing are visual only; the summary describes them.
      child: ExcludeSemantics(
        child: SizedBox(
          height: 220,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 36,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 34, right: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(formatAmount(context, maxY), style: style),
                      Text(formatAmount(context, maxY / 2), style: style),
                      Text(formatAmount(context, 0), style: style),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: CustomPaint(painter: painter, size: Size.infinite),
                    ),
                    SizedBox(
                      height: 34,
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final w = c.maxWidth;
                          final slot = n == 0 ? w : (bars ? w / n : (n > 1 ? w / (n - 1) : w));
                          final labelWidth = math.max(48.0, math.min(96.0, slot * 1.6));
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              for (var i = 0; i < n; i++)
                                if (xLabels[i] case final label?)
                                  Positioned(
                                    top: 4,
                                    left: (bars ? (i + 0.5) * slot : (n > 1 ? i * slot : w / 2)) - labelWidth / 2,
                                    width: labelWidth,
                                    child: Text(
                                      label,
                                      style: style,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- painters

class _Line {
  const _Line(this.values, this.color, {this.dashed = false, this.width = 2.5, this.fill});

  /// One per x position; null = gap (e.g. future days).
  final List<double?> values;
  final Color color;
  final bool dashed;
  final double width;

  /// Fills the area under the line (down to [_Area.below] or 0).
  final Color? fill;
}

class _Area {
  const _Area(this.top, this.below, this.color);

  final List<double> top;

  /// Null = baseline 0.
  final List<double>? below;
  final Color color;
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.maxY,
    required this.count,
    required this.grid,
    this.lines = const [],
    this.areas = const [],
    this.markers = const [],
    this.markerColor,
  });

  final double maxY;
  final int count;
  final Color grid;
  final List<_Line> lines;
  final List<_Area> areas;

  /// x positions with a dashed vertical marker (scope changes).
  final List<int> markers;
  final Color? markerColor;

  double _x(int i, Size s) => count <= 1 ? s.width / 2 : i * s.width / (count - 1);
  double _y(double v, Size s) => s.height - (v / maxY).clamp(0, 1.05) * s.height;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas, size, grid);
    for (final a in areas) {
      final path = Path()..moveTo(_x(0, size), _y(a.top.first, size));
      for (var i = 1; i < a.top.length; i++) {
        path.lineTo(_x(i, size), _y(a.top[i], size));
      }
      for (var i = a.top.length - 1; i >= 0; i--) {
        path.lineTo(_x(i, size), _y(a.below?[i] ?? 0, size));
      }
      canvas.drawPath(path..close(), Paint()..color = a.color);
    }
    for (final m in markers) {
      _dashed(
        canvas,
        Offset(_x(m, size), 0),
        Offset(_x(m, size), size.height),
        Paint()
          ..color = markerColor ?? grid
          ..strokeWidth = 1,
      );
    }
    for (final line in lines) {
      final paint = Paint()
        ..color = line.color
        ..strokeWidth = line.width
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      // Contiguous runs of non-null values.
      Path? run;
      final runs = <Path>[];
      int? first;
      var last = 0;
      for (var i = 0; i < line.values.length; i++) {
        final v = line.values[i];
        if (v == null) {
          run = null;
          continue;
        }
        final p = Offset(_x(i, size), _y(v, size));
        if (run == null) {
          run = Path()..moveTo(p.dx, p.dy);
          runs.add(run);
          first ??= i;
        } else {
          run.lineTo(p.dx, p.dy);
        }
        last = i;
      }
      if (line.fill != null && first != null) {
        final area = Path()..moveTo(_x(first, size), size.height);
        for (var i = first; i <= last; i++) {
          final v = line.values[i];
          if (v != null) area.lineTo(_x(i, size), _y(v, size));
        }
        area
          ..lineTo(_x(last, size), size.height)
          ..close();
        canvas.drawPath(area, Paint()..color = line.fill!);
      }
      for (final r in runs) {
        if (line.dashed) {
          for (final metric in r.computeMetrics()) {
            for (var d = 0.0; d < metric.length; d += 10) {
              canvas.drawPath(metric.extractPath(d, math.min(d + 6, metric.length)), paint);
            }
          }
        } else {
          canvas.drawPath(r, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}

class _BarGroup {
  const _BarGroup(this.values, this.colors);

  final List<double> values;
  final List<Color> colors;
}

class _BarPainter extends CustomPainter {
  _BarPainter({required this.maxY, required this.groups, required this.grid, this.reference, this.referenceColor});

  final double maxY;
  final List<_BarGroup> groups;
  final Color grid;

  /// A dashed horizontal line (e.g. average velocity).
  final double? reference;
  final Color? referenceColor;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas, size, grid);
    if (groups.isEmpty) return;
    final slot = size.width / groups.length;
    for (final (i, g) in groups.indexed) {
      final rods = g.values.length;
      final rodWidth = math.min(18.0, math.max(3.0, slot * 0.7 / rods));
      final start = (i + 0.5) * slot - rodWidth * rods / 2;
      for (var r = 0; r < rods; r++) {
        final h = (g.values[r] / maxY).clamp(0, 1) * size.height;
        if (h <= 0) continue;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(start + r * rodWidth + 1, size.height - h, rodWidth - 2, h),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = g.colors[r],
        );
      }
    }
    if (reference case final ref?) {
      final y = size.height - (ref / maxY).clamp(0, 1) * size.height;
      _dashed(
        canvas,
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = referenceColor ?? grid
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => true;
}

void _paintGrid(Canvas canvas, Size size, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1;
  for (final f in const [0.0, 0.5, 1.0]) {
    final y = size.height * f;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
  }
}

void _dashed(Canvas canvas, Offset a, Offset b, Paint paint) {
  final length = (b - a).distance;
  if (length == 0) return;
  final dir = (b - a) / length;
  for (var d = 0.0; d < length; d += 8) {
    canvas.drawLine(a + dir * d, a + dir * math.min(d + 4, length), paint);
  }
}

List<String?> _labels(int count, String Function(int i) label, {int target = 5}) {
  final step = _every(count, target: target);
  return [for (var i = 0; i < count; i++) i % step == 0 ? label(i) : null];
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
    final lines = mode == BurnMode.burndown
        ? [
            _Line([for (final d in days) d.ideal], c.ideal, dashed: true, width: 1.5),
            _Line([for (final d in days) d.remaining], c.primary, fill: c.primary.withValues(alpha: 0.12)),
          ]
        : [
            _Line([for (final d in days) d.scope], c.scope),
            _Line([for (final d in days) d.completed], c.completed, fill: c.completed.withValues(alpha: 0.12)),
          ];
    final top = [
      for (final d in days) ...[d.ideal, d.scope ?? 0, d.completed ?? 0, d.remaining ?? 0],
    ].fold(0.0, math.max);
    final maxY = _niceMax(top);
    final markers = <int>{
      for (final change in report.scopeChanges) days.indexWhere((d) => d.date == DateTime(change.at.year, change.at.month, change.at.day)),
    }..remove(-1);
    final summary = mode == BurnMode.burndown
        ? l10n.agileBurndownSummary(formatAmount(context, report.remainingAtEnd), formatAmount(context, report.committed), unit)
        : l10n.agileBurnupSummary(formatAmount(context, report.completedAtEnd), formatAmount(context, report.scopeAtEnd), unit);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Frame(
          summary: summary,
          maxY: maxY,
          xLabels: _labels(days.length, (i) => _dayLabel(context, days[i].date)),
          painter: _LinePainter(
            maxY: maxY,
            count: days.length,
            grid: c.grid,
            lines: lines,
            markers: markers.toList(),
            markerColor: c.scope.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: DfSpacing.xs),
        ChartLegend(
          entries: [
            if (mode == BurnMode.burndown) ...[
              ChartLegendEntry(l10n.agileSeriesRemaining, c.primary),
              ChartLegendEntry(l10n.agileSeriesIdeal, c.ideal, dashed: true),
            ] else ...[
              ChartLegendEntry(l10n.agileSeriesScope, c.scope),
              ChartLegendEntry(l10n.agileSeriesCompleted, c.completed),
            ],
            if (markers.isNotEmpty) ChartLegendEntry(l10n.agileSeriesScopeChange, c.scope, dashed: true),
          ],
        ),
        if (report.added > 0 || report.removed > 0) ...[
          const SizedBox(height: DfSpacing.xxs),
          Text(
            l10n.agileScopeChanges(formatAmount(context, report.added), formatAmount(context, report.removed), unit),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Frame(
          summary: l10n.agileVelocitySummary(sprints.length, formatAmount(context, report.averageCompleted), unit),
          maxY: maxY,
          bars: true,
          // Ethiopian-calendar organisations: the EFY period under the name.
          xLabels: _labels(
            sprints.length,
            (i) => sprints[i].period == null ? sprints[i].name : '${sprints[i].name}\n${sprints[i].period!.label}',
            target: 8,
          ),
          painter: _BarPainter(
            maxY: maxY,
            grid: c.grid,
            groups: [
              for (final s in sprints) _BarGroup([s.committed, s.completed], [c.committed, c.completed]),
            ],
            reference: report.averageCompleted,
            referenceColor: c.completed,
          ),
        ),
        const SizedBox(height: DfSpacing.xs),
        ChartLegend(
          entries: [
            ChartLegendEntry(l10n.agileSeriesCommitted, c.committed),
            ChartLegendEntry(l10n.agileSeriesCompleted, c.completed),
            ChartLegendEntry(l10n.agileSeriesAverage(formatAmount(context, report.averageCompleted)), c.completed, dashed: true),
          ],
        ),
      ],
    );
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
    final order = [...report.labels.where((l) => l.id != 'none').toList().reversed, ...report.labels.where((l) => l.id == 'none')];
    Color colorOf(FlowLabel l) => l.id == 'none' ? c.ideal : DfColors.token(l.color);
    String nameOf(FlowLabel l) => l.id == 'none' ? l10n.agileNoStatus : l.label;

    // Running totals per day, bottom series first.
    final stacks = <List<double>>[];
    for (final (k, label) in order.indexed) {
      stacks.add([for (final (i, d) in days.indexed) (k == 0 ? 0.0 : stacks[k - 1][i]) + (d.counts[label.id] ?? 0)]);
    }
    final maxY = _niceMax(stacks.isEmpty ? 0 : stacks.last.fold(0.0, math.max));
    final latest = days.last.counts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Frame(
          summary: l10n.agileFlowSummary([for (final l in report.labels) '${nameOf(l)} ${latest[l.id] ?? 0}'].join(', ')),
          maxY: maxY,
          xLabels: _labels(days.length, (i) => _dayLabel(context, days[i].date)),
          painter: _LinePainter(
            maxY: maxY,
            count: days.length,
            grid: c.grid,
            areas: [
              for (final (k, label) in order.indexed)
                _Area(stacks[k], k == 0 ? null : stacks[k - 1], colorOf(label).withValues(alpha: 0.6)),
            ],
          ),
        ),
        const SizedBox(height: DfSpacing.xs),
        ChartLegend(entries: [for (final l in report.labels) ChartLegendEntry(nameOf(l), colorOf(l))]),
      ],
    );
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: DfSpacing.xs,
          runSpacing: DfSpacing.xxs,
          children: [
            _Stat(label: 'p50', value: days(d.p50)),
            _Stat(label: 'p85', value: days(d.p85)),
            _Stat(label: 'p95', value: days(d.p95)),
            _Stat(label: l10n.agileStatItems(context.term.item.many, context.term.item.manyCap), value: '${d.count}'),
          ],
        ),
        const SizedBox(height: DfSpacing.xs),
        _Frame(
          summary: l10n.agileCycleSummary(lead ? l10n.agileLeadTime : l10n.agileCycleTime, d.count, days(d.p50), days(d.p85), days(d.p95), context.term.item.many, context.term.item.manyCap),
          maxY: maxY,
          bars: true,
          xLabels: _labels(buckets.length, (i) => '${buckets[i].days}', target: 10),
          painter: _BarPainter(
            maxY: maxY,
            grid: c.grid,
            groups: [
              // Buckets past the 85th percentile stand out.
              for (final b in buckets) _BarGroup([b.count.toDouble()], [d.p85 != null && b.days > d.p85! ? c.scope : color]),
            ],
          ),
        ),
        const SizedBox(height: DfSpacing.xs),
        ChartLegend(entries: [ChartLegendEntry(l10n.agileSeriesItemsByDays(context.term.item.many, context.term.item.manyCap), color), ChartLegendEntry(l10n.agileSeriesAboveP85, c.scope)]),
      ],
    );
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
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label ', style: text.labelSmall),
            TextSpan(text: value, style: text.titleSmall),
          ],
        ),
      ),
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

    final Widget chart;
    if (report.periods.isNotEmpty) {
      final periods = report.periods;
      final maxY = _niceMax(periods.map((p) => math.max(p.created, p.resolved).toDouble()).fold(0.0, math.max));
      chart = _Frame(
        summary: summary,
        maxY: maxY,
        bars: true,
        xLabels: _labels(periods.length, (i) => periods[i].label, target: 6),
        painter: _BarPainter(
          maxY: maxY,
          grid: c.grid,
          groups: [
            for (final p in periods) _BarGroup([p.created.toDouble(), p.resolved.toDouble()], [c.created, c.resolved]),
          ],
        ),
      );
    } else {
      final days = report.days;
      var created = 0.0, resolved = 0.0;
      final createdLine = <double>[], resolvedLine = <double>[];
      for (final d in days) {
        createdLine.add(created += d.created);
        resolvedLine.add(resolved += d.resolved);
      }
      final maxY = _niceMax(math.max(created, resolved));
      chart = _Frame(
        summary: summary,
        maxY: maxY,
        xLabels: _labels(days.length, (i) => _dayLabel(context, days[i].date)),
        painter: _LinePainter(
          maxY: maxY,
          count: days.length,
          grid: c.grid,
          lines: [_Line(createdLine, c.created), _Line(resolvedLine, c.resolved)],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        chart,
        const SizedBox(height: DfSpacing.xs),
        ChartLegend(
          entries: [ChartLegendEntry(l10n.agileSeriesCreated, c.created), ChartLegendEntry(l10n.agileSeriesResolved, c.resolved)],
        ),
      ],
    );
  }
}
