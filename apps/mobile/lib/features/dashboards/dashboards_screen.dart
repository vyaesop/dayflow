import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/cell_editors.dart' show promptForText;
import 'dashboard_models.dart';
import 'dashboard_widgets.dart';
import 'widget_editor_sheet.dart';

/// Every dashboard the person can open: their own and the shared ones.
class DashboardsScreen extends ConsumerWidget {
  const DashboardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final state = ref.watch(dashboardsProvider);
    final auth = ref.watch(authControllerProvider);
    final role = auth is SignedIn ? auth.me.account.role : 'viewer';
    final canCreate = role == 'admin' || role == 'member';

    Future<void> create() async {
      final name = await promptForText(context, title: l10n.dashNew, hint: l10n.boardFieldName);
      if (name == null || name.trim().isEmpty) return;
      try {
        final created = await ref.read(dashboardsApiProvider).create(name.trim());
        ref.invalidate(dashboardsProvider);
        if (context.mounted) context.push('/dashboards/${created.id}');
      } catch (e) {
        if (context.mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navDashboards),
        actions: [
          if (canCreate) IconButton(icon: const Icon(Icons.add_rounded), tooltip: l10n.dashNew, onPressed: create),
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _Failed(error: error, onRetry: () => ref.invalidate(dashboardsProvider)),
        data: (dashboards) => dashboards.isEmpty
            ? _Empty(
                title: l10n.dashEmptyTitle,
                body: l10n.dashEmptyBody(context.term.board.many),
                action: canCreate ? DfButton(label: l10n.dashNew, expand: false, onPressed: create) : null,
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(dashboardsProvider.future),
                child: DfMaxWidth(
                  child: ListView(padding: const EdgeInsets.all(DfSpacing.md), children: [
                    for (final d in dashboards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: DfSpacing.xs),
                        child: DfCard(
                          onTap: () => context.push('/dashboards/${d.id}'),
                          child: Row(children: [
                            const Icon(Icons.insert_chart_outlined_rounded, color: DfColors.primary),
                            const SizedBox(width: DfSpacing.sm),
                            Expanded(child: Text(d.name, style: text.titleSmall)),
                            if (d.isShared)
                              Tooltip(
                                message: l10n.dashShared,
                                child: const Icon(Icons.groups_outlined, size: 18, color: DfColors.textTertiary),
                              ),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
      ),
    );
  }
}

class DashboardDetailScreen extends ConsumerWidget {
  const DashboardDetailScreen({super.key, required this.dashboardId});

  final String dashboardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(dashboardProvider(dashboardId));
    final data = ref.watch(dashboardDataProvider(dashboardId));
    final dashboard = state.value;
    final api = ref.read(dashboardsApiProvider);

    Future<void> guard(Future<void> Function() action) async {
      try {
        await action();
      } catch (e) {
        if (context.mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
      }
    }

    void reload() {
      ref.invalidate(dashboardProvider(dashboardId));
      ref.invalidate(dashboardDataProvider(dashboardId));
      ref.invalidate(dashboardsProvider);
    }

    Future<void> save({String? name, bool? isShared, List<DashboardWidgetConfig>? widgets}) => guard(() async {
          await api.update(dashboardId, name: name, isShared: isShared, widgets: widgets);
          reload();
        });

    Future<void> editWidget(Dashboard d, [DashboardWidgetConfig? current]) async {
      final edited = await showWidgetEditor(context, current: current);
      if (edited == null) return;
      await save(widgets: [
        for (final w in d.widgets) w.id == edited.id ? edited : w,
        if (current == null) edited,
      ]);
    }

    Future<void> rename(Dashboard d) async {
      final name = await promptForText(context, title: l10n.commonRename, initial: d.name);
      if (name != null && name.trim().isNotEmpty) await save(name: name.trim());
    }

    Future<void> delete(Dashboard d) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.dashDeleteTitle(d.name)),
          content: Text(l10n.dashDeleteBody(context.term.board.many)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
            TextButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.commonDelete)),
          ],
        ),
      );
      if (confirmed != true) return;
      await guard(() async {
        await api.delete(dashboardId);
        ref.invalidate(dashboardsProvider);
        if (context.mounted) context.canPop() ? context.pop() : context.go('/dashboards');
      });
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/dashboards')),
        title: Text(dashboard?.name ?? l10n.navDashboards, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), tooltip: l10n.dashRefresh, onPressed: reload),
          if (dashboard != null && dashboard.canEdit) ...[
            IconButton(
              key: const Key('dashboard-add-widget'),
              icon: const Icon(Icons.add_rounded),
              tooltip: l10n.dashAddWidget,
              onPressed: () => editWidget(dashboard),
            ),
            PopupMenuButton<String>(
              onSelected: (action) => switch (action) {
                'rename' => rename(dashboard),
                'share' => save(isShared: !dashboard.isShared),
                _ => delete(dashboard),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(l10n.commonRename)),
                CheckedPopupMenuItem(value: 'share', checked: dashboard.isShared, child: Text(l10n.dashShare)),
                PopupMenuItem(value: 'delete', child: Text(l10n.commonDelete)),
              ],
            ),
          ],
        ],
      ),
      body: state.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _Failed(error: error, onRetry: reload),
        data: (d) {
          if (d.widgets.isEmpty) {
            return _Empty(
              title: l10n.dashNoWidgetsTitle,
              body: l10n.dashNoWidgetsBody(context.term.board.many),
              action: d.canEdit
                  ? DfButton(label: l10n.dashAddWidget, expand: false, onPressed: () => editWidget(d))
                  : null,
            );
          }
          if (data.hasError && !data.hasValue) return _Failed(error: data.error!, onRetry: reload);
          return RefreshIndicator(
            onRefresh: () => ref.refresh(dashboardDataProvider(dashboardId).future),
            child: LayoutBuilder(builder: (context, constraints) {
              final inner = constraints.maxWidth - DfSpacing.md * 2;
              final half = constraints.maxWidth >= 700 ? (inner - DfSpacing.sm) / 2 : inner;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(DfSpacing.md),
                child: Wrap(spacing: DfSpacing.sm, runSpacing: DfSpacing.sm, children: [
                  for (final (i, w) in d.widgets.indexed)
                    SizedBox(
                      width: w.size == 'full' ? inner : half,
                      child: DashboardWidgetCard(
                        key: Key('dashboard-widget-${w.id}'),
                        config: w,
                        data: data.value?[w.id],
                        error: data.isLoading ? null : data.error,
                        menu: d.canEdit
                            ? _WidgetMenu(
                                first: i == 0,
                                last: i == d.widgets.length - 1,
                                onSelected: (action) => switch (action) {
                                  'edit' => editWidget(d, w),
                                  'up' => save(widgets: _moved(d.widgets, i, i - 1)),
                                  'down' => save(widgets: _moved(d.widgets, i, i + 1)),
                                  _ => save(widgets: [for (final other in d.widgets) if (other.id != w.id) other]),
                                },
                              )
                            : null,
                      ),
                    ),
                ]),
              );
            }),
          );
        },
      ),
    );
  }
}

List<DashboardWidgetConfig> _moved(List<DashboardWidgetConfig> widgets, int from, int to) {
  final out = [...widgets];
  out.insert(to, out.removeAt(from));
  return out;
}

class _WidgetMenu extends StatelessWidget {
  const _WidgetMenu({required this.first, required this.last, required this.onSelected});

  final bool first;
  final bool last;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, size: 18),
      onSelected: onSelected,
      itemBuilder: (_) => [
        PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
        if (!first) PopupMenuItem(value: 'up', child: Text(l10n.dashMoveEarlier)),
        if (!last) PopupMenuItem(value: 'down', child: Text(l10n.dashMoveLater)),
        PopupMenuItem(value: 'remove', child: Text(l10n.commonRemove)),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body, this.action});

  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DfSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.insert_chart_outlined_rounded, size: 40, color: DfColors.textTertiary),
          const SizedBox(height: DfSpacing.sm),
          Text(title, style: text.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: DfSpacing.xxs),
          Text(body, style: text.bodySmall, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: DfSpacing.md), action!],
        ]),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.apiErrorText(error), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: DfSpacing.md),
          DfButton(label: context.l10n.commonTryAgain, variant: DfButtonVariant.tonal, expand: false, onPressed: onRetry),
        ]),
      );
}
