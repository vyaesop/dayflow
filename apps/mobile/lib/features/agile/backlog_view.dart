/// The scrum backlog: open sprints (active first, then planned) above the
/// ranked backlog. Drag an item (its handle, or a long press on the row) to
/// re-rank it or move it between sprints and the backlog; the row menu does
/// the same without dragging. Quick filters narrow by type, assignee and
/// label.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/layout/adaptive.dart';
import '../../ui/widgets/df_misc.dart';
import 'agile_charts.dart' show formatAmount;
import 'agile_models.dart';
import 'agile_repository.dart';
import 'releases_view.dart' show showFixVersionsSheet;
import 'sprint_dialogs.dart';

/// What is being dragged.
class _Drag {
  const _Drag(this.item, this.sectionId);

  final AgileItem item;

  /// Sprint id of the section it comes from; null = backlog.
  final String? sectionId;
}

/// Quick filters of the backlog (all empty = everything).
class BacklogFilter {
  const BacklogFilter({this.typeIds = const {}, this.assigneeId, this.labelId});

  final Set<String> typeIds;
  final String? assigneeId;

  /// A tags/dropdown option id, `columnId:optionId`.
  final String? labelId;

  bool get isEmpty => typeIds.isEmpty && assigneeId == null && labelId == null;

  BacklogFilter copyWith({Set<String>? typeIds, String? Function()? assigneeId, String? Function()? labelId}) => BacklogFilter(
        typeIds: typeIds ?? this.typeIds,
        assigneeId: assigneeId == null ? this.assigneeId : assigneeId(),
        labelId: labelId == null ? this.labelId : labelId(),
      );

  /// Whether [item] passes; [cells] is the board item (null when not loaded).
  bool matches(AgileItem item, BoardItem? cells, List<BoardColumn> columns) {
    if (typeIds.isNotEmpty && !typeIds.contains(item.typeId ?? '')) return false;
    if (assigneeId != null) {
      if (cells == null) return false;
      final hit = columns.where((c) => c.type == 'people').any((c) {
        final ids = (cells.values[c.id] as Map<String, dynamic>?)?['userIds'];
        return ids is List && ids.contains(assigneeId);
      });
      if (!hit) return false;
    }
    if (labelId != null) {
      if (cells == null) return false;
      final sep = labelId!.indexOf(':');
      final columnId = labelId!.substring(0, sep);
      final optionId = labelId!.substring(sep + 1);
      final ids = (cells.values[columnId] as Map<String, dynamic>?)?['optionIds'];
      if (!(ids is List && ids.contains(optionId))) return false;
    }
    return true;
  }
}

/// A requested move: [item] into section [toSprintId] (null = backlog),
/// ranked before [beforeId] or after [afterId] (both null = keep its rank).
typedef BacklogMove = ({AgileItem item, String? toSprintId, String? beforeId, String? afterId});

/// Pure result of a move on the local copy (optimistic display).
BacklogData applyBacklogMove(BacklogData data, BacklogMove move) {
  final moved = move.item.withSprint(move.toSprintId);
  List<AgileItem> without(List<AgileItem> list) => [for (final i in list) if (i.itemId != move.item.itemId) i];
  List<AgileItem> insert(List<AgileItem> list) {
    final out = without(list);
    var at = out.length;
    if (move.beforeId != null) {
      final i = out.indexWhere((x) => x.itemId == move.beforeId);
      if (i >= 0) at = i;
    } else if (move.afterId != null) {
      final i = out.indexWhere((x) => x.itemId == move.afterId);
      if (i >= 0) at = i + 1;
    }
    return out..insert(at, moved);
  }

  Sprint withItems(Sprint s, List<AgileItem> items) {
    final points = items.fold(0.0, (sum, i) => sum + (i.estimate ?? 0).clamp(0, double.infinity));
    final done = items.where((i) => i.done);
    return Sprint(
      id: s.id,
      name: s.name,
      goal: s.goal,
      state: s.state,
      startDate: s.startDate,
      endDate: s.endDate,
      capacityPoints: s.capacityPoints,
      itemCount: items.length,
      points: points,
      unestimatedCount: items.where((i) => i.estimate == null).length,
      doneCount: done.length,
      donePoints: done.fold(0.0, (sum, i) => sum + (i.estimate ?? 0).clamp(0, double.infinity)),
      items: items,
    );
  }

  final backlog = move.toSprintId == null ? insert(data.backlog) : without(data.backlog);
  return BacklogData(
    sprintsEnabled: data.sprintsEnabled,
    sprints: [for (final s in data.sprints) withItems(s, s.id == move.toSprintId ? insert(s.items) : without(s.items))],
    backlog: backlog,
    backlogPoints: backlog.fold(0.0, (sum, i) => sum + (i.estimate ?? 0).clamp(0, double.infinity)),
    backlogUnestimated: backlog.where((i) => i.estimate == null).length,
  );
}

