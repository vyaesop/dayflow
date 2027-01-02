import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_errors.dart';
import '../../core/calendar/ethiopian_calendar.dart';
import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../l10n/terminology.dart';
import '../../ui/widgets/df_misc.dart';
import 'board_controller.dart';
import 'board_view_scaffold.dart';
import 'calendar_screen.dart' show shownMonth;
import 'schedule_data.dart';

const _rowHeight = 40.0;
const _barInset = 7.0;
const _headerHeight = 44.0;

/// Pixels per day at each scale.
const _dayWidth = {'day': 34.0, 'week': 13.0, 'month': 4.5};

/// Timeline (Gantt) over a board's date or timeline column: one row per item,
/// arrows for dependencies, bars that can be dragged and stretched.
///
/// Tapping a row opens the item, where the dates can also be edited without
/// dragging.
class TimelineScreen extends ConsumerWidget {
  const TimelineScreen({super.key, required this.boardId, this.viewId});

  final String boardId;
  final String? viewId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return BoardViewScaffold(
      boardId: boardId,
      viewId: viewId,
      typeLabel: l10n.boardViewTypeTimeline,
      builder: (context, data) {
        final dateColumns = data.board.itemColumns.where((c) => c.type == 'date' || c.type == 'timeline').toList();
        if (dateColumns.isEmpty) {
          return MissingColumnNotice(
            boardId: boardId,
            icon: Icons.view_timeline_outlined,
            title: l10n.boardCalendarNoDateTitle,
            body: l10n.scheduleNoDateBody(context.term.item.many),
          );
        }
        return _TimelineBody(data: data, dateColumns: dateColumns);
      },
    );
  }
}

class _TimelineBody extends ConsumerStatefulWidget {
  const _TimelineBody({required this.data, required this.dateColumns});

  final BoardViewData data;
  final List<BoardColumn> dateColumns;

  @override
  ConsumerState<_TimelineBody> createState() => _TimelineBodyState();
}

class _Row {
  const _Row({required this.group, this.item, this.span});

  final BoardGroup group;

  /// Null for a group header.
  final BoardItem? item;
  final JdnRange? span;
}

class _TimelineBodyState extends ConsumerState<_TimelineBody> {
  final _horizontal = ScrollController();
  final _today = dateTimeToJdn(DateTime.now());

  // Choices made here win over the saved view (which some people may not edit).
  String? _dateColumnId;
  String? _zoom;

