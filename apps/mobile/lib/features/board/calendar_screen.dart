import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/calendar/calendar_prefs.dart';
import '../../core/calendar/ethiopian_calendar.dart';
import '../../core/models/models.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_button.dart';
import '../../ui/widgets/df_misc.dart';
import 'board_controller.dart';
import 'view_engine.dart';

/// Month calendar over a board's date (or timeline) column.
///
/// With a [viewId] the saved view's filters apply and its `dateColumnId`
/// picks the column; changing the column is written back to the view.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key, required this.boardId, this.viewId});

  final String boardId;
  final String? viewId;

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  /// A day inside the shown month (Gregorian or Ethiopian, per the prefs).
  int _anchor = dateTimeToJdn(DateTime.now());
  DateTime? _selectedDay;
  String? _dateColumnId;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(boardControllerProvider(widget.boardId));
    final controller = ref.read(boardControllerProvider(widget.boardId).notifier);
    final auth = ref.watch(authControllerProvider);
    final meUserId = auth is SignedIn ? auth.me.id : null;
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final prefs = CalendarPrefs.of(context);
    final shown = _shownMonth(_anchor, prefs.ethiopian);

    final board = state.value;
    final view = board?.views.where((v) => v.id == widget.viewId).firstOrNull;
    final config = view == null ? const ViewConfig.empty() : ViewConfig.fromJson(view.config);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.pop()),
        centerTitle: false,
        titleSpacing: 0,
        title: state.maybeWhen(
          data: (board) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(board.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(view?.name ?? l10n.boardViewTypeCalendar, style: text.labelSmall),
            ],
          ),
          orElse: () => Text(l10n.boardViewTypeCalendar),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_rows_outlined),
            tooltip: l10n.boardTableViewTooltip,
            onPressed: () => context.pushReplacement('/boards/${widget.boardId}'),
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
              onPressed: () => ref.invalidate(boardControllerProvider(widget.boardId)),
            ),
          ]),
        ),
        data: (board) {
          final dateColumns = board.itemColumns.where((c) => c.type == 'date' || c.type == 'timeline').toList();
          if (dateColumns.isEmpty) return _NoDateColumn(boardId: widget.boardId);
          final wantedId = _dateColumnId ?? config.dateColumnId;
          final dateColumn = dateColumns.firstWhere(
            (c) => c.id == wantedId,
            orElse: () => dateColumns.firstWhere((c) => c.type == 'date', orElse: () => dateColumns.first),
          );

          // date (yyyy-MM-dd) → items due that day, with their group color.
          // Subitems ride inside their parents and are not placed.
          final groups = applyView(board, config, ViewContext.forBoard(board, meUserId: meUserId, calendar: prefs));
          final byDay = <String, List<(BoardItem, String)>>{};
          for (final group in groups) {
            for (final item in group.items) {
              final cell = item.values[dateColumn.id];
              final raw = cell is Map<String, dynamic>
                  ? (dateColumn.type == 'timeline' ? cell['from'] : cell['date']) as String?
                  : null;
              if (raw == null) continue;
              byDay.putIfAbsent(raw, () => []).add((item, group.color));
            }
          }

          final selectedKey =
              _selectedDay == null ? null : DateFormat('yyyy-MM-dd').format(_selectedDay!);
          final dayItems = selectedKey == null ? const <(BoardItem, String)>[] : byDay[selectedKey] ?? const [];

          return Column(children: [
            if (dateColumns.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(DfSpacing.md, DfSpacing.xs, DfSpacing.md, 0),
                child: Row(children: [
                  Text(l10n.boardCalendarDatesFrom, style: text.labelMedium),
                  const SizedBox(width: DfSpacing.xs),
                  DropdownButton<String>(
                    value: dateColumn.id,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final column in dateColumns)
                        DropdownMenuItem(value: column.id, child: Text(column.title)),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _dateColumnId = value);
                      if (view != null && board.canEdit) {
                        _persist(controller, view, config.copyWith(dateColumnId: () => value));
                      }
                    },
                  ),
                ]),
              ),
            _MonthHeader(
              month: shown,
              onPrevious: () => setState(() => _anchor = _shownMonth(_anchor, prefs.ethiopian, -1).from),
              onNext: () => setState(() => _anchor = _shownMonth(_anchor, prefs.ethiopian, 1).from),
              onToday: () => setState(() {
                _anchor = dateTimeToJdn(DateTime.now());
                _selectedDay = DateTime.now();
              }),
            ),
            _MonthGrid(
              month: shown,
              prefs: prefs,
              byDay: byDay,
              selectedDay: _selectedDay,
              onSelect: (day) => setState(() => _selectedDay = day),
            ),
            const Divider(height: 1),
            Expanded(
              child: _selectedDay == null
                  ? Center(child: Text(l10n.boardCalendarSelectDay(context.term.item.many, context.term.item.manyCap), style: text.bodySmall))
                  : dayItems.isEmpty
                      ? Center(
                          child: Text(
                            l10n.boardCalendarNothingDue(DfFormat.monthDay(context, _selectedDay!)),
                            style: text.bodySmall,
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(DfSpacing.md),
                          children: [
                            for (final (index, entry) in dayItems.indexed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: DfSpacing.xs),
                                child: DfCard(
                                  padding: const EdgeInsets.all(DfSpacing.sm),
                                  onTap: () => context.push('/items/${entry.$1.id}'),
                                  child: Row(children: [
                                    Container(
                                      width: 3,
                                      height: 30,
                                      margin: const EdgeInsets.only(right: DfSpacing.xs),
                                      decoration: BoxDecoration(
                                        color: DfColors.token(entry.$2),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        entry.$1.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodyMedium,
                                      ),
                                    ),
                                  ]),
                                ),
                              )
                                  .animate(delay: DfMotion.staggerStep * index)
                                  .fadeIn(duration: DfMotion.expressiveShort, curve: DfMotion.enter)
                                  .slideY(
                                    begin: 0.08,
                                    end: 0,
                                    duration: DfMotion.expressiveShort,
                                    curve: DfMotion.enter,
                                  ),
                          ],
                        ),
            ),
          ]);
        },
      ),
    );
  }

  Future<void> _persist(BoardController controller, BoardView view, ViewConfig config) async {
    try {
      await controller.updateViewConfig(view.id, config.toJson());
    } on ApiException catch (e) {
      if (mounted) showDfToast(context, e.message, icon: Icons.error_outline_rounded);
    }
  }
}

