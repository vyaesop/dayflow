import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/breakpoints.dart';

/// The four tab branches. On compact windows this is the bottom-tab shell
/// (Home · My Work · Notifications · More) with the global FAB; on wider
/// windows the surrounding [AdaptiveAppShell] supplies a rail or sidebar, so
/// this shows the active branch alone.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    if (DfWindowSize.of(context).isWide) return navigationShell;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = context.l10n;
    return Scaffold(
      body: navigationShell,
      floatingActionButton: navigationShell.currentIndex == 0
          ? FloatingActionButton(
              onPressed: () => showCreateSheet(context),
              tooltip: l10n.shellCreate,
              backgroundColor: DfColors.primary,
              foregroundColor: Colors.white,
              elevation: 3,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 28),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? DfColors.surfaceDark : Colors.white,
          border: Border(top: BorderSide(color: isDark ? DfColors.borderDark : DfColors.border)),
        ),
        child: NavigationBar(
          height: 64,
          backgroundColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          selectedIndex: navigationShell.currentIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded, color: DfColors.primary),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.work_outline_rounded),
              selectedIcon: const Icon(Icons.work_rounded, color: DfColors.primary),
              label: l10n.navMyWork,
            ),
            NavigationDestination(
              icon: const Icon(Icons.notifications_none_rounded),
              selectedIcon: const Icon(Icons.notifications_rounded, color: DfColors.primary),
              label: l10n.navNotifications,
            ),
            NavigationDestination(
              icon: const Icon(Icons.more_horiz_rounded),
              selectedIcon: const Icon(Icons.more_horiz_rounded, color: DfColors.primary),
              label: l10n.navMore,
            ),
          ],
        ),
      ),
    );
  }
}

/// "New board / Search" sheet behind the Home FAB and the rail's create button.
void showCreateSheet(BuildContext context) {
  final l10n = context.l10n;
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: DfSpacing.sm),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: DfSpacing.sm),
            decoration: BoxDecoration(
              color: DfColors.borderStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard_customize_outlined, color: DfColors.primary),
            title: Text(l10n.shellNewBoard(context.term.board.one)),
            subtitle: Text(l10n.shellNewBoardSubtitle),
            onTap: () {
              Navigator.pop(sheetContext);
              context.push('/boards-new');
            },
          ),
          ListTile(
            leading: const Icon(Icons.search_rounded, color: DfColors.primary),
            title: Text(l10n.navSearch),
            subtitle: Text(l10n.shellSearchSubtitle(context.term.board.many, context.term.item.many)),
            onTap: () {
              Navigator.pop(sheetContext);
              context.push('/search');
            },
          ),
        ]),
      ),
    ),
  );
}
