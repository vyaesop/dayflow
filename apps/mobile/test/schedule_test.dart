import 'package:dayflow/core/calendar/ethiopian_calendar.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/features/board/board_controller.dart';
import 'package:dayflow/features/board/schedule_data.dart';
import 'package:dayflow/features/board/timeline_screen.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/features/board/workload_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

int _day(String iso) => isoToJdn(iso)!;
final _today = dateTimeToJdn(DateTime.now());
String _iso(int offset) => jdnToIso(_today + offset);

Map<String, dynamic> _col(String id, String type, [Map<String, dynamic> settings = const {}]) =>
    {'id': id, 'type': type, 'title': id, 'position': 0, 'scope': 'items', 'settings': settings};
Map<String, dynamic> _item(String id, Map<String, dynamic> values) =>
    {'id': id, 'name': 'Item $id', 'position': 1, 'updatesCount': 0, 'serial': 1, 'values': values, 'subitems': const []};

BoardDetail _board(List<Map<String, dynamic>> items, {List<Map<String, dynamic>>? columns, bool canEdit = true}) => BoardDetail.fromJson({
      'id': 'b1',
      'name': 'Plan',
      'type': 'main',
      'workspace': {'id': 'w1', 'name': 'Main'},
      'isFavorite': false,
      'me': {'canEdit': canEdit},
      'columns': columns ??
          [
            _col('status', 'status', {
              'labels': [
                {'id': 'done', 'label': 'Done', 'color': 'green', 'isDone': true},
              ],
            }),
            _col('span', 'timeline'),
            _col('due', 'date'),
            _col('who', 'people'),
            _col('hours', 'number'),
            _col('after', 'dependency', {'mode': 'strict'}),
          ],
      'groups': [
        {'id': 'g1', 'title': 'Build', 'color': 'blue', 'collapsed': false, 'items': items},
      ],
      'members': [
        {'userId': 'u1', 'fullName': 'Abeba', 'role': 'owner'},
        {'userId': 'u2', 'fullName': 'Dawit', 'role': 'member'},
      ],
    });

Map<String, dynamic> _span(int from, int to) => {'from': _iso(from), 'to': _iso(to)};

class _FakeBoard extends BoardController {
  _FakeBoard(this.board);
  final BoardDetail board;
  final writes = <(String, String, Map<String, dynamic>?)>[];
  int refreshes = 0;

  @override
  Future<BoardDetail> build(String boardId) async => board;
  @override
  Future<void> setCell({required String itemId, required String columnId, required Map<String, dynamic>? value}) async =>
      writes.add((itemId, columnId, value));
  @override
  Future<void> refresh() async => refreshes++;
}

class _NoAuth extends AuthController {
  @override
  AuthState build() => const SignedOut();
}

