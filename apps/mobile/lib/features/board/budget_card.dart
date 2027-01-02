import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_misc.dart';
import 'column_types/money_types.dart' show formatMoney, parseMoneyUnits;

/// Budget vs committed vs actual for one currency (exact decimal strings).
class BudgetTotals {
  const BudgetTotals({
    required this.currency,
    required this.budget,
    required this.committed,
    required this.actual,
    required this.available,
  });

  final String currency;
  final String budget;
  final String committed;
  final String actual;
  final String available;

  bool get overBudget => (parseMoneyUnits(available) ?? BigInt.zero).isNegative;

  /// committed + actual as a share of budget (0 when there is no budget).
  double get usedShare {
    final b = parseMoneyUnits(budget) ?? BigInt.zero;
    if (b <= BigInt.zero) return 0;
    final used = (parseMoneyUnits(committed) ?? BigInt.zero) + (parseMoneyUnits(actual) ?? BigInt.zero);
    return (used / b).clamp(0, 1).toDouble();
  }

  int get decimals {
    final dot = budget.indexOf('.');
    return dot < 0 ? 0 : budget.length - dot - 1;
  }

  factory BudgetTotals.fromJson(Map<String, dynamic> json) => BudgetTotals(
        currency: json['currency'] as String? ?? '',
        budget: json['budget'] as String? ?? '0',
        committed: json['committed'] as String? ?? '0',
        actual: json['actual'] as String? ?? '0',
        available: json['available'] as String? ?? '0',
      );
}

/// `GET /v1/boards/:id/budget-summary`.
class BudgetSummary {
  const BudgetSummary({required this.totals, required this.groups, this.columnCount = 0});

  final List<BudgetTotals> totals;
  final List<({String title, List<BudgetTotals> totals})> groups;
  final int columnCount;

  factory BudgetSummary.fromJson(Map<String, dynamic> json) {
    List<BudgetTotals> list(Object? raw) => [
          for (final t in raw as List<dynamic>? ?? const [])
            if (t is Map<String, dynamic>) BudgetTotals.fromJson(t),
        ];
    return BudgetSummary(
      totals: list(json['totals']),
      groups: [
        for (final g in json['groups'] as List<dynamic>? ?? const [])
          if (g is Map<String, dynamic>) (title: g['title'] as String? ?? '', totals: list(g['totals'])),
      ],
      columnCount: (json['columns'] as List<dynamic>? ?? const []).length,
    );
  }
}

final budgetSummaryLoaderProvider = Provider<Future<BudgetSummary> Function(String boardId)>(
  (ref) => (boardId) async => BudgetSummary.fromJson(await ApiClient.instance.get('/boards/$boardId/budget-summary')),
);

final budgetSummaryProvider = FutureProvider.autoDispose.family<BudgetSummary, String>(
  (ref, boardId) => ref.read(budgetSummaryLoaderProvider)(boardId),
);

/// Whether the board has currency columns marked for budget reporting.
bool boardHasBudgetColumns(BoardDetail board) =>
    board.columns.any((c) => c.type == 'currency' && c.settings['budgetRole'] is String);

/// Dashboard widget: budget, committed, actual and available per currency,
/// for the board and per group (server-side exact sums).
class BudgetCard extends ConsumerWidget {
  const BudgetCard({super.key, required this.boardId});

  final String boardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final summary = ref.watch(budgetSummaryProvider(boardId));
    String money(String amount, BudgetTotals t) => formatMoney(
          amount,
          t.currency,
          decimals: t.decimals,
          numberFormat: context.org.effective.numberFormat,
          locale: context.localeTag,
        );

    Widget totalsBlock(BudgetTotals t, {bool compact = false}) => Padding(
          padding: const EdgeInsets.only(bottom: DfSpacing.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(t.currency, style: text.labelMedium),
              const Spacer(),
              Text(
                '${l10n.budgetAvailable} ${money(t.available, t)}',
                style: text.titleSmall?.copyWith(color: t.overBudget ? DfColors.danger : null),
              ),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: t.usedShare,
                minHeight: compact ? 4 : 8,
                color: t.overBudget ? DfColors.danger : DfColors.success,
              ),
            ),
            if (!compact) ...[
              const SizedBox(height: 4),
              Wrap(spacing: DfSpacing.md, children: [
                Text('${l10n.budgetRoleBudget} ${money(t.budget, t)}', style: text.labelSmall),
                Text('${l10n.budgetRoleCommitted} ${money(t.committed, t)}', style: text.labelSmall),
                Text('${l10n.budgetRoleActual} ${money(t.actual, t)}', style: text.labelSmall),
              ]),
            ],
          ]),
        );

    return DfCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.budgetRoleBudget, style: text.titleSmall),
        const SizedBox(height: DfSpacing.sm),
        summary.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('$e', style: text.bodySmall),
          data: (s) {
            if (s.totals.isEmpty) return Text(l10n.budgetEmpty, style: text.bodySmall);
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final t in s.totals) totalsBlock(t),
              if (s.groups.where((g) => g.totals.isNotEmpty).length > 1) ...[
                Text(l10n.budgetPerGroup(context.term.group.one), style: text.labelMedium),
                const SizedBox(height: DfSpacing.xs),
                for (final g in s.groups.where((g) => g.totals.isNotEmpty)) ...[
                  Text(g.title, style: text.bodySmall),
                  for (final t in g.totals) totalsBlock(t, compact: true),
                ],
              ],
            ]);
          },
        ),
      ]),
    );
  }
}