/// The backlog tab. [board] supplies columns, members and cells for the
/// quick filters; [settings] the item types.
class BacklogView extends ConsumerStatefulWidget {
  const BacklogView({super.key, required this.boardId, required this.board, required this.settings});

  final String boardId;
  final BoardDetail board;
  final AgileSettings settings;

  @override
  ConsumerState<BacklogView> createState() => _BacklogViewState();
}

class _BacklogViewState extends ConsumerState<BacklogView> {
  BacklogData? _optimistic;
  BacklogFilter _filter = const BacklogFilter();

  String get boardId => widget.boardId;
  AgileRepository get _repo => ref.read(agileRepositoryProvider);

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) refreshAgile(ref, boardId);
    }
  }

  Future<void> _move(BacklogData data, BacklogMove move) async {
    setState(() => _optimistic = applyBacklogMove(data, move));
    await _guard(() async {
      final item = move.item;
      final from = data.sprints.any((s) => s.id == item.sprintId) ? item.sprintId : null;
      if (move.toSprintId != from) {
        if (move.toSprintId != null) {
          await _repo.addToSprint(move.toSprintId!, [item.itemId]);
        } else {
          await _repo.removeFromSprint(from!, [item.itemId]);
        }
      }
      if (move.beforeId != null) {
        await _repo.rank(boardId, [item.itemId], beforeItemId: move.beforeId);
      } else if (move.afterId != null) {
        await _repo.rank(boardId, [item.itemId], afterItemId: move.afterId);
      }
    });
  }

  Future<void> _createSprint() async {
    final body = await showSprintEditor(context);
    if (body == null) return;
    await _guard(() => _repo.createSprint(boardId, body));
  }

  Future<void> _sprintAction(BacklogData data, Sprint sprint, String action) async {
    final l10n = context.l10n;
    switch (action) {
      case 'edit':
        final body = await showSprintEditor(context, sprint: sprint);
        if (body == null) return;
        await _guard(() => _repo.updateSprint(sprint.id, body));
      case 'start':
        final started = await startSprint(context, _repo, sprint, sprints: data.sprints);
        if (started && mounted) {
          refreshAgile(ref, boardId);
          showDfToast(context, l10n.agileSprintStarted(sprint.name));
        }
      case 'complete':
        final target = await showCompleteSprintDialog(context, sprint: sprint, planned: data.sprints.where((s) => s.isPlanned).toList());
        if (target == null) return;
        await _guard(() async {
          await _repo.completeSprint(sprint.id, target);
          if (mounted) showDfToast(context, l10n.agileSprintCompleted(sprint.name));
        });
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.agileDeleteSprintTitle(sprint.name)),
            content: Text(l10n.agileDeleteSprintBody(context.term.item.many, context.term.item.manyCap)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: DfColors.danger),
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.commonDelete),
              ),
            ],
          ),
        );
        if (ok == true) await _guard(() => _repo.deleteSprint(sprint.id));
    }
  }

  Future<void> _itemMenu(BacklogData data, AgileItem item, String? sectionId, List<AgileItem> section) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.all(DfSpacing.md),
            child: Text(item.name, style: Theme.of(context).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          ListTile(leading: const Icon(Icons.open_in_new_rounded), title: Text(l10n.commonOpen), onTap: () => Navigator.pop(context, 'open')),
          if (widget.board.canEdit) ...[
            ListTile(leading: const Icon(Icons.vertical_align_top_rounded), title: Text(l10n.agileMoveToTop), onTap: () => Navigator.pop(context, 'top')),
            ListTile(leading: const Icon(Icons.vertical_align_bottom_rounded), title: Text(l10n.agileMoveToBottom), onTap: () => Navigator.pop(context, 'bottom')),
            if (sectionId != null)
              ListTile(leading: const Icon(Icons.inbox_outlined), title: Text(l10n.agileMoveToBacklog), onTap: () => Navigator.pop(context, 'sprint:')),
            for (final s in data.sprints.where((s) => s.id != sectionId))
              ListTile(
                leading: const Icon(Icons.directions_run_rounded),
                title: Text(l10n.agileMoveToSprint(s.name)),
                onTap: () => Navigator.pop(context, 'sprint:${s.id}'),
              ),
            ListTile(leading: const Icon(Icons.new_releases_outlined), title: Text(l10n.agileFixVersions), onTap: () => Navigator.pop(context, 'versions')),
          ],
        ]),
      ),
    );
    if (action == null || !mounted) return;
    final others = section.where((i) => i.itemId != item.itemId).toList();
    switch (action) {
      case 'open':
        context.push('/items/${item.itemId}');
      case 'top':
        if (others.isNotEmpty) await _move(data, (item: item, toSprintId: sectionId, beforeId: others.first.itemId, afterId: null));
      case 'bottom':
        if (others.isNotEmpty) await _move(data, (item: item, toSprintId: sectionId, beforeId: null, afterId: others.last.itemId));
      case 'versions':
        final changed = await showFixVersionsSheet(context, ref, boardId: boardId, item: item);
        if (changed && mounted) refreshAgile(ref, boardId);
      default:
        final target = action.substring('sprint:'.length);
        await _move(data, (item: item, toSprintId: target.isEmpty ? null : target, beforeId: null, afterId: null));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(backlogProvider(boardId), (_, next) {
      if (next.hasValue && _optimistic != null) setState(() => _optimistic = null);
    });
    final async = ref.watch(backlogProvider(boardId));
    final l10n = context.l10n;
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _ErrorState(message: '$e', onRetry: () => refreshAgile(ref, boardId)),
      data: (fetched) {
        final data = _optimistic ?? fetched;
        final cells = {for (final i in widget.board.allItems) i.id: i};
        List<AgileItem> visible(List<AgileItem> items) =>
            _filter.isEmpty ? items : [for (final i in items) if (_filter.matches(i, cells[i.itemId], widget.board.columns)) i];
        final canEdit = widget.board.canEdit;
        return RefreshIndicator(
          onRefresh: () async => refreshAgile(ref, boardId),
          child: DfMaxWidth(
            maxWidth: 1000,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, DfSpacing.xxl),
              children: [
                _QuickFilters(
                  board: widget.board,
                  settings: widget.settings,
                  filter: _filter,
                  onChanged: (f) => setState(() => _filter = f),
                ),
                const SizedBox(height: DfSpacing.sm),
                for (final sprint in data.sprints) ...[
                  _Section(
                    key: ValueKey('section-${sprint.id}'),
                    sectionId: sprint.id,
                    header: SprintHeader(
                      sprint: sprint,
                      canEdit: canEdit,
                      onAction: (action) => _sprintAction(data, sprint, action),
                    ),
                    items: visible(sprint.items),
                    settings: widget.settings,
                    canEdit: canEdit,
                    emptyText: l10n.agileSprintEmpty(context.term.item.many, context.term.item.manyCap),
                    onMove: (move) => _move(data, move),
                    onMenu: (item) => _itemMenu(data, item, sprint.id, visible(sprint.items)),
                  ),
                  const SizedBox(height: DfSpacing.sm),
                ],
                _Section(
                  key: const ValueKey('section-backlog'),
                  sectionId: null,
                  header: _BacklogHeader(
                    count: data.backlog.length,
                    points: data.backlogPoints,
                    onCreateSprint: canEdit && data.sprintsEnabled ? _createSprint : null,
                  ),
                  items: visible(data.backlog),
                  settings: widget.settings,
                  canEdit: canEdit,
                  emptyText: l10n.agileBacklogEmpty(context.term.item.many),
                  onMove: (move) => _move(data, move),
                  onMenu: (item) => _itemMenu(data, item, null, visible(data.backlog)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DfSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: DfSpacing.sm),
          TextButton(onPressed: onRetry, child: Text(context.l10n.commonTryAgain)),
        ]),
      ),
    );
  }
}

