import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import 'column_types/money_types.dart' show formatMoney;
import 'view_engine.dart';

/// Footer under a group's items: one compact line per visible column that
/// has something to summarise (number sum, rating average, status battery,
/// checkbox count, distinct people, date range).
class SummaryFooter extends StatelessWidget {
  const SummaryFooter({super.key, required this.columns, required this.items});

  final List<BoardColumn> columns;
  final List<BoardItem> items;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    final locale = context.localeTag;
    for (final column in columns) {
      final summary = summarize(column, items, locale: locale);
      if (summary == null) continue;
      rows.add(_SummaryRow(column: column, summary: summary));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm, vertical: DfSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        border: Border(top: BorderSide(color: isDark ? DfColors.borderDark : DfColors.border)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.column, required this.summary});

  final BoardColumn column;
  final ColumnSummary summary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.labelSmall;
    final value = SummaryValue(column: column, summary: summary);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        SizedBox(
          width: 96,
          child: Text(column.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text),
        ),
        const SizedBox(width: DfSpacing.xs),
        Expanded(
          child: summary is StatusSummary ? value : Align(alignment: Alignment.centerLeft, child: value),
        ),
      ]),
    );
  }
}

/// The value half of a column summary ("Σ 1,240", "3/5", a status battery),
/// shared by the phone footer and the desktop grid's footer cells.
class SummaryValue extends StatelessWidget {
  const SummaryValue({super.key, required this.column, required this.summary});

  final BoardColumn column;
  final ColumnSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final strong = Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600);
    Text line(String value) => Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: strong);
    return switch (summary) {
      NumberSummary(:final formatted, :final mode) => line('${_modeLabel(l10n, mode)} $formatted'),
      RatingSummary(:final formatted) => line(formatted),
      CheckboxSummary(:final checked, :final total) =>
        line('${DfFormat.number(context, checked)}/${DfFormat.number(context, total)}'),
      PeopleSummary(:final distinct) => line(l10n.summaryFooterPeople(distinct)),
      DateRangeSummary(:final formatted) => line(formatted),
      CurrencySummary(:final totals, :final display) => line('Σ ${totals.map((t) => formatMoney(t.amount, t.currency, decimals: t.decimals, display: display, numberFormat: context.org.effective.numberFormat, locale: context.localeTag)).join(' · ')}'),
      StatusSummary() => StatusBattery(column: column, summary: summary as StatusSummary),
    };
  }

  String _modeLabel(AppLocalizations l10n, String mode) => switch (mode) {
        'avg' => l10n.summaryFooterAvg,
        'min' => l10n.summaryFooterMin,
        'max' => l10n.summaryFooterMax,
        'count' => '#',
        _ => 'Σ',
      };
}

/// Thin bar of label colours proportional to counts, with the done count.
class StatusBattery extends StatelessWidget {
  const StatusBattery({super.key, required this.column, required this.summary});

  final BoardColumn column;
  final StatusSummary summary;

  @override
  Widget build(BuildContext context) {
    final labels = column.statusLabels;
    final labelled = summary.counts.values.fold<int>(0, (s, c) => s + c);
    final unlabelled = summary.total - labelled;
    final done = summary.counts.entries
        .where((e) => labels.any((l) => l.id == e.key && l.isDone))
        .fold<int>(0, (s, e) => s + e.value);
    final text = Theme.of(context).textTheme.labelSmall;
    final l10n = context.l10n;

    return Tooltip(
      message: [
        for (final entry in summary.counts.entries)
          l10n.summaryFooterStatusCount(
            labels.where((l) => l.id == entry.key).firstOrNull?.label ?? entry.key,
            entry.value,
          ),
        if (unlabelled > 0) l10n.summaryFooterNoStatus(unlabelled),
      ].join('\n'),
      child: Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              child: Row(children: [
                for (final entry in summary.counts.entries)
                  Expanded(
                    flex: entry.value,
                    child: Container(
                      color: DfColors.token(labels.where((l) => l.id == entry.key).firstOrNull?.color ?? 'grey'),
                    ),
                  ),
                if (unlabelled > 0)
                  Expanded(
                    flex: unlabelled,
                    child: Container(color: DfColors.statusGrey.withValues(alpha: 0.5)),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: DfSpacing.xs),
        Flexible(
          child: Text(
            l10n.summaryFooterDone(done, summary.total),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}