  /// The bar being dragged and how far.
  ({String itemId, BarDrag part, double dx})? _drag;
  bool _scrolledToToday = false;

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  void _scrollTo(int jdn, JdnRange range, double dayWidth, {bool animate = true}) {
    if (!_horizontal.hasClients) return;
    final position = _horizontal.position;
    final target = ((jdn - range.from) * dayWidth - position.viewportDimension * 0.2).clamp(0.0, position.maxScrollExtent);
    if (animate) {
      _horizontal.animateTo(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    } else {
      _horizontal.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final data = widget.data;
    final board = data.board;
    final wanted = _dateColumnId ?? data.config.dateColumnId;
    final column = widget.dateColumns.firstWhere(
      (c) => c.id == wanted,
      // A timeline column has lengths to show; prefer it over a single date.
      orElse: () => widget.dateColumns.firstWhere((c) => c.type == 'timeline', orElse: () => widget.dateColumns.first),
    );
    final zoom = _zoom ?? data.config.zoom ?? 'week';
    final dayWidth = _dayWidth[zoom] ?? _dayWidth['week']!;

    final rows = <_Row>[
      for (final group in data.groups)
        if (group.items.isNotEmpty) ...[
          _Row(group: group),
          for (final item in group.items) _Row(group: group, item: item, span: spanOfItem(item, column)),
        ],
    ];
    // Not from the dragged position: the axis must hold still under the pointer.
    final range = timelineRange([for (final r in rows) ?r.span], _today);
    final nameWidth = MediaQuery.sizeOf(context).width < 600 ? 132.0 : 220.0;
    final chartWidth = (range.to - range.from + 1) * dayWidth;

    if (!_scrolledToToday) {
      _scrolledToToday = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollTo(_today, range, dayWidth, animate: false);
      });
    }

    final links = _links(rows, board.itemColumns, range, dayWidth);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.md, vertical: DfSpacing.xs),
        child: Wrap(spacing: DfSpacing.md, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: 'day', label: Text(l10n.timelineZoomDay)),
              ButtonSegment(value: 'week', label: Text(l10n.timelineZoomWeek)),
              ButtonSegment(value: 'month', label: Text(l10n.timelineZoomMonth)),
            ],
            selected: {zoom},
            onSelectionChanged: (value) {
              setState(() {
                _zoom = value.single;
                _scrolledToToday = false;
              });
              data.save(data.config.copyWith(zoom: () => value.single));
            },
          ),
          TextButton(onPressed: () => _scrollTo(_today, range, dayWidth), child: Text(l10n.timeToday)),
          if (widget.dateColumns.length > 1)
            ViewSettingDropdown(
              label: l10n.boardCalendarDatesFrom,
              value: column.id,
              options: [for (final c in widget.dateColumns) (id: c.id, label: c.title)],
              onChanged: (value) {
                setState(() => _dateColumnId = value);
                data.save(data.config.copyWith(dateColumnId: () => value));
              },
            ),
        ]),
      ),
      const Divider(height: 1),
      Expanded(
        child: Scrollbar(
          controller: _horizontal,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: nameWidth + chartWidth,
              child: Column(children: [
                SizedBox(
                  height: _headerHeight,
                  child: Row(children: [
                    SizedBox(width: nameWidth),
                    SizedBox(width: chartWidth, child: _Header(range: range, dayWidth: dayWidth, zoom: zoom)),
                  ]),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemExtent: _rowHeight,
                    itemBuilder: (context, index) => _buildRow(
                      context,
                      row: rows[index],
                      index: index,
                      column: column,
                      range: range,
                      dayWidth: dayWidth,
                      nameWidth: nameWidth,
                      links: links,
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _buildRow(
    BuildContext context, {
    required _Row row,
    required int index,
    required BoardColumn column,
    required JdnRange range,
    required double dayWidth,
    required double nameWidth,
    required List<_Link> links,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final item = row.item;
    final color = DfColors.token(row.group.color);

    return Stack(children: [
      Positioned(
        left: nameWidth,
        right: 0,
        top: 0,
        bottom: 0,
        child: CustomPaint(
          painter: _RowPainter(
            index: index,
            range: range,
            dayWidth: dayWidth,
            today: _today,
            showWeekends: dayWidth >= _dayWidth['week']! && item != null,
            line: isDark ? DfColors.borderDark : DfColors.border,
            shade: isDark ? DfColors.surfaceAltDark : DfColors.surfaceAlt,
            linkColor: isDark ? DfColors.textSecondaryDark : DfColors.textSecondary,
            links: [for (final l in links) if (l.touches(index)) l],
          ),
        ),
      ),
      if (item != null && row.span != null)
        _buildBar(context, item: item, span: row.span!, column: column, color: color, range: range, dayWidth: dayWidth, nameWidth: nameWidth),
      // The name stays put while the chart scrolls beneath it.
      ListenableBuilder(
        listenable: _horizontal,
        builder: (context, child) => Positioned(
          left: _horizontal.hasClients ? math.max(0, _horizontal.offset) : 0,
          top: 0,
          bottom: 0,
          width: nameWidth,
          child: child!,
        ),
        child: Material(
          color: isDark ? DfColors.surfaceDark : DfColors.surface,
          shape: Border(right: BorderSide(color: isDark ? DfColors.borderDark : DfColors.border)),
          child: InkWell(
            onTap: item == null ? null : () => context.push('/items/${item.id}'),
            child: Padding(
              padding: EdgeInsets.only(left: item == null ? DfSpacing.xs : DfSpacing.md, right: DfSpacing.xs),
              child: Row(children: [
                Expanded(
                  child: Text(
                    item?.name ?? row.group.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: item == null ? theme.textTheme.titleSmall?.copyWith(color: color) : theme.textTheme.bodySmall,
                  ),
                ),
                if (item != null && row.span == null)
                  Tooltip(
                    message: context.l10n.timelineNoDates,
                    child: const Icon(Icons.event_busy_outlined, size: 14, color: DfColors.textTertiary),
                  ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _buildBar(
    BuildContext context, {
    required BoardItem item,
    required JdnRange span,
    required BoardColumn column,
    required Color color,
    required JdnRange range,
    required double dayWidth,
    required double nameWidth,
  }) {
    final drag = _drag?.itemId == item.id ? _drag : null;
    final shown = drag == null ? span : dragSpan(span, drag.part, (drag.dx / dayWidth).round());
    if (shown.to < range.from || shown.from > range.to) return const SizedBox.shrink();
    final from = math.max(shown.from, range.from), to = math.min(shown.to, range.to);
    // A single day at the month scale would be too thin to see or grab.
    final width = math.max((to - from + 1) * dayWidth - 2, 10.0);
    final editable = widget.data.board.canEditCell(item, column);

    void start(Offset local) {
      final edge = math.min(10.0, width / 4);
      final part = column.type == 'date'
          ? BarDrag.move
          : local.dx <= edge
              ? BarDrag.start
              : local.dx >= width - edge
                  ? BarDrag.end
                  : BarDrag.move;
      setState(() => _drag = (itemId: item.id, part: part, dx: 0));
    }

    void moveTo(double dx) {
      final current = _drag;
      if (current != null) setState(() => _drag = (itemId: current.itemId, part: current.part, dx: dx));
    }

    void cancel() => setState(() => _drag = null);
    void drop() => _drop(item, column, span, dayWidth);

    String day(int jdn) => DfFormat.monthDay(context, jdnToDateTime(jdn));
    final dates = shown.from == shown.to ? day(shown.from) : '${day(shown.from)} – ${day(shown.to)}';

    final bar = Semantics(
      button: true,
      label: '${item.name}, $dates',
      child: Tooltip(
        message: '${item.name}\n$dates',
        child: Container(
          key: Key('timeline-bar-${item.id}'),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            boxShadow: drag == null ? null : DfShadows.floating,
          ),
        ),
      ),
    );

    return Positioned(
      left: nameWidth + (from - range.from) * dayWidth + 1,
      top: _barInset,
      height: _rowHeight - _barInset * 2,
      width: width,
      child: !editable
          ? GestureDetector(onTap: () => context.push('/items/${item.id}'), child: bar)
          // A mouse drags straight away. A finger holds first, so swiping
          // across the chart scrolls it instead of moving someone's dates.
          : GestureDetector(
              onTap: () => context.push('/items/${item.id}'),
              supportedDevices: const {PointerDeviceKind.touch, PointerDeviceKind.stylus},
              onLongPressStart: (d) => start(d.localPosition),
              onLongPressMoveUpdate: (d) => moveTo(d.offsetFromOrigin.dx),
              onLongPressEnd: (_) => drop(),
              onLongPressCancel: () {
                if (_drag != null) cancel();
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: GestureDetector(
                  onTap: () => context.push('/items/${item.id}'),
                  supportedDevices: const {PointerDeviceKind.mouse, PointerDeviceKind.trackpad},
                  // Count from where the button went down, not from where the
                  // drag was recognised: that is the edge the person aimed at.
                  dragStartBehavior: DragStartBehavior.down,
                  onHorizontalDragStart: (d) => start(d.localPosition),
                  onHorizontalDragUpdate: (d) => moveTo((_drag?.dx ?? 0) + d.delta.dx),
                  onHorizontalDragEnd: (_) => drop(),
                  onHorizontalDragCancel: () {
                    if (_drag != null) cancel();
                  },
                  child: bar,
                ),
              ),
            ),
    );
  }

  Future<void> _drop(BoardItem item, BoardColumn column, JdnRange span, double dayWidth) async {
    final drag = _drag;
    if (drag == null) return;
    final next = dragSpan(span, drag.part, (drag.dx / dayWidth).round());
    setState(() => _drag = null);
    if (next.from == span.from && next.to == span.to) return;
    final controller = ref.read(boardControllerProvider(widget.data.board.id).notifier);
    try {
      await controller.setCell(itemId: item.id, columnId: column.id, value: cellForSpan(column, item.values[column.id], next));
      // A strict dependency column moves the items that wait for this one.
      final shifts = widget.data.board.itemColumns.any((c) => c.type == 'dependency' && c.settings['mode'] == 'strict');
      if (shifts) await controller.refresh();
    } catch (e) {
      if (mounted) {
        showDfToast(context, context.apiErrorText(e, columns: widget.data.board.columns), icon: Icons.error_outline_rounded);
      }
    }
  }
}

/// A dependency arrow, in chart coordinates (x) and rows (y).
class _Link {
  const _Link({required this.fromRow, required this.toRow, required this.fromX, required this.toX, required this.late});

  final int fromRow;
  final int toRow;
  final double fromX;
  final double toX;

  /// The dependent starts before its blocker ends.
  final bool late;

  bool touches(int row) => row >= math.min(fromRow, toRow) && row <= math.max(fromRow, toRow);
}

List<_Link> _links(List<_Row> rows, List<BoardColumn> columns, JdnRange range, double dayWidth) {
  final placed = {
    for (final (i, r) in rows.indexed)
      if (r.item != null && r.span != null) r.item!.id: (row: i, span: r.span!),
  };
  return [
    for (final (i, r) in rows.indexed)
      if (r.item != null && r.span != null)
        for (final id in blockersOf(r.item!, columns))
          if (placed[id] case final blocker?)
            _Link(
              fromRow: blocker.row,
              toRow: i,
              fromX: (blocker.span.to - range.from + 1) * dayWidth,
              toX: (r.span!.from - range.from) * dayWidth,
              late: r.span!.from < blocker.span.to,
            ),
  ];
}

/// Grid, today line and the slice of every dependency arrow crossing one row.
class _RowPainter extends CustomPainter {
  const _RowPainter({
    required this.index,
    required this.range,
    required this.dayWidth,
    required this.today,
    required this.showWeekends,
    required this.line,
    required this.shade,
    required this.linkColor,
    required this.links,
  });

  final int index;
  final JdnRange range;
  final double dayWidth;
  final int today;
  final bool showWeekends;
  final Color line;
  final Color shade;
  final Color linkColor;
  final List<_Link> links;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    if (showWeekends) {
      final paint = Paint()..color = shade;
      // From the first Saturday on or after the start, minus a week for a leading Sunday.
      final first = range.from + (6 - weekdayOfJdn(range.from)) - 7;
      for (var d = first; d <= range.to; d += 7) {
        canvas.drawRect(Rect.fromLTWH((d - range.from) * dayWidth, 0, dayWidth * 2, size.height), paint);
      }
    }
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), Paint()..color = line);
    final x = (today - range.from + 0.5) * dayWidth;
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), Paint()..color = DfColors.primary..strokeWidth = 1.5);

    double centre(int row) => (row - index + 0.5) * _rowHeight;
    for (final l in links) {
      final paint = Paint()
        ..color = l.late ? DfColors.danger : linkColor
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke;
      final y0 = centre(l.fromRow), y1 = centre(l.toRow);
      final path = Path()..moveTo(l.fromX, y0);
      if (l.toX >= l.fromX + 12) {
        path
          ..lineTo(l.fromX + 6, y0)
          ..lineTo(l.fromX + 6, y1);
      } else {
        // The dependent starts further left: leave right, drop between rows, come back.
        final between = y1 + (y1 > y0 ? -_rowHeight / 2 : _rowHeight / 2);
        path
          ..lineTo(l.fromX + 6, y0)
          ..lineTo(l.fromX + 6, between)
          ..lineTo(l.toX - 6, between)
          ..lineTo(l.toX - 6, y1);
      }
      path.lineTo(l.toX, y1);
      canvas.drawPath(path, paint);
      canvas.drawPath(
        Path()
          ..moveTo(l.toX, y1)
          ..lineTo(l.toX - 5, y1 - 3.5)
          ..lineTo(l.toX - 5, y1 + 3.5)
          ..close(),
        Paint()..color = paint.color,
      );
    }
  }

  @override
  bool shouldRepaint(_RowPainter old) =>
      old.index != index ||
      old.range.from != range.from ||
      old.range.to != range.to ||
      old.dayWidth != dayWidth ||
      old.line != line ||
      old.links.length != links.length ||
      links.isNotEmpty;
}

/// Months on top, then days (day scale) or week starts (week scale).
class _Header extends StatelessWidget {
  const _Header({required this.range, required this.dayWidth, required this.zoom});

  final JdnRange range;
  final double dayWidth;
  final String zoom;

  @override
  Widget build(BuildContext context) {
    final prefs = CalendarPrefs.of(context);
    final text = Theme.of(context).textTheme;
    final border = Theme.of(context).brightness == Brightness.dark ? DfColors.borderDark : DfColors.border;
    double x(int jdn) => (jdn - range.from) * dayWidth;

    final months = <JdnRange>[];
    for (var month = shownMonth(range.from, prefs.ethiopian); month.from <= range.to; month = shownMonth(month.to + 1, prefs.ethiopian)) {
      months.add(month);
    }
    final ticks = switch (zoom) {
      'day' => [for (var d = range.from; d <= range.to; d++) d],
      'week' => [for (var d = weekRange(range.from, prefs.weekStart).from + 7; d <= range.to; d += 7) d],
      _ => const <int>[],
    };

    return ClipRect(
      child: Stack(children: [
        for (final month in months)
          Positioned(
            left: math.max(0, x(month.from)),
            width: x(math.min(month.to, range.to) + 1) - math.max(0, x(month.from)),
            top: 0,
            height: ticks.isEmpty ? _headerHeight : _headerHeight / 2,
            child: Container(
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xxs),
              decoration: BoxDecoration(border: Border(left: BorderSide(color: border))),
              child: Text(
                DfFormat.monthYear(context, jdnToDateTime(month.from)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium,
              ),
            ),
          ),
        for (final d in ticks)
          Positioned(
            left: x(d),
            width: zoom == 'day' ? dayWidth : dayWidth * 7,
            top: _headerHeight / 2,
            height: _headerHeight / 2,
            child: Align(
              alignment: zoom == 'day' ? Alignment.center : AlignmentDirectional.centerStart,
              child: Text(
                '${prefs.ethiopian ? jdnToEc(d).day : jdnToGc(d).day}',
                maxLines: 1,
                style: text.labelSmall,
              ),
            ),
          ),
      ]),
    );
  }
}
