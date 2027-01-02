/// Automations center of a board: rules, recipe gallery and run log. On a
/// wide window editors open in a side panel; on a phone, as full pages.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_errors.dart';
import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/settings/org_settings.dart' show OrgFeature;
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/board_controller.dart';
import '../members/members_providers.dart';
import 'automation_builder.dart';
import 'automation_logic.dart';
import 'automation_models.dart';
import 'dry_run.dart';
import 'recipe_form.dart';
import 'run_log.dart';

/// What the side panel (or pushed page) shows.
sealed class _Panel {
  const _Panel();
}

class _BuilderPanel extends _Panel {
  const _BuilderPanel(this.rule);
  final AutomationRule? rule;
}

class _RecipePanel extends _Panel {
  const _RecipePanel(this.recipe);
  final Recipe recipe;
}

class _RunsPanel extends _Panel {
  const _RunsPanel(this.rule);
  final AutomationRule rule;
}

class AutomationsScreen extends ConsumerWidget {
  const AutomationsScreen({super.key, required this.boardId});

  final String boardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (!context.featureOn(OrgFeature.automations)) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.autoTitle)),
        body: _EmptyState(icon: Icons.bolt_rounded, title: l10n.autoFeatureOff, body: l10n.errFeatureDisabled),
      );
    }
    final board = ref.watch(boardControllerProvider(boardId));
    return board.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.autoTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.autoTitle)),
        body: _EmptyState(icon: Icons.error_outline_rounded, title: l10n.autoLoadFailed, body: context.apiErrorText(e)),
      ),
      data: (board) => AutomationsCenter(board: board),
    );
  }
}

/// The center for a loaded [board] (split out so tests can pump it directly).
class AutomationsCenter extends ConsumerStatefulWidget {
  const AutomationsCenter({super.key, required this.board});

  final BoardDetail board;

  @override
  ConsumerState<AutomationsCenter> createState() => _AutomationsCenterState();
}

class _AutomationsCenterState extends ConsumerState<AutomationsCenter> {
  _Panel? _panel;
  String _category = '';
  String _query = '';

  BoardDetail get board => widget.board;

  List<BoardMember> get _members => ref.watch(assignableMembersProvider).valueOrNull ?? board.members;

  AutomationNames get _names => AutomationNames(board: board, members: _members);

  void _refresh() {
    ref.invalidate(boardAutomationsProvider(board.id));
    ref.invalidate(automationRunsProvider('board:${board.id}'));
  }

