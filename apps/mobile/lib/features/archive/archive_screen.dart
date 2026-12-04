import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import '../board/board_controller.dart';
import '../home/home_providers.dart';
import 'archive_providers.dart';

/// Archived and trashed boards/items with restore and permanent delete.
///
/// Account-wide by default; with [boardId] it shows only that board's items
/// (the "Boards" section is hidden). [initialTab] 0 = Archive, 1 = Trash.
class ArchiveScreen extends ConsumerStatefulWidget {
  const ArchiveScreen({super.key, this.boardId, this.initialTab = 0});

  final String? boardId;
  final int initialTab;

  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends ConsumerState<ArchiveScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: ArchiveMode.values.length,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, ArchiveMode.values.length - 1),
  );

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.archiveTitle),
        leading: BackButton(onPressed: () => context.pop()),
        bottom: TabBar(
          controller: _tabs,
          tabs: [for (final mode in ArchiveMode.values) Tab(text: mode.localizedLabel(context.l10n))],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          for (final mode in ArchiveMode.values) _ArchiveTab(mode: mode, boardId: widget.boardId),
        ],
      ),
    );
  }
}

class _ArchiveTab extends ConsumerStatefulWidget {
  const _ArchiveTab({required this.mode, required this.boardId});

  final ArchiveMode mode;
  final String? boardId;

  @override
  ConsumerState<_ArchiveTab> createState() => _ArchiveTabState();
}

class _ArchiveTabState extends ConsumerState<_ArchiveTab> {
  /// Ids with a request in flight, so their buttons go quiet.
  final _busy = <String>{};

  ArchiveQuery get _query => (mode: widget.mode, boardId: widget.boardId);

  Future<void> _refresh() async {
    ref.invalidate(archiveListingProvider(_query));
    await ref.read(archiveListingProvider(_query).future);
  }

  /// Everything that may have changed after a restore or permanent delete.
  void _afterChange() {
    ref.invalidate(archiveListingProvider);
    ref.invalidate(workspacesProvider);
    ref.invalidate(homeOverviewProvider);
    final boardId = widget.boardId;
    if (boardId != null) ref.invalidate(boardControllerProvider(boardId));
  }

  Future<void> _run(
    String id,
    Future<void> Function() action, {
    required String success,
    String? openLabel,
    String? openRoute,
  }) async {
    setState(() => _busy.add(id));
    try {
      await action();
      _afterChange();
      if (!mounted) return;
      _toast(context, success, openLabel: openLabel, openRoute: openRoute);
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<bool> _confirmDelete(String name) async {
    final l10n = context.l10n;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.archiveDeleteTitle(name), style: Theme.of(dialogContext).textTheme.titleMedium),
        content: Text(l10n.archiveDeleteBody, style: Theme.of(dialogContext).textTheme.bodyMedium),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.commonCancel)),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.archiveDeletePermanently, style: const TextStyle(color: DfColors.danger)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _restoreBoard(ArchivedBoard board) => _run(
        board.id,
        () => ref.read(boardRepositoryProvider).restoreBoard(board.id),
        success: context.l10n.archiveRestored(board.name),
        openLabel: context.l10n.commonOpen,
        openRoute: '/boards/${board.id}',
      );

  Future<void> _deleteBoard(ArchivedBoard board) async {
    if (!await _confirmDelete(board.name) || !mounted) return;
    await _run(
      board.id,
      () => ref.read(boardRepositoryProvider).deleteBoardPermanently(board.id),
      success: context.l10n.archiveDeleted(board.name),
    );
  }

  Future<void> _restoreItem(ArchivedItem item) => _run(
        item.id,
        () => ref.read(boardRepositoryProvider).restoreItem(item.id),
        success: context.l10n.archiveRestored(item.name),
        openLabel: context.l10n.commonOpen,
        openRoute: '/items/${item.id}',
      );

