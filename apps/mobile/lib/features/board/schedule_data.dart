import 'dart:math' as math;

import '../../core/calendar/ethiopian_calendar.dart';
import '../../core/models/models.dart';

/// Pure date and load arithmetic behind the Timeline and Workload views
/// (unit-tested; no widgets). Days are Julian Day Numbers throughout.

/// An item's days on [column] (a date is one day); null when it has none.
JdnRange? spanOfItem(BoardItem item, BoardColumn column) {
  final cell = item.values[column.id];
  if (cell is! Map) return null;
  int? day(String key) => cell[key] is String ? isoToJdn(cell[key] as String) : null;
  if (column.type == 'date') {
    final date = day('date');
    return date == null ? null : JdnRange(date, date);
  }
  final from = day('from'), to = day('to');
  return from == null || to == null || to < from ? null : JdnRange(from, to);
}

/// Which part of a bar is being dragged.
enum BarDrag { move, start, end }

/// [span] after dragging [part] by [days]; an edge never crosses the other.
JdnRange dragSpan(JdnRange span, BarDrag part, int days) => switch (part) {
      BarDrag.move => JdnRange(span.from + days, span.to + days),
      BarDrag.start => JdnRange(math.min(span.from + days, span.to), span.to),
      BarDrag.end => JdnRange(span.from, math.max(span.to + days, span.from)),
    };

/// The cell to store for [span], keeping anything else the cell holds (a date's time).
Map<String, dynamic> cellForSpan(BoardColumn column, Object? current, JdnRange span) => {
      if (current is Map<String, dynamic>) ...current,
      if (column.type == 'date') 'date': jdnToIso(span.from) else ...{'from': jdnToIso(span.from), 'to': jdnToIso(span.to)},
    };

/// Ids of the items [item] waits for, through the board's dependency columns.
List<String> blockersOf(BoardItem item, List<BoardColumn> columns) => [
      for (final c in columns)
        if (c.type == 'dependency')
          if (item.values[c.id] case final Map cell)
            for (final link in cell['items'] as List? ?? const [])
              if (link is Map && link['id'] is String) link['id'] as String,
    ];

/// The widest range a timeline draws; a typo like year 2205 must not make it
/// tens of thousands of days wide.
const maxTimelineDays = 366 * 3;

/// Days to draw: every span with some room around it, always including
/// [today], and at most [maxTimelineDays].
JdnRange timelineRange(Iterable<JdnRange> spans, int today) {
  var from = today - 14, to = today + 42;
  for (final s in spans) {
    if (s.from - 7 < from) from = s.from - 7;
    if (s.to + 14 > to) to = s.to + 14;
  }
  if (from < today - maxTimelineDays ~/ 2) from = today - maxTimelineDays ~/ 2;
  if (to >= from + maxTimelineDays) to = from + maxTimelineDays - 1;
  return JdnRange(from, to);
}

// -------------------------------------------------------------------- workload

/// One person's (or team's) load.
class WorkloadRow {
  WorkloadRow({required this.id, required this.name, required this.isTeam, required int weeks})
      : load = List.filled(weeks, 0),
        items = List.generate(weeks, (_) => []);

  final String id;
  final String name;
  final bool isTeam;

  /// Effort per shown week.
  final List<double> load;

  /// The items behind each week's number.
  final List<List<BoardItem>> items;

  double get peak => load.fold(0, (a, b) => b > a ? b : a);
}

class Workload {
  const Workload({required this.rows, required this.unscheduled, required this.unassigned});

  final List<WorkloadRow> rows;

  /// Open items left out because they have no dates, or nobody assigned.
  final int unscheduled;
  final int unassigned;
}

/// Load per assignee for each week in [weeks].
///
/// Finished items do not count. With an [effort] column an item's number is
/// spread evenly over its working days (Mon–Fri, or every day when it only
/// covers a weekend), so a long task weighs on each week by its share; without
/// one, an item counts 1 in every week it touches. Each assignee carries the
/// full amount, as on a real plate.
Workload computeWorkload({
  required BoardDetail board,
  required List<BoardItem> items,
  required BoardColumn dates,
  required BoardColumn people,
  BoardColumn? effort,
  required List<JdnRange> weeks,
}) {
  final rows = <String, WorkloadRow>{
    for (final m in board.members) m.userId: WorkloadRow(id: m.userId, name: m.fullName, isTeam: false, weeks: weeks.length),
  };
  final teams = {for (final t in board.teams) t.teamId: t.name};
  final done = {
    for (final c in board.itemColumns)
      if (c.type == 'status')
        c.id: {for (final l in c.statusLabels) if (l.isDone) l.id},
  };
  // The first status column decides, as on dashboards.
  final status = done.keys.firstOrNull;
  var unscheduled = 0, unassigned = 0;

  for (final item in items) {
    final label = status == null ? null : (item.values[status] as Map?)?['labelId'];
    if (label != null && done[status]!.contains(label)) continue;

    final cell = item.values[people.id] as Map?;
    final users = (cell?['userIds'] as List? ?? const []).cast<String>();
    final teamIds = (cell?['teamIds'] as List? ?? const []).cast<String>();
    if (users.isEmpty && teamIds.isEmpty) {
      unassigned++;
      continue;
    }
    final span = spanOfItem(item, dates);
    if (span == null) {
      unscheduled++;
      continue;
    }

    final amount = effort == null ? null : ((item.values[effort.id] as Map?)?['number'] as num?)?.toDouble() ?? 0;
    final working = _workingDays(span.from, span.to);
    final everyDay = working == 0;
    final total = everyDay ? span.to - span.from + 1 : working;
    for (final (i, week) in weeks.indexed) {
      final from = span.from > week.from ? span.from : week.from;
      final to = span.to < week.to ? span.to : week.to;
      if (to < from) continue;
      final share = amount == null ? 1.0 : amount * (everyDay ? to - from + 1 : _workingDays(from, to)) / total;
      for (final (id, isTeam) in [for (final u in users) (u, false), for (final t in teamIds) (t, true)]) {
        // Someone assigned who has since left the board still has a row.
        final row = rows.putIfAbsent(
          id,
          () => WorkloadRow(id: id, name: teams[id] ?? '', isTeam: isTeam, weeks: weeks.length),
        );
        row.load[i] += share;
        row.items[i].add(item);
      }
    }
  }

  final sorted = rows.values.toList()
    ..sort((a, b) {
      final byPeak = b.peak.compareTo(a.peak);
      return byPeak != 0 ? byPeak : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return Workload(rows: sorted, unscheduled: unscheduled, unassigned: unassigned);
}

int _workingDays(int from, int to) {
  final days = to - from + 1;
  var count = days ~/ 7 * 5;
  for (var d = from + days ~/ 7 * 7; d <= to; d++) {
    final weekday = weekdayOfJdn(d);
    if (weekday != 0 && weekday != 6) count++;
  }
  return count;
}