  /// Opens [panel] beside the list (wide) or as a page (phone).
  Future<void> _open(_Panel panel) async {
    if (context.windowSize.isExpanded) {
      setState(() => _panel = panel);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pageContext) => Scaffold(
          appBar: AppBar(title: Text(_panelTitle(panel))),
          body: DfMaxWidth(child: _panelBody(panel, close: () => Navigator.of(pageContext).pop())),
        ),
      ),
    );
  }

  void _closePanel() => setState(() => _panel = null);

  String? get _panelRuleId => switch (_panel) {
    _BuilderPanel(:final rule) => rule?.id,
    _RunsPanel(:final rule) => rule.id,
    _ => null,
  };

  String _panelTitle(_Panel panel) {
    final l10n = context.l10n;
    return switch (panel) {
      _BuilderPanel(:final rule) => rule == null ? l10n.autoNew : l10n.autoEdit,
      _RecipePanel() => l10n.recipeUse,
      _RunsPanel() => l10n.autoRunLog,
    };
  }

  Widget _panelBody(_Panel panel, {required VoidCallback close}) {
    void saved(AutomationRule _) {
      _refresh();
      close();
      if (mounted) showDfToast(context, context.l10n.autoSaved);
    }

    return switch (panel) {
      _BuilderPanel(:final rule) => AutomationBuilder(
        key: ValueKey('builder-${rule?.id ?? 'new'}'),
        board: board,
        members: _members,
        rule: rule,
        onSaved: saved,
        onCancel: close,
      ),
      _RecipePanel(:final recipe) => RecipeForm(
        key: ValueKey('recipe-${recipe.key}'),
        recipe: recipe,
        board: board,
        members: _members,
        onCreated: saved,
        onCancel: close,
      ),
      _RunsPanel(:final rule) => RunLogList(key: ValueKey('runs-${rule.id}'), board: board, ruleId: rule.id),
    };
  }

  Future<void> _toggle(AutomationRule rule, bool on) async {
    try {
      await ref.read(automationRepositoryProvider).setEnabled(rule.id, on);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e, columns: board.columns), icon: Icons.error_outline_rounded);
    }
    _refresh();
  }

  Future<void> _delete(AutomationRule rule) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.autoDeleteTitle),
        content: Text(context.ruleText(rule, _names)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(automationRepositoryProvider).delete(rule.id);
      if (_panelRuleId == rule.id) _closePanel();
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, context.apiErrorText(e), icon: Icons.error_outline_rounded);
    }
    _refresh();
  }

  Future<void> _test(AutomationRule rule) => showDryRunSheet(
    context,
    board: board,
    names: _names,
    run: (itemId) => ref.read(automationRepositoryProvider).testSaved(rule.id, itemId),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wide = context.windowSize.isExpanded;
    final panel = _panel;
    final tabs = DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            isScrollable: !wide,
            tabAlignment: wide ? TabAlignment.fill : TabAlignment.start,
            tabs: [
              Tab(text: l10n.autoTabRules),
              Tab(text: l10n.autoTabRecipes),
              Tab(text: l10n.autoRunLog),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _rulesTab(),
                _recipesTab(),
                RunLogList(
                  board: board,
                  ruleNames: {
                    for (final r in ref.watch(boardAutomationsProvider(board.id)).valueOrNull ?? const <AutomationRule>[])
                      r.id: context.ruleText(r, _names),
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.autoTitle),
            Text(board.name, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        actions: [
          if (board.canEdit)
            Padding(
              padding: const EdgeInsets.only(right: DfSpacing.xs),
              child: TextButton.icon(
                key: const ValueKey('auto-new'),
                onPressed: () => _open(const _BuilderPanel(null)),
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.autoNew),
              ),
            ),
        ],
      ),
      body: wide
          ? DfSidePanelLayout(
              panelWidth: 480,
              panel: panel == null
                  ? null
                  // Own Material: list tiles in the panel paint their ink on it.
                  : Material(
                      key: ValueKey(panel),
                      type: MaterialType.transparency,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.xs, 0),
                            child: Row(
                              children: [
                                Expanded(child: Text(_panelTitle(panel), style: Theme.of(context).textTheme.titleMedium)),
                                IconButton(icon: const Icon(Icons.close_rounded), tooltip: l10n.commonClose, onPressed: _closePanel),
                              ],
                            ),
                          ),
                          Expanded(child: _panelBody(panel, close: _closePanel)),
                        ],
                      ),
                    ),
              child: tabs,
            )
          : tabs,
    );
  }

  // ---------------------------------------------------------------- rules

  Widget _rulesTab() {
    final l10n = context.l10n;
    final rules = ref.watch(boardAutomationsProvider(board.id));
    return rules.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _EmptyState(
        icon: Icons.error_outline_rounded,
        title: l10n.autoLoadFailed,
        body: context.apiErrorText(e),
        action: DfButton(label: l10n.commonTryAgain, expand: false, onPressed: _refresh),
      ),
      data: (list) => RefreshIndicator(
        onRefresh: () => ref.refresh(boardAutomationsProvider(board.id).future),
        child: list.isEmpty
            ? ListView(
                children: [
                  _EmptyState(
                    icon: Icons.bolt_rounded,
                    title: l10n.autoEmptyTitle,
                    body: l10n.autoEmptyBody(context.term.board.one),
                    action: board.canEdit
                        ? Wrap(
                            spacing: DfSpacing.xs,
                            runSpacing: DfSpacing.xs,
                            alignment: WrapAlignment.center,
                            children: [
                              Builder(
                                builder: (tabContext) => DfButton(
                                  label: l10n.autoBrowseRecipes,
                                  expand: false,
                                  onPressed: () => DefaultTabController.of(tabContext).animateTo(1),
                                ),
                              ),
                              DfButton(
                                label: l10n.autoNew,
                                expand: false,
                                variant: DfButtonVariant.tonal,
                                onPressed: () => _open(const _BuilderPanel(null)),
                              ),
                            ],
                          )
                        : null,
                  ),
                ],
              )
            : DfMaxWidth(
                child: ListView.separated(
                  padding: const EdgeInsets.all(DfSpacing.md),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: DfSpacing.sm),
                  itemBuilder: (context, i) => _RuleTile(
                    rule: list[i],
                    sentence: context.ruleText(list[i], _names),
                    canEdit: board.canEdit,
                    selected: _panelRuleId == list[i].id,
                    onToggle: (on) => _toggle(list[i], on),
                    onEdit: () => _open(_BuilderPanel(list[i])),
                    onTest: () => _test(list[i]),
                    onRuns: () => _open(_RunsPanel(list[i])),
                    onDelete: () => _delete(list[i]),
                  ),
                ),
              ),
      ),
    );
  }

  // -------------------------------------------------------------- recipes

  Widget _recipesTab() {
    final l10n = context.l10n;
    final recipes = ref.watch(automationRecipesProvider);
    return recipes.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _EmptyState(icon: Icons.error_outline_rounded, title: l10n.autoLoadFailed, body: context.apiErrorText(e)),
      data: (list) {
        final categories = <String>{for (final r in list) r.category}.toList();
        final shown = list.where((r) {
          if (_category.isNotEmpty && r.category != _category) return false;
          if (_query.isEmpty) return true;
          return recipeTemplate(l10n, context.term, r).toLowerCase().contains(_query.toLowerCase());
        }).toList();
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.md, DfSpacing.md, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: l10n.recipeSearch, isDense: true),
                      onChanged: (v) => setState(() => _query = v.trim()),
                    ),
                    const SizedBox(height: DfSpacing.xs),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final c in ['', ...categories])
                            Padding(
                              padding: const EdgeInsets.only(right: DfSpacing.xs),
                              child: ChoiceChip(
                                label: Text(c.isEmpty ? l10n.autoCatAll : categoryLabel(l10n, c)),
                                selected: _category == c,
                                onSelected: (_) => setState(() => _category = c),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(DfSpacing.md),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 420,
                  mainAxisExtent: 132,
                  crossAxisSpacing: DfSpacing.sm,
                  mainAxisSpacing: DfSpacing.sm,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) => RecipeCard(
                    key: ValueKey('recipe-card-${shown[i].key}'),
                    recipe: shown[i],
                    onTap: board.canEdit ? () => _open(_RecipePanel(shown[i])) : () {},
                  ),
                  childCount: shown.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RuleTile extends StatelessWidget {
  const _RuleTile({
    required this.rule,
    required this.sentence,
    required this.canEdit,
    required this.selected,
    required this.onToggle,
    required this.onEdit,
    required this.onTest,
    required this.onRuns,
    required this.onDelete,
  });

  final AutomationRule rule;
  final String sentence;
  final bool canEdit;
  final bool selected;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onTest;
  final VoidCallback onRuns;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = rule.lastRunStatus == null ? null : runStatusStyle(rule.lastRunStatus!);
    final meta = <String>[
      l10n.autoRunCount(rule.runCount),
      if (rule.lastRunAt != null) l10n.autoLastRun(DfFormat.relative(context, rule.lastRunAt!)),
      if (rule.nextRunAt != null && rule.enabled) l10n.autoNextRun(DfFormat.dateTime(context, rule.nextRunAt!)),
    ];
    return Material(
      color: isDark ? DfColors.surfaceDark : DfColors.surface,
      borderRadius: BorderRadius.circular(DfRadius.md),
      child: InkWell(
        key: ValueKey('rule-${rule.id}'),
        borderRadius: BorderRadius.circular(DfRadius.md),
        onTap: canEdit ? onEdit : onRuns,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.xs, DfSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DfRadius.md),
            border: Border.all(color: selected ? DfColors.primary : (isDark ? DfColors.borderDark : DfColors.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.bolt_rounded, color: rule.enabled ? DfColors.primary : DfColors.textTertiary),
                  ),
                  const SizedBox(width: DfSpacing.xs),
                  Expanded(
                    child: Text(sentence, style: text.bodyLarge?.copyWith(color: rule.enabled ? null : DfColors.textSecondary)),
                  ),
                  Switch(key: ValueKey('toggle-${rule.id}'), value: rule.enabled, onChanged: canEdit ? onToggle : null),
                  PopupMenuButton<String>(
                    tooltip: l10n.commonMore,
                    onSelected: (v) => switch (v) {
                      'edit' => onEdit(),
                      'test' => onTest(),
                      'runs' => onRuns(),
                      'delete' => onDelete(),
                      _ => null,
                    },
                    itemBuilder: (_) => [
                      if (canEdit) PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
                      PopupMenuItem(value: 'test', child: Text(l10n.autoTest)),
                      PopupMenuItem(value: 'runs', child: Text(l10n.autoRunLog)),
                      if (canEdit)
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger)),
                        ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 32),
                child: Row(
                  children: [
                    if (status != null) ...[Icon(status.icon, size: 14, color: status.color), const SizedBox(width: 4)],
                    Expanded(child: Text(meta.join(' · '), style: text.bodySmall)),
                  ],
                ),
              ),
              if (rule.disabledReason != null)
                Padding(
                  padding: const EdgeInsets.only(left: 32, top: DfSpacing.xxs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 16, color: DfColors.statusAmber),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          rule.disabledReason == 'creator_lost_access'
                              ? l10n.autoDisabledCreator(context.term.board.one, context.term.board.oneCap)
                              : l10n.autoDisabledInvalid(rule.disabledMessage ?? ''),
                          style: text.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DfSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: DfColors.primarySubtle,
              child: Icon(icon, color: DfColors.primary, size: 28),
            ),
            const SizedBox(height: DfSpacing.md),
            Text(title, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: DfSpacing.xxs),
            Text(body, style: text.bodySmall, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: DfSpacing.md), action!],
          ],
        ),
      ),
    );
  }
}