  Future<void> _deleteItem(ArchivedItem item) async {
    if (!await _confirmDelete(item.name) || !mounted) return;
    await _run(
      item.id,
      () => ref.read(boardRepositoryProvider).deleteItemPermanently(item.id),
      success: context.l10n.archiveDeleted(item.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(archiveListingProvider(_query));
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(DfSpacing.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 30, color: DfColors.textTertiary),
            const SizedBox(height: DfSpacing.sm),
            Text('$error', textAlign: TextAlign.center, style: text.bodySmall),
            const SizedBox(height: DfSpacing.md),
            DfButton(
              label: l10n.commonTryAgain,
              variant: DfButtonVariant.tonal,
              expand: false,
              onPressed: () => ref.invalidate(archiveListingProvider(_query)),
            ),
          ]),
        ),
      ),
      data: (listing) {
        final showBoards = widget.boardId == null && listing.boards.isNotEmpty;
        final isEmpty = !showBoards && listing.items.isEmpty;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: isEmpty
              ? _EmptyArchive(mode: widget.mode)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.sm, DfSpacing.md, DfSpacing.xxl),
                  children: [
                    if (showBoards) ...[
                      _SectionHeader(title: l10n.archiveBoards(context.term.board.many, context.term.board.manyCap), count: listing.boards.length),
                      for (final (index, board) in listing.boards.indexed)
                        _BoardTile(
                          board: board,
                          mode: widget.mode,
                          busy: _busy.contains(board.id),
                          onRestore: () => _restoreBoard(board),
                          onDelete: () => _deleteBoard(board),
                        ).animate(delay: DfMotion.staggerStep * (index.clamp(0, 8))).fadeIn(
                              duration: DfMotion.expressiveShort,
                              curve: DfMotion.enter,
                            ),
                      const SizedBox(height: DfSpacing.sm),
                    ],
                    if (listing.items.isNotEmpty) ...[
                      _SectionHeader(title: l10n.archiveItems(context.term.item.many, context.term.item.manyCap), count: listing.items.length),
                      for (final (index, item) in listing.items.indexed)
                        _ItemTile(
                          item: item,
                          mode: widget.mode,
                          busy: _busy.contains(item.id),
                          onRestore: () => _restoreItem(item),
                          onDelete: () => _deleteItem(item),
                        ).animate(delay: DfMotion.staggerStep * (index.clamp(0, 8))).fadeIn(
                              duration: DfMotion.expressiveShort,
                              curve: DfMotion.enter,
                            ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// Success toast with an optional "Open" action that navigates to the
/// restored board or item.
void _toast(BuildContext context, String message, {String? openLabel, String? openRoute}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle_rounded, color: DfColors.success, size: 20),
        const SizedBox(width: DfSpacing.xs),
        Expanded(child: Text(message)),
      ]),
      duration: const Duration(seconds: 4),
      action: openLabel != null && openRoute != null
          ? SnackBarAction(label: openLabel, onPressed: () => context.push(openRoute))
          : null,
    ));
}

