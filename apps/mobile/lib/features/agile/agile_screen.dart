/// The board's agile hub: Backlog (sprints + ranked backlog), Releases and
/// Reports as tabs. Reached from the board menu and the view switcher;
/// hidden when the organisation turned the `agile` feature off.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/settings/org_settings.dart' show OrgFeature;
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../board/board_controller.dart';
import 'agile_repository.dart';
import 'backlog_view.dart';
import 'releases_view.dart';
import 'reports_view.dart';

/// Tabs of [AgileScreen], in order (`?tab=` values).
const agileTabs = ['backlog', 'releases', 'reports'];

class AgileScreen extends ConsumerWidget {
  const AgileScreen({super.key, required this.boardId, this.initialTab});

  final String boardId;
  final String? initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final board = ref.watch(boardControllerProvider(boardId));
    final settings = ref.watch(agileSettingsProvider(boardId));
    final enabled = context.featureOn(OrgFeature.agile);
    final canPop = GoRouter.maybeOf(context)?.canPop() ?? Navigator.of(context).canPop();
    final initial = agileTabs.indexOf(initialTab ?? '').clamp(0, agileTabs.length - 1);

    Widget body(Widget Function() build) {
      if (!enabled) return Center(child: Text(l10n.agileFeatureOff, textAlign: TextAlign.center));
      if (board.hasError) return Center(child: Text('${board.error}'));
      if (settings.hasError) return Center(child: Text('${settings.error}'));
      if (board.value == null || settings.value == null) return const Center(child: CircularProgressIndicator());
      return build();
    }

    return DefaultTabController(
      length: agileTabs.length,
      initialIndex: initial,
      child: Scaffold(
        appBar: AppBar(
          leading: canPop ? BackButton(onPressed: () => context.pop()) : null,
          centerTitle: false,
          titleSpacing: canPop ? 0 : DfSpacing.md,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(board.value?.name ?? l10n.agileTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(l10n.agileTitle, style: Theme.of(context).textTheme.labelSmall),
          ]),
          actions: [
            IconButton(
              icon: const Icon(Icons.table_rows_outlined),
              tooltip: l10n.boardTableViewTooltip,
              onPressed: () => context.pushReplacement('/boards/$boardId'),
            ),
            if (enabled && board.value?.canManage == true)
              IconButton(
                icon: const Icon(Icons.tune_rounded),
                tooltip: l10n.agileSetupTitle,
                onPressed: () => context.push('/boards/$boardId/agile/setup'),
              ),
          ],
          bottom: enabled
              ? TabBar(
                  isScrollable: false,
                  tabs: [
                    Tab(text: l10n.agileBacklog),
                    Tab(text: l10n.agileReleases),
                    Tab(text: l10n.agileReports),
                  ],
                )
              : null,
        ),
        body: body(() {
          final b = board.value!;
          final s = settings.value!;
          return TabBarView(children: [
            BacklogView(boardId: boardId, board: b, settings: s),
            ReleasesView(boardId: boardId, canEdit: b.canEdit),
            ReportsView(boardId: boardId),
          ]);
        }),
      ),
    );
  }
}
