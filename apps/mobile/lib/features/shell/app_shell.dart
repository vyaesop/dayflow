import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/breakpoints.dart';
import '../../ui/layout/keyboard.dart';
import '../../ui/widgets/df_avatar.dart';
import '../../ui/widgets/df_logo.dart';
import '../home/home_providers.dart';
import '../offline/sync_status.dart';
import '../workspaces/workspace_api.dart' show WorkspaceTree;
import '../workspaces/workspace_sheets.dart';
import 'app_shortcuts.dart';
import 'home_shell.dart';

/// Whether the desktop sidebar is collapsed to icons. Session-scoped.
final sidebarCollapsedProvider = StateProvider<bool>((ref) => false);

/// A primary destination shown in the rail and the sidebar.
class ShellDestination {
  const ShellDestination({
    required this.path,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.alsoMatches = const [],
  });

  final String path;
  final IconData icon;
  final IconData selectedIcon;
  /// Built per context so organisation nouns (context.term) apply.
  final String Function(BuildContext context) label;

  /// Other path prefixes that highlight this destination.
  final List<String> alsoMatches;

  bool matches(String location) =>
      location == path ||
      location.startsWith('$path/') ||
      alsoMatches.any((p) => location == p || location.startsWith('$p/') || location.startsWith('$p?'));
}

final shellDestinations = <ShellDestination>[
  ShellDestination(
    path: '/home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: (c) => c.l10n.navHome,
  ),
  ShellDestination(
    path: '/my-work',
    icon: Icons.work_outline_rounded,
    selectedIcon: Icons.work_rounded,
    label: (c) => c.l10n.navMyWork,
  ),
  ShellDestination(
    path: '/dashboards',
    icon: Icons.insert_chart_outlined_rounded,
    selectedIcon: Icons.insert_chart_rounded,
    label: (c) => c.l10n.navDashboards,
  ),
  ShellDestination(
    path: '/documents',
    icon: Icons.description_outlined,
    selectedIcon: Icons.description_rounded,
    label: (c) => c.l10n.navDocuments,
  ),
  ShellDestination(
    path: '/notifications',
    icon: Icons.notifications_none_rounded,
    selectedIcon: Icons.notifications_rounded,
    label: (c) => c.l10n.navNotifications,
  ),
  ShellDestination(
    path: '/search',
    icon: Icons.search_rounded,
    selectedIcon: Icons.search_rounded,
    label: (c) => c.l10n.navSearch,
  ),
  ShellDestination(
    path: '/feed',
    icon: Icons.dynamic_feed_outlined,
    selectedIcon: Icons.dynamic_feed_rounded,
    label: (c) => c.l10n.navUpdateFeed(c.term.update.one, c.term.update.many, c.term.update.oneCap),
  ),
];

final _moreDestination = ShellDestination(
  path: '/more',
  icon: Icons.more_horiz_rounded,
  selectedIcon: Icons.more_horiz_rounded,
  label: (c) => c.l10n.navMore,
  alsoMatches: const ['/members', '/support', '/archive'],
);

final _adminDestination = ShellDestination(
  path: '/admin',
  icon: Icons.admin_panel_settings_outlined,
  selectedIcon: Icons.admin_panel_settings_rounded,
  label: (c) => c.l10n.admTitle,
);

final _settingsDestination = ShellDestination(
  path: '/settings',
  icon: Icons.settings_outlined,
  selectedIcon: Icons.settings_rounded,
  label: (c) => c.l10n.navSettings,
);

/// Chrome around every signed-in page, chosen by window size:
///  - compact: nothing extra — the tab pages bring their own bottom bar and
///    other pages are full-screen, exactly as on phones;
///  - medium: a [NavigationRail];
///  - expanded: a collapsible sidebar (destinations, favorites, workspaces
///    and their boards) and a top bar with search, shortcuts and profile.
/// Keyboard shortcuts ([AppShortcuts]) are active at every size.
class AdaptiveAppShell extends StatelessWidget {
  const AdaptiveAppShell({super.key, required this.location, required this.child});