// ----------------------------------------------------------------- filters

class _QuickFilters extends StatelessWidget {
  const _QuickFilters({required this.board, required this.settings, required this.filter, required this.onChanged});

  final BoardDetail board;
  final AgileSettings settings;
  final BacklogFilter filter;
  final ValueChanged<BacklogFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final labelColumns = board.itemColumns.where((c) => c.type == 'tags' || c.type == 'dropdown').toList();
    final labels = [
      for (final c in labelColumns)
        for (final o in c.options) (id: '${c.id}:${o['id']}', label: '${o['label'] ?? o['name'] ?? ''}'),
    ];
    final assignee = board.members.where((m) => m.userId == filter.assigneeId).firstOrNull;
    final label = labels.where((l) => l.id == filter.labelId).firstOrNull;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final t in settings.itemTypes)
          Padding(
            padding: const EdgeInsets.only(right: DfSpacing.xs),
            child: FilterChip(
              avatar: Icon(itemTypeIcon(t.icon), size: 16, color: DfColors.token(t.color)),
              label: Text(t.name),
              selected: filter.typeIds.contains(t.id),
              onSelected: (on) => onChanged(filter.copyWith(
                typeIds: on ? {...filter.typeIds, t.id} : ({...filter.typeIds}..remove(t.id)),
              )),
            ),
          ),
        if (board.members.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: DfSpacing.xs),
            child: PopupMenuButton<String>(
              tooltip: l10n.agileFilterAssignee,
              onSelected: (id) => onChanged(filter.copyWith(assigneeId: () => id.isEmpty ? null : id)),
              itemBuilder: (context) => [
                if (filter.assigneeId != null) PopupMenuItem(value: '', child: Text(l10n.commonClear)),
                for (final m in board.members) PopupMenuItem(value: m.userId, child: Text(m.fullName)),
              ],
              child: Chip(
                avatar: const Icon(Icons.person_outline_rounded, size: 16),
                label: Text(assignee?.fullName ?? l10n.agileFilterAssignee),
                backgroundColor: assignee == null ? null : DfColors.primary.withValues(alpha: 0.14),
              ),
            ),
          ),
        if (labels.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: DfSpacing.xs),
            child: PopupMenuButton<String>(
              tooltip: l10n.agileFilterLabel,
              onSelected: (id) => onChanged(filter.copyWith(labelId: () => id.isEmpty ? null : id)),
              itemBuilder: (context) => [
                if (filter.labelId != null) PopupMenuItem(value: '', child: Text(l10n.commonClear)),
                for (final l in labels) PopupMenuItem(value: l.id, child: Text(l.label)),
              ],
              child: Chip(
                avatar: const Icon(Icons.sell_outlined, size: 16),
                label: Text(label?.label ?? l10n.agileFilterLabel),
                backgroundColor: label == null ? null : DfColors.primary.withValues(alpha: 0.14),
              ),
            ),
          ),
        if (!filter.isEmpty)
          TextButton(onPressed: () => onChanged(const BacklogFilter()), child: Text(l10n.agileClearFilters)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- sections

class _BacklogHeader extends StatelessWidget {
  const _BacklogHeader({required this.count, required this.points, this.onCreateSprint});

  final int count;
  final double points;
  final VoidCallback? onCreateSprint;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Row(children: [
      const Icon(Icons.inbox_outlined, size: 20),
      const SizedBox(width: DfSpacing.xs),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.agileBacklog, style: text.titleMedium),
          Text(
            l10n.agileCountAndPoints(count, context.term.item.one, context.term.item.many, formatAmount(context, points)),
            style: text.bodySmall,
          ),
        ]),
      ),
      if (onCreateSprint != null)
        FilledButton.tonalIcon(
          key: const ValueKey('create-sprint'),
          onPressed: onCreateSprint,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(l10n.agileCreateSprint),
        ),
    ]);
  }
}

