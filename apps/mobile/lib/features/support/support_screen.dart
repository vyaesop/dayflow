import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/cell_editors.dart';
import '../../ui/layout/adaptive.dart';

List<({String question, String answer})> _faqs(AppLocalizations l10n) => [
      (question: l10n.supportFaqInviteQuestion, answer: l10n.supportFaqInviteAnswer),
      (question: l10n.supportFaqBoardTypesQuestion(l10n.term.board.one, l10n.term.board.oneCap), answer: l10n.supportFaqBoardTypesAnswer(l10n.term.board.many, l10n.term.board.manyCap, l10n.term.board.one, l10n.term.board.oneCap)),
      (question: l10n.supportFaqNotificationsQuestion, answer: l10n.supportFaqNotificationsAnswer(l10n.term.update.one, l10n.term.update.oneCap, l10n.term.item.one, l10n.term.item.oneCap)),
      (question: l10n.supportFaqMyWorkQuestion, answer: l10n.supportFaqMyWorkAnswer(l10n.term.item.one, l10n.term.item.oneCap, l10n.term.board.many, l10n.term.board.manyCap)),
      (question: l10n.supportFaqOfflineQuestion, answer: l10n.supportFaqOfflineAnswer(l10n.term.board.many, l10n.term.board.manyCap)),
      (question: l10n.supportFaqExportQuestion(l10n.term.board.one, l10n.term.board.oneCap), answer: l10n.supportFaqExportAnswer(l10n.term.board.one, l10n.term.board.oneCap, l10n.term.group.one, l10n.term.group.oneCap, l10n.term.item.one, l10n.term.item.oneCap)),
    ];

/// Support center: answers to the questions people actually hit, plus a
/// direct line to send feedback (delivered to the product team).
class SupportScreen extends ConsumerWidget {
  const SupportScreen({super.key});

  Future<void> _sendFeedback(BuildContext context) async {
    final l10n = context.l10n;
    final message = await promptForText(context, title: l10n.supportContactUs, hint: l10n.supportContactHint);
    if (message == null || message.isEmpty) return;
    try {
      await ApiClient.instance.post('/me/feedback', body: {'message': message});
      if (context.mounted) showDfToast(context, l10n.supportMessageSent);
    } on ApiException catch (e) {
      if (context.mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.supportTitle),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: DfMaxWidth(child: ListView(
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          Text(l10n.supportFaqHeader, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          DfCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final (index, faq) in _faqs(l10n).indexed) ...[
                if (index > 0) const Divider(height: 1),
                ExpansionTile(
                  title: Text(faq.question, style: text.titleSmall),
                  tilePadding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
                  childrenPadding: const EdgeInsets.fromLTRB(DfSpacing.md, 0, DfSpacing.md, DfSpacing.sm),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  children: [Text(faq.answer, style: text.bodySmall)],
                ),
              ],
            ]),
          ),
          const SizedBox(height: DfSpacing.md),
          Text(l10n.supportStillStuck, style: text.labelMedium),
          const SizedBox(height: DfSpacing.xs),
          DfCard(
            onTap: () => _sendFeedback(context),
            child: Row(children: [
              const Icon(Icons.support_agent_rounded, color: DfColors.primary),
              const SizedBox(width: DfSpacing.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l10n.supportContactUs, style: text.titleMedium),
                  Text(l10n.supportContactSubtitle, style: text.bodySmall),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: DfColors.textTertiary),
            ]),
          ),
        ],
      )),
    );
  }
}