  /// Current router location (path), used to highlight destinations.
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = DfWindowSize.of(context);
    // Offline / pending-sync banner above every signed-in page.
    final child = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const OfflineBanner(),
      Expanded(child: this.child),
    ]);
    if (size.isCompact) return AppShortcuts(child: child);

    // Pages pushed imperatively (a board opened from Home) do not always
    // rebuild the shell with a new location, so follow the router directly.
    final delegate = GoRouter.maybeOf(context)?.routerDelegate;
    Widget chrome(String location) => size.isMedium
        ? _RailLayout(location: location, child: child)
        : _SidebarLayout(location: location, child: child);
    return AppShortcuts(
      child: delegate == null
          ? chrome(location)
          : ListenableBuilder(
              listenable: delegate,
              builder: (context, _) => chrome(delegate.currentConfiguration.uri.path),
            ),
    );
  }
}

/// Gives the page its own semantics container. Routes block the semantics of
/// everything painted before them in their container; without this boundary
/// the sidebar, rail and top bar (painted first) vanish for screen readers.
class _ContentSemantics extends StatelessWidget {
  const _ContentSemantics({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(container: true, explicitChildNodes: true, child: child);
}

/// Navigates to a top-level destination. Wide layouts have persistent
/// navigation, so destinations replace the stack instead of piling up.
void goToDestination(BuildContext context, String path) => context.go(path);

// ---------------------------------------------------------------------- rail

class _RailLayout extends StatelessWidget {
  const _RailLayout({required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final destinations = [...shellDestinations, _moreDestination];
    final selected = destinations.indexWhere((d) => d.matches(location));

    return Scaffold(
      body: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(children: [
          FocusTraversalOrder(
            order: const NumericFocusOrder(1),
            child: FocusTraversalGroup(
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                label: l10n.shellNavigation,
                child: LayoutBuilder(
                  // The rail scrolls when large text or a short window
                  // would otherwise overflow it.
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: constraints.maxHeight),
                      child: IntrinsicHeight(
                        child: NavigationRail(
                          key: const ValueKey('shell-rail'),
                          backgroundColor: isDark ? DfColors.surfaceDark : DfColors.surface,
                          selectedIndex: selected < 0 ? null : selected,
                          labelType: NavigationRailLabelType.all,
                          indicatorColor: isDark ? DfColors.primary.withValues(alpha: 0.22) : DfColors.primarySubtle,
                          selectedIconTheme: const IconThemeData(color: DfColors.primary),
                          leading: Padding(
                            padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
                            child: FloatingActionButton.small(
                              heroTag: 'shell-create',
                              tooltip: l10n.shellCreate,
                              elevation: 0,
                              backgroundColor: DfColors.primary,
                              foregroundColor: Colors.white,
                              onPressed: () => showCreateSheet(context),
                              child: const Icon(Icons.add_rounded),
                            ),
                          ),
                          onDestinationSelected: (index) => goToDestination(context, destinations[index].path),
                          destinations: [
                            for (final d in destinations)
                              NavigationRailDestination(
                                icon: Icon(d.icon),
                                selectedIcon: Icon(d.selectedIcon),
                                label: Text(d.label(context)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          VerticalDivider(width: 1, color: isDark ? DfColors.borderDark : DfColors.border),
          Expanded(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(2),
              child: FocusTraversalGroup(child: _ContentSemantics(child: child)),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------- sidebar

class _SidebarLayout extends ConsumerWidget {
  const _SidebarLayout({required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? DfColors.borderDark : DfColors.border;
    // Top bar first, then the sidebar, then the page — the order people read
    // the screen in, regardless of how the Row lays them out.
    return Scaffold(
      body: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FocusTraversalOrder(
            order: const NumericFocusOrder(2),
            child: FocusTraversalGroup(child: DfSidebar(location: location)),
          ),
          VerticalDivider(width: 1, color: border),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: FocusTraversalGroup(child: const _TopBar()),
              ),
              Expanded(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(3),
                  child: FocusTraversalGroup(child: _ContentSemantics(child: child)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The desktop sidebar: destinations, favorites, workspaces with their
/// boards, settings. Collapses to an icon strip.
class DfSidebar extends ConsumerWidget {
  const DfSidebar({super.key, required this.location});

  static const expandedWidth = 256.0;
  static const collapsedWidth = 72.0;

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final collapsed = ref.watch(sidebarCollapsedProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final workspaces = ref.watch(workspacesProvider);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.shellNavigation,
      child: AnimatedContainer(
        key: const ValueKey('shell-sidebar'),
        duration: DfMotion.expressiveShort,
        curve: DfMotion.transition,
        width: collapsed ? collapsedWidth : expandedWidth,
        color: isDark ? DfColors.surfaceDark : DfColors.surface,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Brand + collapse toggle.
          SizedBox(
            height: 56,
            child: Row(children: [
              const SizedBox(width: DfSpacing.md + 4),
              DfOrgLogo(logoUrl: context.org.branding.logoUrl, size: 24),
              if (!collapsed) ...[
                const SizedBox(width: DfSpacing.xs),
                Expanded(
                  child: Text(context.org.branding.displayName ?? l10n.appTitle, maxLines: 1, overflow: TextOverflow.clip, style: text.titleMedium),
                ),
              ] else
                const Spacer(),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm),
            child: _SidebarTile(
              key: const ValueKey('sidebar-new-board'),
              icon: Icons.add_rounded,
              label: l10n.shellNewBoard(context.term.board.one),
              collapsed: collapsed,
              emphasized: true,
              onTap: () => context.push('/boards-new'),
            ),
          ),
          const SizedBox(height: DfSpacing.xs),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm),
              children: [
                for (final d in shellDestinations)
                  _SidebarTile(
                    key: ValueKey('sidebar-${d.path}'),
                    icon: d.matches(location) ? d.selectedIcon : d.icon,
                    label: d.label(context),
                    collapsed: collapsed,
                    selected: d.matches(location),
                    onTap: () => goToDestination(context, d.path),
                  ),
                if (!collapsed)
                  ...workspaces.maybeWhen(
                    data: (list) => _boardSections(context, list),
                    orElse: () => const <Widget>[],
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? DfColors.borderDark : DfColors.border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm, vertical: DfSpacing.xs),
            child: Column(children: [
              for (final d in [
                _settingsDestination,
                if (ref.watch(authControllerProvider.select((s) => s is SignedIn && s.me.account.role == 'admin'))) _adminDestination,
                _moreDestination,
              ])
                _SidebarTile(
                  key: ValueKey('sidebar-${d.path}'),
                  icon: d.matches(location) ? d.selectedIcon : d.icon,
                  label: d.label(context),
                  collapsed: collapsed,
                  selected: d.matches(location),
                  onTap: () => goToDestination(context, d.path),
                ),
              _SidebarTile(
                key: const ValueKey('sidebar-collapse'),
                icon: collapsed ? Icons.keyboard_double_arrow_right_rounded : Icons.keyboard_double_arrow_left_rounded,
                label: collapsed ? l10n.shellSidebarExpand : l10n.shellSidebarCollapse,
                collapsed: collapsed,
                onTap: () => ref.read(sidebarCollapsedProvider.notifier).state = !collapsed,
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  List<Widget> _boardSections(BuildContext context, List<WorkspaceSummary> workspaces) {
    final l10n = context.l10n;
    final favorites = [
      for (final w in workspaces)
        for (final b in w.boards)
          if (b.isFavorite) b,
    ];
    return [
      if (favorites.isNotEmpty) ...[
        _SectionLabel(l10n.navFavorites),
        for (final board in favorites) _BoardTile(board: board, location: location, keyPrefix: 'fav'),
      ],
      Row(children: [
        Expanded(child: _SectionLabel(l10n.navWorkspaces(context.term.workspace.manyCap))),
        const Padding(
          padding: EdgeInsets.only(top: DfSpacing.sm),
          child: CreateWorkspaceButton(key: ValueKey('sidebar-ws-create'), iconSize: 16),
        ),
      ]),
      for (final workspace in workspaces) _WorkspaceSection(workspace: workspace, location: location),
    ];
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(DfSpacing.sm, DfSpacing.md, DfSpacing.sm, DfSpacing.xxs),
      child: Semantics(
        header: true,
        child: Text(label.toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }
}

class _WorkspaceSection extends StatefulWidget {
  const _WorkspaceSection({required this.workspace, required this.location});

  final WorkspaceSummary workspace;
  final String location;

  @override
  State<_WorkspaceSection> createState() => _WorkspaceSectionState();
}

class _WorkspaceSectionState extends State<_WorkspaceSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: _SidebarTile(
            key: ValueKey('sidebar-workspace-${workspace.id}'),
            icon: _open ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
            label: workspace.name,
            collapsed: false,
            expanded: _open,
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        ClosedWorkspaceBadge(workspace: workspace),
        WorkspaceMenuButton(workspace: workspace, iconSize: 16),
      ]),
      AnimatedSize(
        duration: DfMotion.expressiveShort,
        curve: DfMotion.enter,
        alignment: Alignment.topCenter,
        child: !_open
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(left: DfSpacing.sm),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (workspace.boards.isEmpty && workspace.folders.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(DfSpacing.sm + 4, DfSpacing.xxs, DfSpacing.sm, DfSpacing.xs),
                      child: Text(context.l10n.shellNoBoards(context.term.board.many), style: Theme.of(context).textTheme.bodySmall),
                    ),
                  for (final folder in workspace.topFolders)
                    _FolderSection(workspace: workspace, folder: folder, location: widget.location),
                  for (final board in workspace.boardsIn(null))
                    _BoardTile(board: board, location: widget.location, keyPrefix: 'ws'),
                ]),
              ),
      ),
    ]);
  }
}

/// A folder in the sidebar: its sub-folders (one level) and boards.
class _FolderSection extends StatefulWidget {
  const _FolderSection({required this.workspace, required this.folder, required this.location});

  final WorkspaceSummary workspace;
  final WorkspaceFolder folder;
  final String location;

  @override
  State<_FolderSection> createState() => _FolderSectionState();
}

class _FolderSectionState extends State<_FolderSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final workspace = widget.workspace;
    final folder = widget.folder;
    final subfolders = workspace.subfolders(folder.id);
    final boards = workspace.boardsIn(folder.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: _SidebarTile(
            key: ValueKey('sidebar-folder-${folder.id}'),
            icon: _open ? Icons.folder_open_outlined : Icons.folder_outlined,
            label: folder.name,
            collapsed: false,
            dense: true,
            expanded: _open,
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        FolderMenuButton(workspace: workspace, folder: folder),
      ]),
      if (_open)
        Padding(
          padding: const EdgeInsets.only(left: DfSpacing.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final sub in subfolders) _FolderSection(workspace: workspace, folder: sub, location: widget.location),
            for (final board in boards) _BoardTile(board: board, location: widget.location, keyPrefix: 'ws'),
            if (subfolders.isEmpty && boards.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(DfSpacing.sm + 4, DfSpacing.xxs, DfSpacing.sm, DfSpacing.xs),
                child: Text(context.l10n.wsFolderEmpty, style: Theme.of(context).textTheme.bodySmall),
              ),
          ]),
        ),
    ]);
  }
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({required this.board, required this.location, required this.keyPrefix});

  final BoardSummary board;
  final String location;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final path = '/boards/${board.id}';
    final selected = location == path || location.startsWith('$path/');
    return Row(children: [
      Expanded(
        child: _SidebarTile(
          key: ValueKey('sidebar-$keyPrefix-board-${board.id}'),
          icon: switch (board.type) {
            'private' => Icons.lock_outline_rounded,
            'shareable' => Icons.link_rounded,
            _ => Icons.grid_view_rounded,
          },
          label: board.name,
          collapsed: false,
          selected: selected,
          dense: true,
          onTap: () => context.go(path),
        ),
      ),
      BoardRowMenuButton(board: board, keyPrefix: keyPrefix),
    ]);
  }
}

/// One sidebar row: icon + label, a tooltip when collapsed, hover/selected
/// fills, ≥ 40px tall and growing with the text scale.
class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    super.key,
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.onTap,
    this.selected = false,
    this.emphasized = false,
    this.dense = false,
    this.expanded,
  });

  final IconData icon;
  final String label;
  final bool collapsed;
  final bool selected;
  final bool emphasized;
  final bool dense;

  /// Non-null for disclosure rows (workspaces).
  final bool? expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final fg = selected || emphasized ? DfColors.primary : (isDark ? DfColors.textPrimaryDark : DfColors.textPrimary);
    final bg = selected
        ? (isDark ? DfColors.primary.withValues(alpha: 0.22) : DfColors.primarySubtle)
        : Colors.transparent;

    Widget tile = Material(
      color: bg,
      borderRadius: BorderRadius.circular(DfRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DfRadius.sm),
        hoverColor: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: dense ? 36 : 40),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : DfSpacing.sm, vertical: DfSpacing.xxs),
            child: Row(
              mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Icon(icon, size: dense ? 18 : 20, color: selected || emphasized ? DfColors.primary : DfColors.textSecondary),
                if (!collapsed) ...[
                  const SizedBox(width: DfSpacing.sm),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (dense ? text.bodyMedium : text.titleSmall)?.copyWith(color: fg),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    tile = Semantics(
      container: true,
      button: true,
      selected: selected,
      expanded: expanded,
      label: label,
      excludeSemantics: true,
      child: tile,
    );
    if (collapsed) {
      tile = Tooltip(message: label, waitDuration: DfMotion.expressiveLong, excludeFromSemantics: true, child: tile);
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 1), child: tile);
  }
}

// ------------------------------------------------------------------- top bar

class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final me = auth is SignedIn ? auth.me : null;

    return Container(
      key: const ValueKey('shell-top-bar'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceDark : DfColors.surface,
        border: Border(bottom: BorderSide(color: isDark ? DfColors.borderDark : DfColors.border)),
      ),
      child: Row(children: [
        // Search field look-alike: opens the search page (also `/`, Ctrl/Cmd+K).
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Semantics(
              button: true,
              label: l10n.shellSearchHint,
              excludeSemantics: true,
              child: Material(
                color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
                borderRadius: BorderRadius.circular(DfRadius.pill),
                child: InkWell(
                  key: const ValueKey('top-bar-search'),
                  borderRadius: BorderRadius.circular(DfRadius.pill),
                  onTap: () => AppShortcuts.openSearch(context),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm, vertical: DfSpacing.xxs),
                      child: Row(children: [
                        const Icon(Icons.search_rounded, size: 18, color: DfColors.textTertiary),
                        const SizedBox(width: DfSpacing.xs),
                        Expanded(
                          child: Text(
                            l10n.shellSearchHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(color: DfColors.textTertiary),
                          ),
                        ),
                        Text('$primaryModifierLabel K', style: text.labelSmall),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
        const SyncStatusButton(),
        IconButton(
          key: const ValueKey('top-bar-shortcuts'),
          icon: const Icon(Icons.keyboard_outlined),
          tooltip: l10n.shortcutsTitle,
          onPressed: () => showShortcutsSheet(context),
        ),
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded),
          tooltip: l10n.navNotifications,
          onPressed: () => goToDestination(context, '/notifications'),
        ),
        const SizedBox(width: DfSpacing.xxs),
        if (me != null)
          Tooltip(
            message: l10n.shellProfileTooltip,
            child: Semantics(
              button: true,
              label: l10n.shellProfileTooltip,
              excludeSemantics: true,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => goToDestination(context, '/settings'),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: DfAvatar(name: me.fullName, seed: me.id, imageUrl: me.avatarUrl, size: 32),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