Future<_FakeBoard> _pump(WidgetTester tester, Widget screen, BoardDetail board, {Size size = const Size(1200, 800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _FakeBoard(board);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      boardControllerProvider.overrideWith(() => fake),
      authControllerProvider.overrideWith(_NoAuth.new),
    ],
    child: MaterialApp(theme: dayflowLightTheme(), home: screen),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  group('dates', () {
    final board = _board(const []);
    final span = board.columns.firstWhere((c) => c.id == 'span');
    final due = board.columns.firstWhere((c) => c.id == 'due');

    test('reads both column types and refuses broken ones', () {
      BoardItem item(Map<String, dynamic> v) => BoardItem.fromJson(_item('x', v));
      expect(spanOfItem(item({'due': {'date': '2026-01-05'}}), due)!.iso, (from: '2026-01-05', to: '2026-01-05'));
      expect(spanOfItem(item({'span': {'from': '2026-01-05', 'to': '2026-01-01'}}), span), isNull);
      expect(spanOfItem(item(const {}), span), isNull);
    });

    test('an edge stops at the other edge, and a date keeps its time', () {
      const s = JdnRange(100, 104);
      expect([dragSpan(s, BarDrag.move, -3).from, dragSpan(s, BarDrag.move, -3).to], [97, 101]);
      expect(dragSpan(s, BarDrag.start, 9).from, 104);
      expect(dragSpan(s, BarDrag.end, -9).to, 100);
      final day = _day('2026-02-01');
      expect(cellForSpan(due, {'date': '2026-01-01', 'time': '09:00'}, JdnRange(day, day)), {'date': '2026-02-01', 'time': '09:00'});
    });

    test('a mistyped year does not blow the axis up', () {
      final range = timelineRange([JdnRange(_day('1026-01-01'), _day('9026-01-01'))], _today);
      expect(range.to - range.from + 1, lessThanOrEqualTo(maxTimelineDays));
      expect(range.from <= _today && range.to >= _today, isTrue);
    });
  });

  group('workload', () {
    // 2026-06-01 is a Monday.
    final weeks = [JdnRange(_day('2026-06-01'), _day('2026-06-07')), JdnRange(_day('2026-06-08'), _day('2026-06-14'))];
    Workload compute(List<Map<String, dynamic>> items, {bool effort = true}) {
      final board = _board(items);
      BoardColumn col(String id) => board.columns.firstWhere((c) => c.id == id);
      return computeWorkload(
        board: board,
        items: board.allItems,
        dates: col('span'),
        people: col('who'),
        effort: effort ? col('hours') : null,
        weeks: weeks,
      );
    }

    Map<String, dynamic> job(String from, String to, {num? hours, List<String> who = const ['u1'], bool done = false}) => {
          'span': {'from': from, 'to': to},
          'who': {'userIds': who},
          if (hours != null) 'hours': {'number': hours},
          if (done) 'status': {'labelId': 'done'},
        };

    test('spreads effort over working days, across weeks', () {
      // Thu–Tue: four working days, two in each week.
      final w = compute([_item('a', job('2026-06-04', '2026-06-09', hours: 40))]);
      expect(w.rows.first.name, 'Abeba');
      expect(w.rows.first.load, [20, 20]);
    });

    test('weekend-only work still counts, and everyone assigned carries it', () {
      final w = compute([_item('a', job('2026-06-06', '2026-06-07', hours: 6, who: ['u1', 'u2']))]);
      expect([for (final r in w.rows) r.load.first], [6, 6]);
    });

    test('without an effort column each open item is one; finished work is free', () {
      final w = compute([
        _item('a', job('2026-06-01', '2026-06-12')),
        _item('b', job('2026-06-01', '2026-06-02')),
        _item('c', job('2026-06-01', '2026-06-02', done: true)),
      ], effort: false);
      expect(w.rows.first.load, [2, 1]);
    });

    test('says what it leaves out', () {
      final w = compute([
        _item('a', {'who': {'userIds': ['u1']}}),
        _item('b', {'span': {'from': '2026-06-01', 'to': '2026-06-02'}}),
      ]);
      expect((w.unscheduled, w.unassigned), (1, 1));
    });
  });

  test('view settings survive a round trip', () {
    const json = {'peopleColumnId': 'who', 'effortColumnId': 'hours', 'capacity': 32.5, 'zoom': 'day'};
    final config = ViewConfig.fromJson(json);
    expect(config.isEmpty, isFalse);
    expect(config.toJson(), json);
    expect(config.copyWith(capacity: () => null).toJson().containsKey('capacity'), isFalse);
  });

  group('timeline screen', () {
    final items = [
      _item('a', {'span': _span(0, 4)}),
      _item('b', {
        'span': _span(2, 6),
        'after': {
          'items': [
            {'id': 'a', 'name': 'Item a'},
          ],
        },
      }),
      _item('c', const {}),
    ];

    testWidgets('dragging a bar moves both dates, then reloads the shifted dependents', (tester) async {
      final fake = await _pump(tester, const TimelineScreen(boardId: 'b1'), _board(items));
      expect(find.text('Item c'), findsOneWidget);
      // Week scale: 13 px a day.
      await tester.drag(find.byKey(const Key('timeline-bar-a')), const Offset(39, 0), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(fake.writes, hasLength(1));
      expect(fake.writes.single.$3, _span(3, 7));
      expect(fake.refreshes, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dragging the right edge only moves the end', (tester) async {
      final fake = await _pump(tester, const TimelineScreen(boardId: 'b1'), _board(items));
      final right = tester.getTopRight(find.byKey(const Key('timeline-bar-a')));
      await tester.dragFrom(right + const Offset(-3, 10), const Offset(26, 0), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(fake.writes.single.$3, _span(0, 6));
    });

    testWidgets('a finger swipe scrolls; it does not reschedule', (tester) async {
      final fake = await _pump(tester, const TimelineScreen(boardId: 'b1'), _board(items), size: const Size(400, 800));
      await tester.drag(find.byKey(const Key('timeline-bar-a')), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(fake.writes, isEmpty);
    });

    testWidgets('read-only boards cannot be dragged', (tester) async {
      final fake = await _pump(tester, const TimelineScreen(boardId: 'b1'), _board(items, canEdit: false));
      await tester.drag(find.byKey(const Key('timeline-bar-a')), const Offset(39, 0), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(fake.writes, isEmpty);
    });

    testWidgets('every scale draws, and a board without dates explains itself', (tester) async {
      await _pump(tester, const TimelineScreen(boardId: 'b1'), _board(items));
      for (final zoom in ['Days', 'Months', 'Weeks']) {
        await tester.tap(find.text(zoom));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('timeline-bar-a')), findsOneWidget);
      }
      await _pump(tester, const TimelineScreen(boardId: 'b1', key: Key('2')), _board(const [], columns: [_col('n', 'text')]));
      expect(find.text('No date column'), findsOneWidget);
    });
  });

  testWidgets('workload screen: over capacity is marked and lists the items behind it', (tester) async {
    for (final size in [const Size(1200, 800), const Size(390, 800)]) {
      await _pump(
        tester,
        WorkloadScreen(boardId: 'b1', key: ValueKey(size)),
        _board([
          for (var i = 0; i < 6; i++)
            _item('$i', {
              'span': _span(0, 0),
              'who': {
                'userIds': ['u1'],
              },
            }),
          _item('loose', const {}),
        ]),
        size: size,
      );
      expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget); // 6 of 5
      expect(find.byKey(const Key('workload-left-out')), findsOneWidget);
      await tester.tap(find.byKey(const Key('load-u1-0')));
      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
  });
}
