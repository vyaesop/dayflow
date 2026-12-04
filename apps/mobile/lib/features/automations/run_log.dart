import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import 'automation_builder.dart' show actionTypeLabel;
import 'automation_models.dart';

/// "Succeeded" / "Skipped — conditions not met" / …
String runStatusLabel(AppLocalizations l10n, AutomationRun run) {
  final status = switch (run.status) {
    'succeeded' => l10n.autoRunSucceeded,
    'failed' => l10n.autoRunFailed,
    'skipped' => l10n.autoRunSkipped,
    'stopped' => l10n.autoRunStopped,
    _ => l10n.autoRunRunning,
  };
  final reason = switch (run.reason) {
    'condition' => l10n.autoReasonCondition,
    'item_gone' => l10n.autoReasonItemGone(l10n.term.item.one, l10n.term.item.oneCap),
    'loop' => l10n.autoReasonLoop,
    'rate_limited' => l10n.autoReasonRateLimited,
    'creator_lost_access' => l10n.autoReasonCreatorLost,
    'invalid_config' => l10n.autoReasonInvalidConfig(l10n.term.board.one, l10n.term.board.oneCap),
    'board_inactive' => l10n.autoReasonBoardInactive(l10n.term.board.one, l10n.term.board.oneCap),
    'action_failed' || 'error' => l10n.autoReasonActionFailed,
    _ => null,
  };
  return reason == null ? status : '$status · $reason';
}

({IconData icon, Color color}) runStatusStyle(String status) => switch (status) {
      'succeeded' => (icon: Icons.check_circle_rounded, color: DfColors.success),
      'failed' => (icon: Icons.error_rounded, color: DfColors.danger),
      'skipped' => (icon: Icons.remove_circle_outline_rounded, color: DfColors.textTertiary),
      'stopped' => (icon: Icons.pan_tool_outlined, color: DfColors.statusAmber),
      _ => (icon: Icons.timelapse_rounded, color: DfColors.statusBlue),
    };

/// Runs of one rule ([ruleId]) or of the whole board ([ruleId] null). On
/// the board log every run is labelled with its rule's name.
class RunLogList extends ConsumerWidget {
  const RunLogList({super.key, required this.board, this.ruleId, this.ruleNames = const {}, this.padding});

  final BoardDetail board;
  final String? ruleId;
  final Map<String, String> ruleNames;
  final EdgeInsetsGeometry? padding;

  String get _key => ruleId == null ? 'board:${board.id}' : 'rule:$ruleId';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final runs = ref.watch(automationRunsProvider(_key));
    return runs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: TextButton.icon(
          onPressed: () => ref.invalidate(automationRunsProvider(_key)),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.commonTryAgain),
        ),
      ),
      data: (list) => RefreshIndicator(
        onRefresh: () => ref.refresh(automationRunsProvider(_key).future),
        child: list.isEmpty
            ? ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(DfSpacing.xl),
                  child: Text(l10n.autoRunsEmpty, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
                ),
              ])
            : ListView.separated(
                padding: padding ?? const EdgeInsets.symmetric(vertical: DfSpacing.xs),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) => RunTile(run: list[i], board: board, ruleName: ruleId == null ? ruleNames[list[i].automationId] : null),
              ),
      ),
    );
  }
}

class RunTile extends StatelessWidget {
  const RunTile({super.key, required this.run, required this.board, this.ruleName});

  final AutomationRun run;
  final BoardDetail board;
  final String? ruleName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final style = runStatusStyle(run.status);
    final item = run.itemId == null ? null : board.allItems.where((i) => i.id == run.itemId).firstOrNull;
    final itemText = run.itemId == null ? l10n.autoRunNoItem(context.term.item.one) : (item?.name ?? l10n.autoRunItemGone(context.term.item.one));
    return ExpansionTile(
      key: ValueKey('run-${run.id}'),
      leading: Icon(style.icon, color: style.color),
      title: Text(ruleName ?? runStatusLabel(l10n, run), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (ruleName != null) Text(runStatusLabel(l10n, run), style: text.bodySmall),
        Text(
          [itemText, if (run.startedAt != null) DfFormat.relative(context, run.startedAt!)].join(' · '),
          style: text.bodySmall,
        ),
        if (run.error != null)
          Text(run.error!, style: text.bodySmall?.copyWith(color: DfColors.danger), maxLines: 3, overflow: TextOverflow.ellipsis),
      ]),
      childrenPadding: const EdgeInsets.fromLTRB(DfSpacing.xxl, 0, DfSpacing.md, DfSpacing.sm),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (run.actions.isEmpty) Text(l10n.autoRunNoActions, style: text.bodySmall),
        for (final a in run.actions)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              Icon(a['ok'] == true ? Icons.check_rounded : Icons.close_rounded, size: 16, color: a['ok'] == true ? DfColors.success : DfColors.danger),
              const SizedBox(width: DfSpacing.xs),
              Expanded(
                child: Text(
                  '${(a['index'] as num? ?? 0) + 1}. ${actionTypeLabel(l10n, context.term, '${a['type']}')}'
                  '${a['error'] != null ? ' — ${a['error']}' : ''}',
                  style: text.bodySmall,
                ),
              ),
            ]),
          ),
        if (run.startedAt != null)
          Text(DfFormat.dateTime(context, run.startedAt!), style: text.labelSmall),
      ],
    );
  }
}
