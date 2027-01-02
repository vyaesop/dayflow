import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import 'board_controller.dart';
import 'board_paging.dart';
import 'view_engine.dart';

/// What a full-screen board view draws: the board, its saved view, and the
/// groups after the view's filters and sort.
class BoardViewData {
  const BoardViewData({required this.board, required this.config, required this.groups, required this.save});

  final BoardDetail board;
  final ViewConfig config;
  final List<BoardGroup> groups;

  /// Stores a changed config on the saved view, when there is one and the caller may.
  final void Function(ViewConfig) save;
}

/// App bar, loading/error states and the "not everything is loaded" notice
/// shared by the Timeline and Workload views.
class BoardViewScaffold extends ConsumerWidget {
  const BoardViewScaffold({
    super.key,
    required this.boardId,
    required this.viewId,
    required this.typeLabel,
    required this.builder,
  });

  final String boardId;
  final String? viewId;
  final String typeLabel;
  final Widget Function(BuildContext context, BoardViewData data) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(boardControllerProvider(boardId));
    final auth = ref.watch(authControllerProvider);
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final board = state.value;
    final view = board?.views.where((v) => v.id == viewId).firstOrNull;
    final config = view == null ? const ViewConfig.empty() : ViewConfig.fromJson(view.config);

    Future<void> save(ViewConfig next) async {
      if (view == null || board == null || !board.canEdit) return;
      try {
        await ref.read(boardControllerProvider(boardId).notifier).updateViewConfig(view.id, next.toJson());
      } on ApiException catch (e) {
        if (context.mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
      }
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.pop()),
        centerTitle: false,
        titleSpacing: 0,
        title: board == null
            ? Text(typeLabel)
            : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(board.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(view?.name ?? typeLabel, style: text.labelSmall),
              ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_rows_outlined),
            tooltip: l10n.boardTableViewTooltip,
            onPressed: () => context.pushReplacement('/boards/$boardId'),
          ),
        ],
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$error', style: text.bodySmall),
            const SizedBox(height: DfSpacing.md),
            DfButton(
              label: l10n.commonTryAgain,
              variant: DfButtonVariant.tonal,
              expand: false,
              onPressed: () => ref.invalidate(boardControllerProvider(boardId)),
            ),
          ]),
        ),
        data: (board) => Column(children: [
          _PartialBoardNotice(boardId: boardId),
          Expanded(
            child: builder(
              context,
              BoardViewData(
                board: board,
                config: config,
                groups: applyView(
                  board,
                  config,
                  ViewContext.forBoard(board, meUserId: auth is SignedIn ? auth.me.id : null, calendar: CalendarPrefs.of(context)),
                ),
                save: save,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A board view that needs a column the board does not have.
class MissingColumnNotice extends StatelessWidget {
  const MissingColumnNotice({super.key, required this.boardId, required this.icon, required this.title, required this.body});

  final String boardId;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DfSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 34, color: DfColors.textTertiary),
          const SizedBox(height: DfSpacing.sm),
          Text(title, style: text.titleMedium),
          const SizedBox(height: DfSpacing.xxs),
          Text(body, textAlign: TextAlign.center, style: text.bodySmall),
          const SizedBox(height: DfSpacing.md),
          DfButton(
            label: context.l10n.boardBackToTable,
            variant: DfButtonVariant.tonal,
            expand: false,
            onPressed: () => context.pushReplacement('/boards/$boardId'),
          ),
        ]),
      ),
    );
  }
}

/// On a paged board only some items are loaded; a chart of a part would read
/// as the whole, so say so and offer the rest.
class _PartialBoardNotice extends ConsumerStatefulWidget {
  const _PartialBoardNotice({required this.boardId});

  final String boardId;

  @override
  ConsumerState<_PartialBoardNotice> createState() => _PartialBoardNoticeState();
}

class _PartialBoardNoticeState extends ConsumerState<_PartialBoardNotice> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final paging = ref.watch(boardPagingProvider(widget.boardId));
    if (!paging.paged || !paging.groups.values.any((g) => g.hasMore || g.error != null)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final loaded = paging.groups.values.fold(0, (sum, g) => sum + g.loaded);
    final total = paging.groups.values.fold(0, (sum, g) => sum + (g.total ?? g.loaded));
    return Container(
      key: const Key('partial-board-notice'),
      color: DfColors.accentAmber.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md),
      child: Row(children: [
        Expanded(
          child: Text(
            l10n.schedulePartial(DfFormat.number(context, loaded), DfFormat.number(context, total), context.term.item.many),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        _loading
            ? const Padding(
                padding: EdgeInsets.all(DfSpacing.sm),
                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            : TextButton(onPressed: _loadAll, child: Text(l10n.scheduleLoadAll)),
      ]),
    );
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final controller = ref.read(boardControllerProvider(widget.boardId).notifier);
    final groupIds = ref.read(boardPagingProvider(widget.boardId)).groups.keys.toList();
    for (final id in groupIds) {
      while (mounted) {
        final before = ref.read(boardPagingProvider(widget.boardId)).group(id);
        if (!before.hasMore && before.error == null) break;
        await controller.loadMore(id);
        if (!mounted) return;
        // Stop on an error or when nothing moved, rather than spin.
        final after = ref.read(boardPagingProvider(widget.boardId)).group(id);
        if (after.error != null || after.cursor == before.cursor && after.loaded == before.loaded) break;
      }
    }
    if (mounted) setState(() => _loading = false);
  }
}

/// A labelled dropdown in a view's settings row.
class ViewSettingDropdown extends StatelessWidget {
  const ViewSettingDropdown({super.key, required this.label, required this.value, required this.options, required this.onChanged});

  final String label;
  final String? value;
  final List<({String? id, String label})> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(width: DfSpacing.xs),
        DropdownButton<String?>(
          value: value,
          underline: const SizedBox.shrink(),
          items: [for (final o in options) DropdownMenuItem(value: o.id, child: Text(o.label))],
          onChanged: onChanged,
        ),
      ]);
}
