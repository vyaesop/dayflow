import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../l10n/locale_controller.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../../ui/widgets/df_text_field.dart';
import '../members/members_providers.dart';
import '../settings/settings_screen.dart' show accountRoleLabel;
import '../../ui/layout/adaptive.dart';

/// "More" tab — profile header, shortcuts, sign out.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final me = auth is SignedIn ? auth.me : null;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navMore), centerTitle: false, titleSpacing: DfSpacing.md),
      body: DfMaxWidth(child: ListView(
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          if (me != null)
            DfCard(
              child: Row(children: [
                DfAvatar(name: me.fullName, seed: me.id, imageUrl: me.avatarUrl, size: 48),
                const SizedBox(width: DfSpacing.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(me.fullName, style: text.titleMedium),
                    Text(me.email, style: text.bodySmall),
                    const SizedBox(height: DfSpacing.xxs),
                    Text(l10n.moreAccountRole(me.account.name, accountRoleLabel(l10n, me.account.role)), style: text.labelSmall),
                  ]),
                ),
              ]),
            ),
          const SizedBox(height: DfSpacing.md),
          _MoreTile(
            icon: Icons.insert_chart_outlined_rounded,
            label: l10n.navDashboards,
            onTap: () => context.push('/dashboards'),
          ),
          _MoreTile(
            icon: Icons.description_outlined,
            label: l10n.navDocuments,
            onTap: () => context.push('/documents'),
          ),
          _MoreTile(
            icon: Icons.dynamic_feed_rounded,
            label: l10n.moreUpdateFeed(context.term.update.one, context.term.update.oneCap),
            onTap: () => context.push('/feed'),
          ),
          _MoreTile(
            icon: Icons.search_rounded,
            label: l10n.navSearch,
            onTap: () => context.push('/search'),
          ),
          _MoreTile(
            icon: Icons.dashboard_customize_outlined,
            label: l10n.moreNewBoard(context.term.board.one),
            onTap: () => context.push('/boards-new'),
          ),
          _MoreTile(
            icon: Icons.settings_outlined,
            label: l10n.navSettings,
            onTap: () => context.push('/settings'),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: DfSpacing.xs),
            child: DfCard(padding: EdgeInsets.zero, child: const LanguageTile()),
          ),
          _MoreTile(
            icon: Icons.people_outline_rounded,
            label: l10n.moreMembers,
            onTap: () => context.push('/members'),
          ),
          _MoreTile(
            icon: Icons.archive_outlined,
            label: l10n.moreArchive,
            onTap: () => context.push('/archive'),
          ),
          _MoreTile(
            icon: Icons.mail_outline_rounded,
            label: l10n.moreAcceptInvite,
            onTap: () => _showAcceptInvite(context, ref),
          ),
          _MoreTile(
            icon: Icons.help_outline_rounded,
            label: l10n.supportTitle,
            onTap: () => context.push('/support'),
          ),
          const SizedBox(height: DfSpacing.md),
          DfButton(
            label: l10n.settingsLogOut,
            variant: DfButtonVariant.danger,
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      )),
    );
  }
}

/// Accepts an invitation by pasting its link or token.
///
/// The `/invite/:token` deep link is registered in the router, but a link can
/// also arrive as plain text (chat, email on another device), so pasting stays
/// available; the token is extracted from a full link or used verbatim.
void _showAcceptInvite(BuildContext context, WidgetRef ref) {
  final controller = TextEditingController();
  final l10n = context.l10n;
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.moreAcceptInvite, style: Theme.of(dialogContext).textTheme.titleMedium),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          l10n.moreAcceptInviteBody,
          style: Theme.of(dialogContext).textTheme.bodySmall,
        ),
        const SizedBox(height: DfSpacing.sm),
        DfTextField(controller: controller, hint: 'dayflow://invite/…', autofocus: true),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.commonCancel)),
        TextButton(
          onPressed: () async {
            final raw = controller.text.trim();
            final token = raw.contains('/') ? raw.split('/').last : raw;
            Navigator.pop(dialogContext);
            if (token.isEmpty) return;
            try {
              final result = await ref.read(membersRepositoryProvider).accept(token);
              final me = await ref.read(authRepositoryProvider).fetchMe();
              ref.read(authControllerProvider.notifier).updateMe(me);
              if (context.mounted) {
                showDfToast(context, l10n.moreJoinedAs(result.accountName, accountRoleLabel(l10n, result.role)));
              }
            } on ApiException catch (e) {
              if (context.mounted) {
                showDfToast(context, e.message, icon: Icons.error_outline_rounded);
              }
            }
          },
          child: Text(l10n.moreJoin),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: DfCard(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.sm),
        onTap: onTap,
        child: Row(children: [
          Icon(icon, size: 22, color: DfColors.textSecondary),
          const SizedBox(width: DfSpacing.sm),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
          const Icon(Icons.chevron_right_rounded, color: DfColors.textTertiary),
        ]),
      ),
    );
  }
}