/// The month containing [anchor], shifted by [delta]: an Ethiopian month
/// (Pagume included) when [ethiopian], else a Gregorian one.
JdnRange _shownMonth(int anchor, bool ethiopian, [int delta = 0]) {
  if (ethiopian) return ecMonthRange(anchor, delta);
  final gc = jdnToGc(anchor);
  final first = DateTime(gc.year, gc.month + delta, 1);
  final last = DateTime(first.year, first.month + 1, 0);
  return JdnRange(dateTimeToJdn(first), dateTimeToJdn(last));
}

/// "September 2024", or "Meskerem 2017" with "Sep 11 – Oct 10, 2024" beneath
/// in `both` mode.
Widget _monthTitle(BuildContext context, JdnRange month) {
  final prefs = CalendarPrefs.of(context);
  final text = Theme.of(context).textTheme;
  final first = jdnToDateTime(month.from);
  if (!prefs.ethiopian) return Text(DfFormat.monthYear(context, first), style: text.titleMedium);
  final ec = jdnToEc(month.from);
  final title = Text(ecMonthYear(ec.year, ec.month, locale: context.localeTag), key: const Key('calendar-month-title'), style: text.titleMedium);
  if (!prefs.both) return title;
  final f = DateFormat.MMMd(context.localeTag);
  final span = '${f.format(first)} – ${f.format(jdnToDateTime(month.to))}, ${jdnToDateTime(month.to).year}';
  return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
    title,
    Text(span, style: text.labelSmall),
  ]);
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final JdnRange month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
      child: Row(children: [
        Flexible(child: _monthTitle(context, month)),
        const Spacer(),
        TextButton(onPressed: onToday, child: Text(l10n.timeToday)),
        IconButton(
          icon: const Icon(Icons.chevron_left_rounded),
          tooltip: l10n.boardCalendarPreviousMonth,
          onPressed: onPrevious,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right_rounded),
          tooltip: l10n.boardCalendarNextMonth,
          onPressed: onNext,
        ),
      ]),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.prefs,
    required this.byDay,
    required this.selectedDay,
    required this.onSelect,
  });

  final JdnRange month;
  final CalendarPrefs prefs;
  final Map<String, List<(BoardItem, String)>> byDay;
  final DateTime? selectedDay;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Weeks start on the organisation's week start (settings `weekStart`).
    final firstDayOfWeek = prefs.firstWeekday % 7; // 0 = Sunday … 6 = Saturday
    final leading = month.from - weekRange(month.from, prefs.weekStart).from;
    final weekdayFormat = DateFormat.E(context.localeTag);
    // 2023-01-01 was a Sunday, so day 1 + n is weekday index n.
    final weekdayLabels = [
      for (var i = 0; i < 7; i++)
        weekdayFormat.format(DateTime(2023, 1, 1 + (firstDayOfWeek + i) % 7)).toUpperCase(),
    ];
    final daysInMonth = month.to - month.from + 1;
    final today = DateTime.now();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DfSpacing.sm),
      child: Column(children: [
        Row(children: [
          for (final label in weekdayLabels)
            Expanded(child: Center(child: Text(label, maxLines: 1, style: text.labelSmall))),
        ]),
        const SizedBox(height: DfSpacing.xxs),
        for (var week = 0; week < ((leading + daysInMonth + 6) ~/ 7); week++)
          Row(children: [
            for (var weekday = 0; weekday < 7; weekday++)
              Expanded(
                child: Builder(builder: (context) {
                  final dayNumber = week * 7 + weekday - leading + 1;
                  if (dayNumber < 1 || dayNumber > daysInMonth) return const SizedBox(height: 44);
                  final jdn = month.from + dayNumber - 1;
                  final day = jdnToDateTime(jdn);
                  final key = jdnToIso(jdn);
                  final entries = byDay[key] ?? const [];
                  final isToday =
                      day.year == today.year && day.month == today.month && day.day == today.day;
                  final isSelected = selectedDay != null &&
                      day.year == selectedDay!.year &&
                      day.month == selectedDay!.month &&
                      day.day == selectedDay!.day;

                  return InkWell(
                    onTap: () => onSelect(day),
                    borderRadius: BorderRadius.circular(DfRadius.sm),
                    child: AnimatedContainer(
                      duration: DfMotion.productiveLong,
                      curve: DfMotion.transition,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSelected ? DfColors.primary.withValues(alpha: 0.15) : null,
                        borderRadius: BorderRadius.circular(DfRadius.sm),
                        border: isToday ? Border.all(color: DfColors.primary) : null,
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(
                          '$dayNumber',
                          key: Key('calendar-day-$key'),
                          style: text.bodySmall?.copyWith(
                            fontWeight: isToday || isSelected ? FontWeight.w700 : FontWeight.w400,
                            color: isSelected ? DfColors.primary : null,
                          ),
                        ),
                        // `both`: the Gregorian day as a secondary number.
                        if (prefs.both)
                          Text('${day.day}', style: text.labelSmall?.copyWith(fontSize: 9, color: DfColors.textTertiary)),
                        SizedBox(
                          height: 6,
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            for (final entry in entries.take(3))
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  color: DfColors.token(entry.$2),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ]),
                        ),
                      ]),
                    ),
                  );
                }),
              ),
          ]),
        const SizedBox(height: DfSpacing.xs),
      ]),
    );
  }
}

class _NoDateColumn extends StatelessWidget {
  const _NoDateColumn({required this.boardId});

  final String boardId;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DfSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.calendar_month_outlined, size: 34, color: DfColors.textTertiary),
          const SizedBox(height: DfSpacing.sm),
          Text(l10n.boardCalendarNoDateTitle, style: text.titleMedium),
          const SizedBox(height: DfSpacing.xxs),
          Text(
            l10n.boardCalendarNoDateBody(context.term.item.many, context.term.item.manyCap),
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
          const SizedBox(height: DfSpacing.md),
          DfButton(
            label: l10n.boardBackToTable,
            variant: DfButtonVariant.tonal,
            expand: false,
            onPressed: () => context.pushReplacement('/boards/$boardId'),
          ),
        ]),
      ),
    );
  }
}