/// Goal, dates, days left, progress and capacity vs committed points.
class SprintHeader extends StatelessWidget {
  const SprintHeader({super.key, required this.sprint, required this.canEdit, required this.onAction, this.today});

  final Sprint sprint;
  final bool canEdit;
  final ValueChanged<String> onAction;

  /// For tests; defaults to now.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final s = sprint;
    final usePoints = s.points > 0;
    final progress = usePoints ? s.donePoints / s.points : (s.itemCount == 0 ? 0.0 : s.doneCount / s.itemCount);
    final daysLeft = s.daysLeft(today ?? DateTime.now());
    final dates = [
      if (s.startDate != null) DfFormat.monthDay(context, s.startDate!),
      if (s.endDate != null) DfFormat.monthDay(context, s.endDate!),
    ].join(' – ');
    final over = s.overCapacityBy > 0;
    final stateColor = s.isActive ? DfColors.statusGreen : DfColors.statusBlue;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(s.isActive ? Icons.play_circle_fill_rounded : Icons.schedule_rounded, size: 20, color: stateColor),
        const SizedBox(width: DfSpacing.xs),
        Flexible(child: Text(s.name, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: DfSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs, vertical: 2),
          decoration: BoxDecoration(color: stateColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(DfRadius.pill)),
          child: Text(s.isActive ? l10n.agileSprintActive : l10n.agileSprintPlanned, style: text.labelSmall?.copyWith(color: stateColor)),
        ),
        const Spacer(),
        if (canEdit)
          PopupMenuButton<String>(
            tooltip: l10n.agileSprintOptions,
            onSelected: onAction,
            itemBuilder: (context) => [
              PopupMenuItem(value: 'edit', child: Text(l10n.agileEditSprint)),
              if (s.isPlanned) PopupMenuItem(value: 'delete', child: Text(l10n.commonDelete, style: const TextStyle(color: DfColors.danger))),
            ],
          ),
      ]),
      if (dates.isNotEmpty || daysLeft != null)
        Text(
          [
            if (dates.isNotEmpty) dates,
            if (s.isActive && daysLeft != null)
              daysLeft > 0
                  ? l10n.agileDaysLeft(daysLeft)
                  : daysLeft == 0
                      ? l10n.agileEndsToday
                      : l10n.agileOverdueDays(-daysLeft),
          ].join(' · '),
          style: text.bodySmall?.copyWith(color: s.isActive && (daysLeft ?? 1) < 0 ? DfColors.danger : null),
        ),
      if (s.goal != null && s.goal!.isNotEmpty) ...[
        const SizedBox(height: DfSpacing.xxs),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.flag_outlined, size: 16, color: DfColors.textTertiary),
          const SizedBox(width: DfSpacing.xxs),
          Expanded(child: Text(s.goal!, style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic))),
        ]),
      ],
      const SizedBox(height: DfSpacing.xs),
      Semantics(
        label: l10n.agileProgressLabel((progress * 100).round()),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DfRadius.pill),
          child: LinearProgressIndicator(
            value: progress.clamp(0, 1).toDouble(),
            minHeight: 6,
            color: DfColors.statusGreen,
            backgroundColor: DfColors.statusGrey.withValues(alpha: 0.35),
          ),
        ),
      ),
      const SizedBox(height: DfSpacing.xxs),
      Wrap(spacing: DfSpacing.sm, runSpacing: 2, children: [
        Text(
          usePoints
              ? l10n.agilePointsDone(formatAmount(context, s.donePoints), formatAmount(context, s.points))
              : l10n.agileItemsDone(s.doneCount, s.itemCount),
          style: text.bodySmall,
        ),
        Text(
          s.capacityPoints == null
              ? l10n.agileCommittedPoints(formatAmount(context, s.points))
              : l10n.agileCommittedOfCapacity(formatAmount(context, s.points), formatAmount(context, s.capacityPoints!)),
          key: ValueKey('capacity-${s.id}'),
          style: text.bodySmall?.copyWith(color: over ? DfColors.danger : null, fontWeight: over ? FontWeight.w600 : null),
        ),
        if (over) Text(l10n.agileOverCapacity(formatAmount(context, s.overCapacityBy)), style: text.bodySmall?.copyWith(color: DfColors.danger)),
        if (s.unestimatedCount > 0) Text(l10n.agileUnestimated(s.unestimatedCount), style: text.bodySmall),
      ]),
      if (canEdit && !s.isClosed)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: s.isActive
              ? TextButton(key: ValueKey('complete-${s.id}'), onPressed: () => onAction('complete'), child: Text(l10n.agileCompleteSprint))
              : TextButton(key: ValueKey('start-${s.id}'), onPressed: () => onAction('start'), child: Text(l10n.agileStartSprint)),
        ),
    ]);
  }
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.sectionId,
    required this.header,
    required this.items,
    required this.settings,
    required this.canEdit,
    required this.emptyText,
    required this.onMove,
    required this.onMenu,
  });

  final String? sectionId;
  final Widget header;
  final List<AgileItem> items;
  final AgileSettings settings;
  final bool canEdit;
  final String emptyText;
  final ValueChanged<BacklogMove> onMove;
  final ValueChanged<AgileItem> onMenu;

  /// Drop on row [index]: rank before it (no-op when that keeps the order).
  void _dropBefore(_Drag drag, int index) {
    final target = items[index];
    if (target.itemId == drag.item.itemId) return;
    final from = items.indexWhere((i) => i.itemId == drag.item.itemId);
    if (drag.sectionId == sectionId && from >= 0 && from == index - 1) return;
    onMove((item: drag.item, toSprintId: sectionId, beforeId: target.itemId, afterId: null));
  }

  /// Drop at the end of the section.
  void _dropAtEnd(_Drag drag) {
    final others = items.where((i) => i.itemId != drag.item.itemId).toList();
    if (drag.sectionId == sectionId && (others.isEmpty || items.last.itemId == drag.item.itemId)) return;
    onMove((item: drag.item, toSprintId: sectionId, beforeId: null, afterId: others.lastOrNull?.itemId));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? DfColors.surfaceDark : DfColors.surface,
        borderRadius: BorderRadius.circular(DfRadius.lg),
        border: Border.all(color: isDark ? DfColors.borderDark : DfColors.border),
      ),
      padding: const EdgeInsets.all(DfSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        const SizedBox(height: DfSpacing.xs),
        for (final (i, item) in items.indexed)
          DragTarget<_Drag>(
            onWillAcceptWithDetails: (d) => canEdit && d.data.item.itemId != item.itemId,
            onAcceptWithDetails: (d) => _dropBefore(d.data, i),
            builder: (context, candidates, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (candidates.isNotEmpty) Container(height: 3, color: DfColors.primary),
              _ItemRow(
                item: item,
                sectionId: sectionId,
                type: settings.type(item.typeId),
                canEdit: canEdit,
                onMenu: () => onMenu(item),
              ),
            ]),
          ),
        // End of the section: the drop zone for "last" and for empty sections.
        DragTarget<_Drag>(
          onWillAcceptWithDetails: (_) => canEdit,
          onAcceptWithDetails: (d) => _dropAtEnd(d.data),
          builder: (context, candidates, _) => AnimatedContainer(
            key: ValueKey('drop-end-${sectionId ?? 'backlog'}'),
            duration: const Duration(milliseconds: 120),
            height: items.isEmpty ? 56 : 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: candidates.isNotEmpty ? DfColors.primary.withValues(alpha: 0.10) : null,
              borderRadius: BorderRadius.circular(DfRadius.sm),
              border: items.isEmpty ? Border.all(color: isDark ? DfColors.borderStrongDark : DfColors.borderStrong) : null,
            ),
            child: items.isEmpty ? Text(emptyText, style: Theme.of(context).textTheme.bodySmall) : null,
          ),
        ),
      ]),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.sectionId, required this.type, required this.canEdit, required this.onMenu});

  final AgileItem item;
  final String? sectionId;
  final ItemTypeDef? type;
  final bool canEdit;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final drag = _Drag(item, sectionId);
    final feedback = Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(DfRadius.md),
      color: isDark ? DfColors.surfaceAltDark : DfColors.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm, vertical: DfSpacing.xs),
          child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
        ),
      ),
    );

    final row = InkWell(
      onTap: () => context.push('/items/${item.itemId}'),
      borderRadius: BorderRadius.circular(DfRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: DfSpacing.xxs),
        child: Row(children: [
          if (canEdit)
            Draggable<_Drag>(
              key: ValueKey('drag-${item.itemId}'),
              data: drag,
              affinity: Axis.vertical,
              feedback: feedback,
              child: Semantics(
                label: l10n.agileDragToRank,
                child: const MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Padding(
                    padding: EdgeInsets.all(DfSpacing.xxs),
                    child: Icon(Icons.drag_indicator_rounded, size: 20, color: DfColors.textTertiary),
                  ),
                ),
              ),
            ),
          Tooltip(
            message: type?.name ?? l10n.agileNoType,
            child: Icon(itemTypeIcon(type?.icon), size: 18, color: DfColors.token(type?.color ?? 'grey')),
          ),
          const SizedBox(width: DfSpacing.xs),
          Expanded(
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(
                decoration: item.done ? TextDecoration.lineThrough : null,
                color: item.done ? (isDark ? DfColors.textTertiaryDark : DfColors.textTertiary) : null,
              ),
            ),
          ),
          const SizedBox(width: DfSpacing.xs),
          Text('#${item.serial}', style: text.labelSmall),
          if (item.flagged) ...[
            const SizedBox(width: DfSpacing.xxs),
            Tooltip(
              message: l10n.agileMissingRequired(item.missingRequiredColumnIds.length),
              child: const Icon(Icons.warning_amber_rounded, size: 18, color: DfColors.accentAmber),
            ),
          ],
          const SizedBox(width: DfSpacing.xs),
          Container(
            constraints: const BoxConstraints(minWidth: 28),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
              borderRadius: BorderRadius.circular(DfRadius.pill),
            ),
            child: Text(
              item.estimate == null ? '–' : formatAmount(context, item.estimate!),
              textAlign: TextAlign.center,
              semanticsLabel: item.estimate == null ? l10n.agileNotEstimated : l10n.agileEstimateLabel(formatAmount(context, item.estimate!)),
              style: text.labelMedium,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.more_horiz_rounded, size: 20),
            tooltip: l10n.agileItemOptions(context.term.item.one, context.term.item.oneCap),
            onPressed: onMenu,
          ),
        ]),
      ),
    );
    if (!canEdit) return row;
    return LongPressDraggable<_Drag>(data: drag, feedback: feedback, child: row);
  }
}
