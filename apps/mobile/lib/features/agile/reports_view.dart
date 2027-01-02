/// Agile reports: burndown / burnup, velocity, cumulative flow, cycle and
/// lead time, created vs resolved. A grid of chart cards on wide windows,
/// stacked on phones. Ethiopian-calendar organisations get Ethiopian months
/// / EFY quarters from the API's `periods`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_misc.dart';
import 'agile_charts.dart';
import 'agile_models.dart';
import 'agile_repository.dart';

typedef _Range = ({String boardId, String from, String to});

final _burndownProvider = FutureProvider.autoDispose.family<BurndownReport, ({String sprintId, String unit})>(
  (ref, k) => ref.watch(agileRepositoryProvider).burndown(k.sprintId, unit: k.unit),
);
final _velocityProvider = FutureProvider.autoDispose.family<VelocityReport, ({String boardId, String unit})>((ref, k) {
  ref.watch(agileRevisionProvider(k.boardId));
  return ref.watch(agileRepositoryProvider).velocity(k.boardId, unit: k.unit);
});
final _flowProvider = FutureProvider.autoDispose.family<CumulativeFlowReport, _Range>(
  (ref, k) => ref.watch(agileRepositoryProvider).cumulativeFlow(k.boardId, from: k.from, to: k.to),
);
final _cycleProvider = FutureProvider.autoDispose.family<CycleTimeReport, _Range>(
  (ref, k) => ref.watch(agileRepositoryProvider).cycleTime(k.boardId, from: k.from, to: k.to),
);
final _createdProvider = FutureProvider.autoDispose.family<CreatedVsResolvedReport, ({String boardId, String from, String to, String? groupBy})>(
  (ref, k) => ref.watch(agileRepositoryProvider).createdVsResolved(k.boardId, from: k.from, to: k.to, groupBy: k.groupBy),
);

/// Report period lengths offered by the picker, in days.
const reportPeriods = [30, 90, 180, 365];

class ReportsView extends ConsumerStatefulWidget {
  const ReportsView({super.key, required this.boardId, this.today});

  final String boardId;

  /// For tests; defaults to now.
  final DateTime? today;

