import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/calendar/ethiopian_calendar.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_avatar.dart';
import 'board_view_scaffold.dart';
import 'cell_editors.dart' show promptForText;
import 'schedule_data.dart';

const _weekCount = 8;

/// Default weekly capacity: hours when an effort column is set, else items.
const _defaultEffort = 40.0;
const _defaultItems = 5.0;

/// Workload: how much each person (or team) carries per week, against a
/// weekly capacity. Tapping a week lists the items behind the number.
class WorkloadScreen extends ConsumerWidget {
  const WorkloadScreen({super.key, required this.boardId, this.viewId});

  final String boardId;
  final String? viewId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return BoardViewScaffold(
      boardId: boardId,
      viewId: viewId,
      typeLabel: l10n.boardViewTypeWorkload,
      builder: (context, data) {
        final columns = data.board.itemColumns;
        final dates = columns.where((c) => c.type == 'date' || c.type == 'timeline').toList();
        final people = columns.where((c) => c.type == 'people').toList();
        if (dates.isEmpty || people.isEmpty) {
          return MissingColumnNotice(
            boardId: boardId,
            icon: Icons.groups_outlined,
            title: people.isEmpty ? l10n.workloadNoPeopleTitle : l10n.boardCalendarNoDateTitle,
            body: people.isEmpty ? l10n.workloadNoPeopleBody(context.term.item.many) : l10n.scheduleNoDateBody(context.term.item.many),
          );
        }
        return _WorkloadBody(data: data, dates: dates, people: people);
      },
    );
  }
}

class _WorkloadBody extends StatefulWidget {
  const _WorkloadBody({required this.data, required this.dates, required this.people});

  final BoardViewData data;
  final List<BoardColumn> dates;
  final List<BoardColumn> people;

  @override
  State<_WorkloadBody> createState() => _WorkloadBodyState();
}

class _WorkloadBodyState extends State<_WorkloadBody> {
  /// First shown week, relative to this one.
  int _offset = 0;

  /// Choices made here win over the saved view (which some people may not edit).
  late var _config = widget.data.config;