/// "Archived 3d ago" / "Deleted yesterday · purged in 27 days".
///
/// Localized for [context]'s locale; without a context (unit tests) it is
/// English.
String archiveStamp(
  ArchiveMode mode, {
  DateTime? archivedAt,
  DateTime? trashedAt,
  DateTime? purgeAt,
  BuildContext? context,
}) {
  final l10n = context?.l10n ?? lookupAppLocalizations(const Locale('en'));
  final trash = mode == ArchiveMode.trash;
  final at = trash ? (trashedAt ?? archivedAt) : (archivedAt ?? trashedAt);
  final String stamp;
  if (at == null) {
    stamp = trash ? l10n.archiveStampDeleted : l10n.archiveStampArchived;
  } else {
    final now = DateTime.now();
    final delta = now.difference(at);
    String ago(String time) => trash ? l10n.archiveStampDeletedAgo(time) : l10n.archiveStampArchivedAgo(time);
    if (delta.inMinutes < 1) {
      stamp = trash ? l10n.archiveStampDeletedJustNow : l10n.archiveStampArchivedJustNow;
    } else if (delta.inMinutes < 60) {
      stamp = ago(l10n.timeMinutesShort(delta.inMinutes));
    } else if (delta.inHours < 24) {
      stamp = ago(l10n.timeHoursShort(delta.inHours));
    } else if (delta.inDays == 1) {
      stamp = trash ? l10n.archiveStampDeletedYesterday : l10n.archiveStampArchivedYesterday;
    } else if (delta.inDays < 7) {
      stamp = ago(l10n.timeDaysShort(delta.inDays));
    } else {
      final date = context != null ? DfFormat.shortDate(context, at, now: now) : DateFormat.MMMd('en').format(at);
      stamp = trash ? l10n.archiveStampDeletedOn(date) : l10n.archiveStampArchivedOn(date);
    }
  }
  if (!trash || purgeAt == null) return stamp;
  final days = purgeAt.difference(DateTime.now()).inDays;
  return '$stamp · ${days <= 0 ? l10n.archivePurgedSoon : l10n.archivePurgedIn(days)}';
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DfSpacing.xs, top: DfSpacing.xxs),
      child: Row(children: [
        Text(title, style: text.titleMedium),
        const SizedBox(width: DfSpacing.xs),
        Text('$count', style: text.labelSmall),
      ]),
    );
  }
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.board,
    required this.mode,
    required this.busy,
    required this.onRestore,
    required this.onDelete,
  });

  final ArchivedBoard board;
  final ArchiveMode mode;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final typeIcon = switch (board.type) {
      'private' => Icons.lock_outline_rounded,
      'shareable' => Icons.link_rounded,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: DfCard(
        padding: const EdgeInsets.all(DfSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const DfBoardGlyph(size: 40),
            const SizedBox(width: DfSpacing.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(board.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                  ),
                  if (typeIcon != null)
                    Padding(
                      padding: const EdgeInsets.only(left: DfSpacing.xxs),
                      child: Tooltip(
                        message: board.type == 'private' ? context.l10n.archivePrivateBoard(context.term.board.one, context.term.board.oneCap) : context.l10n.archiveShareableBoard(context.term.board.one, context.term.board.oneCap),
                        child: Icon(typeIcon, size: 16, color: DfColors.textTertiary),
                      ),
                    ),
                ]),
                Text(
                  context.l10n.archiveBoardMeta(board.workspaceName, board.itemCount, context.term.item.one, context.term.item.many),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  archiveStamp(
                    mode,
                    archivedAt: board.archivedAt,
                    trashedAt: board.trashedAt,
                    purgeAt: board.purgeAt,
                    context: context,
                  ),
                  style: text.labelSmall,
                ),
              ]),
            ),
          ]),
          _ActionRow(mode: mode, busy: busy, onRestore: onRestore, onDelete: onDelete),
        ]),
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.item,
    required this.mode,
    required this.busy,
    required this.onRestore,
    required this.onDelete,
  });

  final ArchivedItem item;
  final ArchiveMode mode;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DfSpacing.xs),
      child: DfCard(
        padding: const EdgeInsets.all(DfSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 3,
              height: 40,
              margin: const EdgeInsets.only(right: DfSpacing.xs, top: 2),
              decoration: BoxDecoration(
                color: DfColors.token(item.groupColor),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                Row(children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: DfColors.token(item.groupColor), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: DfSpacing.xxs),
                  Flexible(
                    child: Text(
                      '${item.boardName} · ${item.groupTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ),
                ]),
                if (item.parentItemName != null)
                  Row(children: [
                    const Icon(Icons.subdirectory_arrow_right_rounded, size: 14, color: DfColors.textTertiary),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        context.l10n.archiveInParent(item.parentItemName!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                    ),
                  ]),
                const SizedBox(height: 2),
                Text(
                  archiveStamp(
                    mode,
                    archivedAt: item.archivedAt,
                    trashedAt: item.trashedAt,
                    purgeAt: item.purgeAt,
                    context: context,
                  ),
                  style: text.labelSmall,
                ),
              ]),
            ),
          ]),
          _ActionRow(mode: mode, busy: busy, onRestore: onRestore, onDelete: onDelete),
        ]),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.mode, required this.busy, required this.onRestore, required this.onDelete});

  final ArchiveMode mode;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: DfSpacing.xxs),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        if (busy)
          const Padding(
            padding: EdgeInsets.only(right: DfSpacing.sm),
            child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        if (mode == ArchiveMode.trash)
          TextButton.icon(
            onPressed: busy ? null : onDelete,
            style: TextButton.styleFrom(foregroundColor: DfColors.danger),
            icon: const Icon(Icons.delete_forever_outlined, size: 18),
            label: Text(context.l10n.archiveDeletePermanently),
          ),
        TextButton.icon(
          onPressed: busy ? null : onRestore,
          icon: const Icon(Icons.restore_rounded, size: 18),
          label: Text(context.l10n.commonRestore),
        ),
      ]),
    );
  }
}

class _EmptyArchive extends StatelessWidget {
  const _EmptyArchive({required this.mode});

  final ArchiveMode mode;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTrash = mode == ArchiveMode.trash;
    final l10n = context.l10n;
    return ListView(
      children: [
        const SizedBox(height: 80),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(DfSpacing.xl),
            child: Column(children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: isDark ? DfColors.surfaceAltDark : DfColors.primarySubtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isTrash ? Icons.delete_outline_rounded : Icons.inventory_2_outlined,
                  size: 34,
                  color: DfColors.primary,
                ),
              ),
              const SizedBox(height: DfSpacing.md),
              Text(
                isTrash ? l10n.archiveTrashEmptyTitle : l10n.archiveEmptyTitle,
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
              const SizedBox(height: DfSpacing.xxs),
              Text(
                isTrash ? l10n.archiveTrashEmptyBody(context.term.board.many, context.term.board.manyCap, context.term.item.many, context.term.item.manyCap) : l10n.archiveEmptyBody(context.term.board.many, context.term.board.manyCap, context.term.item.many, context.term.item.manyCap),
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ])
                .animate()
                .fadeIn(duration: DfMotion.expressiveLong, curve: DfMotion.enter)
                .scale(
                  begin: const Offset(0.95, 0.95),
                  end: const Offset(1, 1),
                  duration: DfMotion.expressiveLong,
                  curve: DfMotion.emphasize,
                ),
          ),
        ),
      ],
    );
  }
}