  @override
  ConsumerState<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends ConsumerState<ReportsView> {
  int _days = 30;
  String _unit = 'points';
  String? _sprintId;
  BurnMode _burn = BurnMode.burndown;
  bool _lead = false;

  /// `day` (cumulative lines), `month` or `quarter` (API periods).
  String _grain = 'month';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final boardId = widget.boardId;
    final today = widget.today ?? DateTime.now();
    final to = ymd(today);
    final from = ymd(today.subtract(Duration(days: _days - 1)));
    final range = (boardId: boardId, from: from, to: to);
    final ethiopian = CalendarPrefs.of(context).ethiopian;

    final sprints = (ref.watch(sprintsProvider(boardId)).valueOrNull ?? const <Sprint>[])
        .where((s) => !s.isPlanned)
        .toList()
      ..sort((a, b) => (b.startDate ?? DateTime(0)).compareTo(a.startDate ?? DateTime(0)));
    final active = sprints.where((s) => s.isActive).firstOrNull;
    final sprintId = sprints.any((s) => s.id == _sprintId) ? _sprintId : (active ?? sprints.firstOrNull)?.id;

    final cards = <Widget>[
      ReportCard(
        title: _burn == BurnMode.burndown ? l10n.agileReportBurndown : l10n.agileReportBurnup,
        controls: [
          if (sprints.isNotEmpty)
            DropdownButton<String>(
              value: sprintId,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: [for (final s in sprints) DropdownMenuItem(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _sprintId = v),
            ),
          SegmentedButton<BurnMode>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: BurnMode.burndown, label: Text(l10n.agileReportBurndown)),
              ButtonSegment(value: BurnMode.burnup, label: Text(l10n.agileReportBurnup)),
            ],
            selected: {_burn},
            onSelectionChanged: (s) => setState(() => _burn = s.first),
          ),
        ],
        child: sprintId == null
            ? ChartEmpty(message: l10n.agileReportNoStartedSprint, icon: Icons.directions_run_rounded)
            : _Async(
                value: ref.watch(_burndownProvider((sprintId: sprintId, unit: _unit))),
                builder: (r) => BurnChart(report: r, mode: _burn),
              ),
      ),
      ReportCard(
        title: l10n.agileReportVelocity,
        child: _Async(value: ref.watch(_velocityProvider((boardId: boardId, unit: _unit))), builder: (r) => VelocityChart(report: r)),
      ),
      ReportCard(
        title: l10n.agileReportCumulativeFlow,
        child: _Async(value: ref.watch(_flowProvider(range)), builder: (r) => CumulativeFlowChart(report: r)),
      ),
      ReportCard(
        title: _lead ? l10n.agileLeadTime : l10n.agileCycleTime,
        controls: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: false, label: Text(l10n.agileCycleTime)),
              ButtonSegment(value: true, label: Text(l10n.agileLeadTime)),
            ],
            selected: {_lead},
            onSelectionChanged: (s) => setState(() => _lead = s.first),
          ),
        ],
        child: _Async(
          value: ref.watch(_cycleProvider(range)),
          builder: (r) => CycleTimeChart(distribution: _lead ? r.lead : r.cycle, lead: _lead),
        ),
      ),
      ReportCard(
        title: l10n.agileReportCreatedResolved,
        controls: [
          DropdownButton<String>(
            value: _grain,
            isDense: true,
            underline: const SizedBox.shrink(),
            items: [
              DropdownMenuItem(value: 'day', child: Text(l10n.agileGroupDay)),
              DropdownMenuItem(value: 'month', child: Text(ethiopian ? l10n.agileGroupEcMonth : l10n.agileGroupMonth)),
              DropdownMenuItem(value: 'quarter', child: Text(ethiopian ? l10n.agileGroupEfyQuarter : l10n.agileGroupQuarter)),
            ],
            onChanged: (v) => setState(() => _grain = v ?? _grain),
          ),
        ],
        child: _Async(
          value: ref.watch(_createdProvider((boardId: boardId, from: from, to: to, groupBy: _grain == 'day' ? null : _grain))),
          builder: (r) => CreatedResolvedChart(report: r),
        ),
      ),
    ];

    return RefreshIndicator(
      onRefresh: () async {
        refreshAgile(ref, boardId);
        ref.invalidate(_burndownProvider);
        ref.invalidate(_flowProvider);
        ref.invalidate(_cycleProvider);
        ref.invalidate(_createdProvider);
      },
      child: LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 2 : 1;
        const gap = DfSpacing.md;
        final width = (constraints.maxWidth - DfSpacing.md * 2 - gap * (columns - 1)) / columns;
        return ListView(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, DfSpacing.xxl),
          children: [
            Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(l10n.agileReportPeriod, style: Theme.of(context).textTheme.labelMedium),
              SegmentedButton<int>(
                key: const ValueKey('report-period'),
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [for (final d in reportPeriods) ButtonSegment(value: d, label: Text(l10n.agileLastDays(d)))],
                selected: {_days},
                onSelectionChanged: (s) => setState(() => _days = s.first),
              ),
              SegmentedButton<String>(
                key: const ValueKey('report-unit'),
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(value: 'points', label: Text(l10n.agileUnitPointsCap)),
                  ButtonSegment(value: 'count', label: Text(context.term.item.manyCap)),
                ],
                selected: {_unit},
                onSelectionChanged: (s) => setState(() => _unit = s.first),
              ),
            ]),
            const SizedBox(height: DfSpacing.md),
            Wrap(spacing: gap, runSpacing: gap, children: [
              for (final card in cards) SizedBox(width: width, child: card),
            ]),
          ],
        );
      }),
    );
  }
}

/// A titled chart card with optional controls.
class ReportCard extends StatelessWidget {
  const ReportCard({super.key, required this.title, required this.child, this.controls = const []});

  final String title;
  final Widget child;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) {
    return DfCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          spacing: DfSpacing.xs,
          runSpacing: DfSpacing.xxs,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ...controls,
          ],
        ),
        const SizedBox(height: DfSpacing.sm),
        child,
      ]),
    );
  }
}

class _Async<T> extends StatelessWidget {
  const _Async({required this.value, required this.builder});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => value.when(
        skipLoadingOnRefresh: true,
        loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
        error: (e, _) => ChartEmpty(message: '$e', icon: Icons.error_outline_rounded),
        data: builder,
      );
}