  void _change(void Function() change) {
    setState(change);
    widget.data.save(_config);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final board = widget.data.board;
    final prefs = CalendarPrefs.of(context);

    BoardColumn pick(List<BoardColumn> columns, String? id, String preferred) => columns.firstWhere(
          (c) => c.id == id,
          orElse: () => columns.firstWhere((c) => c.type == preferred, orElse: () => columns.first),
        );
    final dates = pick(widget.dates, _config.dateColumnId, 'timeline');
    final people = pick(widget.people, _config.peopleColumnId, 'people');
    final numbers = board.itemColumns.where((c) => c.type == 'number').toList();
    final effort = numbers.where((c) => c.id == _config.effortColumnId).firstOrNull;
    final capacity = _config.capacity ?? (effort == null ? _defaultItems : _defaultEffort);

    final thisWeek = weekRange(dateTimeToJdn(DateTime.now()), prefs.weekStart).from;
    final weeks = [
      for (var i = 0; i < _weekCount; i++) JdnRange(thisWeek + (_offset + i) * 7, thisWeek + (_offset + i) * 7 + 6),
    ];
    final workload = computeWorkload(
      board: board,
      items: [for (final g in widget.data.groups) ...g.items],
      dates: dates,
      people: people,
      effort: effort,
      weeks: weeks,
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
        child: Wrap(spacing: DfSpacing.md, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: l10n.workloadEarlier,
              onPressed: () => setState(() => _offset -= 4),
            ),
            TextButton(onPressed: () => setState(() => _offset = 0), child: Text(l10n.timeToday)),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: l10n.workloadLater,
              onPressed: () => setState(() => _offset += 4),
            ),
          ]),
          if (widget.dates.length > 1)
            ViewSettingDropdown(
              label: l10n.boardCalendarDatesFrom,
              value: dates.id,
              options: [for (final c in widget.dates) (id: c.id, label: c.title)],
              onChanged: (v) => _change(() => _config = _config.copyWith(dateColumnId: () => v)),
            ),
          if (widget.people.length > 1)
            ViewSettingDropdown(
              label: l10n.workloadPeopleFrom,
              value: people.id,
              options: [for (final c in widget.people) (id: c.id, label: c.title)],
              onChanged: (v) => _change(() => _config = _config.copyWith(peopleColumnId: () => v)),
            ),
          if (numbers.isNotEmpty)
            ViewSettingDropdown(
              label: l10n.workloadEffortFrom,
              value: effort?.id,
              options: [
                (id: null, label: l10n.workloadCountItems(context.term.item.many)),
                for (final c in numbers) (id: c.id, label: c.title),
              ],
              // The old capacity was in the other unit.
              onChanged: (v) => _change(() => _config = _config.copyWith(effortColumnId: () => v, capacity: () => null)),
            ),
          TextButton.icon(
            key: const Key('workload-capacity'),
            icon: const Icon(Icons.speed_rounded, size: 18),
            label: Text(l10n.workloadCapacity(DfFormat.number(context, capacity))),
            onPressed: () => _editCapacity(capacity),
          ),
        ]),
      ),
      const Divider(height: 1),
      if (workload.unscheduled > 0 || workload.unassigned > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
          child: Text(
            l10n.workloadLeftOut(workload.unscheduled, workload.unassigned),
            key: const Key('workload-left-out'),
            style: text.bodySmall,
          ),
        ),
      Expanded(
        child: workload.rows.isEmpty
            ? Center(child: Text(l10n.workloadNobody, style: text.bodySmall))
            : LayoutBuilder(builder: (context, constraints) {
                final nameWidth = constraints.maxWidth < 600 ? 120.0 : 200.0;
                final cellWidth = ((constraints.maxWidth - nameWidth) / _weekCount).clamp(64.0, 160.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: nameWidth + cellWidth * _weekCount,
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: DfSpacing.xs),
                        child: Row(children: [
                          SizedBox(width: nameWidth),
                          for (final week in weeks)
                            SizedBox(
                              width: cellWidth,
                              child: Text(
                                DfFormat.monthDay(context, jdnToDateTime(week.from)),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelSmall?.copyWith(
                                  color: week.from == thisWeek ? DfColors.primary : null,
                                  fontWeight: week.from == thisWeek ? FontWeight.w700 : null,
                                ),
                              ),
                            ),
                        ]),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: workload.rows.length,
                          itemExtent: 56,
                          itemBuilder: (context, index) {
                            final row = workload.rows[index];
                            return Row(children: [
                              SizedBox(
                                width: nameWidth,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xs),
                                  child: Row(children: [
                                    row.isTeam
                                        ? const Icon(Icons.groups_rounded, size: 24, color: DfColors.textSecondary)
                                        : DfAvatar(name: row.name, seed: row.id, size: 24),
                                    const SizedBox(width: DfSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        row.name.isEmpty ? l10n.workloadFormerMember : row.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall,
                                      ),
                                    ),
                                  ]),
                                ),
                              ),
                              for (final (i, week) in weeks.indexed)
                                SizedBox(
                                  width: cellWidth,
                                  child: _LoadCell(row: row, week: i, capacity: capacity, weekStart: jdnToDateTime(week.from)),
                                ),
                            ]);
                          },
                        ),
                      ),
                    ]),
                  ),
                );
              }),
      ),
    ]);
  }

  Future<void> _editCapacity(double current) async {
    final l10n = context.l10n;
    final raw = await promptForText(
      context,
      title: l10n.workloadCapacityTitle,
      initial: current == current.roundToDouble() ? '${current.toInt()}' : '$current',
    );
    final value = double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
    if (!mounted || value == null || value <= 0 || value > 100000) return;
    _change(() => _config = _config.copyWith(capacity: () => value));
  }
}

class _LoadCell extends StatelessWidget {
  const _LoadCell({required this.row, required this.week, required this.capacity, required this.weekStart});

  final WorkloadRow row;
  final int week;
  final double capacity;
  final DateTime weekStart;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final load = row.load[week];
    final items = row.items[week];
    final ratio = load / capacity;
    // Rounded like the number shown, so "40 of 40" is never marked as over.
    final over = double.parse(load.toStringAsFixed(1)) > capacity;
    final color = over ? DfColors.statusRed : ratio > 0.8 ? DfColors.statusAmber : DfColors.statusGreen;
    final value = DfFormat.number(context, double.parse(load.toStringAsFixed(1)));
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.all(3),
      child: Semantics(
        button: true,
        label: '${row.name}, ${DfFormat.monthDay(context, weekStart)}: $value${over ? ', ${l10n.workloadOver}' : ''}',
        excludeSemantics: true,
        child: InkWell(
          key: Key('load-${row.id}-$week'),
          borderRadius: BorderRadius.circular(DfRadius.sm),
          onTap: () => _showItems(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DfRadius.sm),
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: color.withValues(alpha: 0.12)),
              // How full the week is, filling from the bottom.
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: ratio.clamp(0.0, 1.0),
                  widthFactor: 1,
                  child: ColoredBox(color: color.withValues(alpha: 0.35)),
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(value, style: Theme.of(context).textTheme.titleSmall),
                // Not by colour alone.
                if (over) const Icon(Icons.priority_high_rounded, size: 14, color: DfColors.statusRed),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  void _showItems(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(DfSpacing.md),
        children: [
          Text(row.name, style: Theme.of(sheetContext).textTheme.titleMedium),
          Text(context.l10n.workloadWeekOf(DfFormat.monthDay(context, weekStart)), style: Theme.of(sheetContext).textTheme.bodySmall),
          const SizedBox(height: DfSpacing.xs),
          for (final item in row.items[week])
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(item.name),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push('/items/${item.id}');
              },
            ),
        ],
      ),
    );
  }
}
