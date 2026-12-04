import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/settings/org_settings.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/agile/agile_charts.dart';
import 'package:dayflow/features/agile/agile_models.dart';
import 'package:dayflow/features/agile/agile_repository.dart';
import 'package:dayflow/features/agile/backlog_view.dart';
import 'package:dayflow/features/agile/releases_view.dart';
import 'package:dayflow/features/agile/reports_view.dart';
import 'package:dayflow/features/agile/sprint_dialogs.dart';
import 'package:dayflow/features/board/column_types/column_type_registry.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/l10n/terminology.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// ------------------------------------------------------------------ fixtures

const _board = 'b0000000-0000-4000-8000-000000000001';
const _s1 = 's1000000-0000-4000-8000-000000000001';
const _s2 = 's2000000-0000-4000-8000-000000000002';

const _sizes = {'desktop': Size(1280, 900), 'phone': Size(390, 900)};

AgileItem _item(String id, {String? sprint, double? estimate, String type = 'story', bool done = false, List<String> missing = const []}) =>
    AgileItem(
      itemId: id,
      name: 'Item ${id.toUpperCase()}',
      serial: id.codeUnitAt(0) - 96,
      typeId: type,
      sprintId: sprint,
      estimate: estimate,
      done: done,
      missingRequiredColumnIds: missing,
    );

BacklogData _backlog() => BacklogData(
      sprintsEnabled: true,
      sprints: [
        Sprint(
          id: _s1,
          name: 'Sprint 1',
          goal: 'Ship login',
          state: SprintState.active,
          startDate: DateTime(2026, 11, 20),
          endDate: DateTime(2026, 12, 3),
          capacityPoints: 5,
          itemCount: 2,
          points: 8,
          doneCount: 1,
          donePoints: 3,
          items: [_item('a', sprint: _s1, estimate: 3, done: true), _item('b', sprint: _s1, estimate: 5)],
        ),
        const Sprint(id: _s2, name: 'Sprint 2', state: SprintState.planned),
      ],
      backlog: [_item('c', estimate: 2), _item('d', type: 'bug', missing: ['prio']), _item('e', estimate: 1)],
      backlogPoints: 3,
    );

const _settings = AgileSettings(
  sprintsEnabled: true,
  itemTypes: [
    ItemTypeDef(id: 'story', name: 'Story', icon: 'story', color: 'green'),
    ItemTypeDef(id: 'bug', name: 'Bug', icon: 'bug', color: 'red', requiredColumnIds: ['prio']),
  ],
);

BoardDetail _boardDetail() => const BoardDetail(
      id: _board,
      name: 'Scrum',
      type: 'main',
      workspaceName: 'Main',
      isFavorite: false,
      columns: [BoardColumn(id: 'prio', type: 'status', title: 'Priority', settings: {}, position: 0)],
      groups: [],
      members: [],
      canEdit: true,
    );

class _FakeRepo extends AgileRepository {
  _FakeRepo() : super(ApiClient.instance);

  final calls = <String>[];

  @override
  Future<BacklogData> backlog(String boardId) async => _backlog();
  @override
  Future<AgileSettings> settings(String boardId) async => _settings;
  @override
  Future<List<Sprint>> sprints(String boardId, {bool includeClosed = true}) async => _backlog().sprints;
  @override
  Future<void> addToSprint(String sprintId, List<String> itemIds) async => calls.add('add $sprintId $itemIds');
  @override
  Future<void> removeFromSprint(String sprintId, List<String> itemIds) async => calls.add('remove $sprintId $itemIds');
  @override
  Future<void> rank(String boardId, List<String> itemIds, {String? afterItemId, String? beforeItemId, bool top = false}) async =>
      calls.add('rank $itemIds before=$beforeItemId after=$afterItemId');
  @override
  Future<BurndownReport> burndown(String sprintId, {String unit = 'points'}) async => _burndown;
  @override
  Future<VelocityReport> velocity(String boardId, {String unit = 'points', int limit = 10}) async => _velocity;
  @override
  Future<CumulativeFlowReport> cumulativeFlow(String boardId, {required String from, required String to}) async => _flow;
  @override
  Future<CycleTimeReport> cycleTime(String boardId, {required String from, required String to}) async => _cycle;
  @override
  Future<CreatedVsResolvedReport> createdVsResolved(String boardId, {required String from, required String to, String? groupBy}) async =>
      groupBy == null ? _createdDaily : _createdEc;
}

final _burndown = BurndownReport.fromJson({
  'unit': 'points',
  'committed': 20,
  'scopeAtEnd': 23,
  'completedAtEnd': 11,
  'remainingAtEnd': 12,
  'added': 5,
  'removed': 2,
  'days': [
    for (var i = 0; i < 10; i++)
      {
        'date': ymd(DateTime(2026, 11, 20 + i)),
        'scope': i < 6 ? (i < 3 ? 20 : 23) : null,
        'completed': i < 6 ? i * 2 : null,
        'remaining': i < 6 ? (i < 3 ? 20 : 23) - i * 2 : null,
        'ideal': 20 - i * 20 / 9,
      },
  ],
  'scopeChanges': [
    {'at': '2026-11-23T10:00:00Z', 'itemId': 'x', 'kind': 'added', 'delta': 5},
    {'at': '2026-11-23T12:00:00Z', 'itemId': 'y', 'kind': 'removed', 'delta': -2},
  ],
});

final _velocity = VelocityReport.fromJson({
  'unit': 'points',
  'averageCompleted': 17,
  'averageCommitted': 20,
  'sprints': [
    for (final (i, ec) in ['Tikimt', 'Hidar', 'Tahsas'].indexed)
      {
        'sprintId': 'v$i',
        'name': 'Sprint ${i + 1}',
        'committed': 20,
        'completed': 15 + i * 2,
        'completedAt': '2026-1$i-15T10:00:00Z',
        // Ethiopian-calendar organisation: the fiscal period of completion.
        'period': {'year': 2019, 'quarter': 2, 'key': 'EFY2019-Q2', 'label': 'EFY2019 Q2', 'monthKey': 'EC2019-0${i + 2}', 'monthLabel': '$ec 2019'},
      },
  ],
});

final _flow = CumulativeFlowReport.fromJson({
  'labels': [
    {'id': 'todo', 'label': 'To do', 'color': 'grey'},
    {'id': 'doing', 'label': 'In progress', 'color': 'amber'},
    {'id': 'done', 'label': 'Done', 'color': 'green'},
    {'id': 'none', 'label': '', 'color': 'grey'},
  ],
  'days': [
    for (var i = 0; i < 14; i++)
      {
        'date': ymd(DateTime(2026, 11, 12 + i)),
        'counts': {'todo': 10 - i ~/ 2, 'doing': 3, 'done': i, 'none': 1},
      },
  ],
});

final _cycle = CycleTimeReport.fromJson({
  'cycle': {
    'count': 12,
    'min': 0.5,
    'max': 9,
    'mean': 3.2,
    'p50': 2.5,
    'p75': 4,
    'p85': 5,
    'p95': 8,
    'histogram': [for (var d = 0; d < 10; d++) {'days': d, 'count': (d - 3).abs() < 3 ? 3 - (d - 3).abs() : 0}],
  },
  'lead': {'count': 0, 'histogram': <Object>[]},
});

/// Created vs resolved grouped by Ethiopian month (labels from the API).
final _createdEc = CreatedVsResolvedReport.fromJson({
  'totals': {'created': 30, 'resolved': 22},
  'days': [
    {'date': '2026-10-01', 'created': 30, 'resolved': 22},
  ],
  'calendar': 'ethiopian',
  'groupBy': 'month',
  'periods': [
    {'key': 'EC2019-01', 'label': 'Meskerem 2019', 'from': '2026-09-11', 'to': '2026-10-10', 'created': 8, 'resolved': 5},
    {'key': 'EC2019-02', 'label': 'Tikimt 2019', 'from': '2026-10-11', 'to': '2026-11-09', 'created': 12, 'resolved': 9},
    {'key': 'EC2019-03', 'label': 'Hidar 2019', 'from': '2026-11-10', 'to': '2026-12-09', 'created': 10, 'resolved': 8},
  ],
});

final _createdDaily = CreatedVsResolvedReport.fromJson({
  'totals': {'created': 6, 'resolved': 4},
  'days': [for (var i = 0; i < 6; i++) {'date': ymd(DateTime(2026, 11, 20 + i)), 'created': 1, 'resolved': i.isEven ? 1 : 0}],
});

// -------------------------------------------------------------------- hosts

const _ethiopian = OrgSettings(effective: OrgLocale(calendar: 'ethiopian'));

Future<void> _size(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child, {List<Override> overrides = const [], bool dark = false, OrgSettings settings = OrgSettings.defaults}) =>
    ProviderScope(
      overrides: overrides,
      child: OrgScope(
        settings: settings,
        child: MaterialApp(
          theme: dayflowLightTheme(),
          darkTheme: dayflowDarkTheme(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        ),
      ),
    );

/// Drags the handle of [itemId] onto [target] and drops it.
Future<void> _dragTo(WidgetTester tester, String itemId, Finder target) async {
  // On a phone the backlog scrolls: bring both ends of the drag on screen.
  await tester.ensureVisible(target);
  await tester.ensureVisible(find.byKey(ValueKey('drag-$itemId')));
  await tester.pumpAndSettle();
  final gesture = await tester.startGesture(tester.getCenter(find.byKey(ValueKey('drag-$itemId'))));
  await gesture.moveBy(const Offset(0, -20));
  await tester.pump();
  await gesture.moveTo(tester.getCenter(target));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  // ------------------------------------------------------------- backlog
  group('backlog drag-to-rank', () {
    for (final entry in _sizes.entries) {
      testWidgets('re-ranks within the backlog (${entry.key})', (tester) async {
        await _size(tester, entry.value);
        final repo = _FakeRepo();
        await tester.pumpWidget(_app(
          BacklogView(boardId: _board, board: _boardDetail(), settings: _settings),
          overrides: [agileRepositoryProvider.overrideWithValue(repo)],
        ));
        await tester.pumpAndSettle();

        expect(find.text('Sprint 1'), findsOneWidget);
        expect(find.text('Ship login'), findsOneWidget);
        // Item E (last) dropped on Item C (first): ranked before C, no sprint change.
        await _dragTo(tester, 'e', find.text('Item C'));
        expect(repo.calls, ['rank [e] before=c after=null']);
      });

      testWidgets('moves a backlog item to the end of a sprint (${entry.key})', (tester) async {
        await _size(tester, entry.value);
        final repo = _FakeRepo();
        await tester.pumpWidget(_app(
          BacklogView(boardId: _board, board: _boardDetail(), settings: _settings),
          overrides: [agileRepositoryProvider.overrideWithValue(repo)],
        ));
        await tester.pumpAndSettle();

        await _dragTo(tester, 'd', find.byKey(const ValueKey('drop-end-$_s1')));
        expect(repo.calls, ['add $_s1 [d]', 'rank [d] before=null after=b']);
      });
    }

    testWidgets('sprint to backlog removes it from the sprint', (tester) async {
      await _size(tester, _sizes['desktop']!);
      final repo = _FakeRepo();
      await tester.pumpWidget(_app(
        BacklogView(boardId: _board, board: _boardDetail(), settings: _settings),
        overrides: [agileRepositoryProvider.overrideWithValue(repo)],
      ));
      await tester.pumpAndSettle();
      await _dragTo(tester, 'b', find.text('Item D'));
      expect(repo.calls, ['remove $_s1 [b]', 'rank [b] before=d after=null']);
    });

    testWidgets('shows capacity, flags and quick filters', (tester) async {
      await _size(tester, _sizes['desktop']!);
      await tester.pumpWidget(_app(
        BacklogView(boardId: _board, board: _boardDetail(), settings: _settings),
        overrides: [agileRepositoryProvider.overrideWithValue(_FakeRepo())],
      ));
      await tester.pumpAndSettle();
      expect(find.text('Committed 8 / capacity 5 pts'), findsOneWidget);
      expect(find.text('3 pts over capacity'), findsOneWidget);
      expect(find.byTooltip('Missing 1 required column'), findsOneWidget);
      // Type filter: only bugs remain.
      await tester.tap(find.widgetWithText(FilterChip, 'Bug'));
      await tester.pumpAndSettle();
      expect(find.text('Item D'), findsOneWidget);
      expect(find.text('Item C'), findsNothing);
    });

    test('applyBacklogMove reorders the local copy', () {
      final data = _backlog();
      final moved = applyBacklogMove(data, (item: data.backlog.last, toSprintId: null, beforeId: 'c', afterId: null));
      expect(moved.backlog.map((i) => i.itemId), ['e', 'c', 'd']);
      final toSprint = applyBacklogMove(data, (item: data.backlog.first, toSprintId: _s2, beforeId: null, afterId: null));
      expect(toSprint.sprints.last.items.single.itemId, 'c');
      expect(toSprint.sprints.last.points, 2);
      expect(toSprint.backlog.map((i) => i.itemId), ['d', 'e']);
    });
  });

  testWidgets('sprint header shows days left and progress', (tester) async {
    await tester.pumpWidget(_app(SprintHeader(sprint: _backlog().sprints.first, canEdit: true, onAction: (_) {}, today: DateTime(2026, 11, 28))));
    expect(find.textContaining('5 days left'), findsOneWidget);
    expect(find.text('3 of 8 points done'), findsOneWidget);
    expect(find.text('Complete sprint'), findsOneWidget);
  });

  // ------------------------------------------------------ complete dialog
  group('complete sprint dialog', () {
    Future<String?> open(WidgetTester tester, Sprint sprint, List<Sprint> planned, {Future<void> Function()? interact}) async {
      String? result = 'unset';
      await tester.pumpWidget(_app(Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showCompleteSprintDialog(context, sprint: sprint, planned: planned),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await interact?.call();
      await tester.tap(find.byKey(const ValueKey('complete-sprint-confirm')));
      await tester.pumpAndSettle();
      return result;
    }

    const active = Sprint(id: _s1, name: 'Sprint 1', state: SprintState.active, itemCount: 5, doneCount: 3, points: 13, donePoints: 8);
    const planned = Sprint(id: _s2, name: 'Sprint 2');

    for (final entry in _sizes.entries) {
      testWidgets('defaults to the next planned sprint (${entry.key})', (tester) async {
        await _size(tester, entry.value);
        final result = await open(tester, active, [planned]);
        expect(result, _s2);
      });
    }

    testWidgets('can send unfinished items to the backlog or a new sprint', (tester) async {
      expect(
        await open(tester, active, [planned], interact: () async {
          expect(find.text('3 of 5 done · 8 of 13 points'), findsOneWidget);
          expect(find.text('Move the 2 unfinished items to:'), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('complete-to-backlog')));
          await tester.pumpAndSettle();
        }),
        'backlog',
      );
      expect(
        await open(tester, active, const [], interact: () async {
          await tester.tap(find.byKey(const ValueKey('complete-to-new')));
          await tester.pumpAndSettle();
        }),
        'new_sprint',
      );
    });

    testWidgets('all done: nothing to move', (tester) async {
      const allDone = Sprint(id: _s1, name: 'Sprint 1', state: SprintState.active, itemCount: 2, doneCount: 2);
      expect(
        await open(tester, allDone, [planned], interact: () async {
          expect(find.text('Everything in this sprint is done.'), findsOneWidget);
          expect(find.byType(RadioListTile<String>), findsNothing);
        }),
        'backlog',
      );
    });
  });

  // -------------------------------------------------------- release notes
  group('release notes', () {
    final notes = ReleaseNotes.fromJson({
      'release': {'id': 'r1', 'name': 'v1.2', 'released': true, 'releaseDate': '2026-11-20', 'itemCount': 4, 'doneCount': 3},
      'totals': {'items': 4, 'done': 3},
      'groups': [
        {
          'typeId': 'story',
          'name': 'Story',
          'icon': 'story',
          'color': 'green',
          'items': [
            {'itemId': 'a', 'name': 'Login', 'serial': 1, 'typeId': 'story', 'status': {'labelId': 'done', 'label': 'Done', 'color': 'green'}, 'done': true},
            {'itemId': 'b', 'name': 'Signup', 'serial': 2, 'typeId': 'story', 'done': true},
          ],
        },
        {'typeId': 'epic', 'name': 'Epic', 'icon': 'epic', 'color': 'purple', 'items': <Object>[]},
        {
          'typeId': 'bug',
          'name': 'Bug',
          'icon': 'bug',
          'color': 'red',
          'items': [
            {'itemId': 'c', 'name': 'Crash on save', 'serial': 3, 'done': false},
          ],
        },
        {
          'typeId': null,
          'name': 'Other',
          'icon': 'task',
          'color': 'grey',
          'items': [
            {'itemId': 'd', 'name': 'Docs', 'serial': 4, 'done': true},
          ],
        },
      ],
      'markdown': '# v1.2\n\n## Story\n- Login (#1)\n',
    });

    for (final entry in _sizes.entries) {
      testWidgets('groups by item type and copies (${entry.key})', (tester) async {
        await _size(tester, entry.value);
        final copied = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
          return null;
        });
        addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

        await tester.pumpWidget(_app(ReleaseNotesView(notes: notes)));
        expect(find.text('v1.2'), findsOneWidget);
        expect(find.text('Story (2)'), findsOneWidget);
        expect(find.text('Bug (1)'), findsOneWidget);
        expect(find.text('Other (1)'), findsOneWidget);
        expect(find.textContaining('Epic'), findsNothing); // empty groups are hidden
        expect(find.text('Crash on save'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('copy-markdown')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('copy-text')));
        await tester.pump();
        expect(copied.first, notes.markdown);
        expect(copied.last, 'v1.2\n\nStory\n- Login (#1)\n- Signup (#2)\n\nBug\n- Crash on save (#3)\n\nOther\n- Docs (#4)\n');
        await tester.pump(const Duration(seconds: 4));
      });
    }
  });

  // --------------------------------------------------------------- charts
  group('charts', () {
    final charts = <String, (Widget, Pattern)>{
      'burndown': (BurnChart(report: _burndown, mode: BurnMode.burndown), 'Burndown chart: 12 of 20 points remaining.'),
      'burnup': (BurnChart(report: _burndown, mode: BurnMode.burnup), 'Burnup chart: 11 of 23 points completed.'),
      'velocity': (VelocityChart(report: _velocity), 'Velocity chart: 3 sprints, average 17 points completed.'),
      'cumulative flow': (CumulativeFlowChart(report: _flow), RegExp(r'^Cumulative flow chart\. Now: To do 4, In progress 3, Done 13, No status 1\.$')),
      'cycle time': (CycleTimeChart(distribution: _cycle.cycle, lead: false), RegExp(r'^Cycle time of 12 items: median 2\.5 d')),
      'created vs resolved (EC months)': (CreatedResolvedChart(report: _createdEc), 'Created vs resolved: 30 created, 22 resolved.'),
      'created vs resolved (daily)': (CreatedResolvedChart(report: _createdDaily), 'Created vs resolved: 6 created, 4 resolved.'),
    };

    for (final size in _sizes.entries) {
      for (final dark in [false, true]) {
        for (final c in charts.entries) {
          testWidgets('${c.key} renders with a summary (${size.key}, ${dark ? 'dark' : 'light'})', (tester) async {
            await _size(tester, size.value);
            final handle = tester.ensureSemantics();
            await tester.pumpWidget(_app(SingleChildScrollView(child: c.value.$1), dark: dark, settings: _ethiopian));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.bySemanticsLabel(c.value.$2), findsOneWidget);
            handle.dispose();
          });
        }
      }
    }

    testWidgets('Ethiopian organisations see EC labels', (tester) async {
      await _size(tester, _sizes['desktop']!);
      await tester.pumpWidget(_app(
        SingleChildScrollView(
          child: Column(children: [
            CreatedResolvedChart(report: _createdEc),
            VelocityChart(report: _velocity),
            BurnChart(report: _burndown, mode: BurnMode.burndown),
          ]),
        ),
        settings: _ethiopian,
      ));
      await tester.pumpAndSettle();
      // Periods come labelled from the API (Ethiopian months, Pagume included).
      expect(find.text('Tikimt 2019'), findsWidgets);
      expect(find.text('Hidar 2019'), findsWidgets);
      // Velocity carries the EFY period of each sprint.
      expect(find.textContaining('EFY2019 Q2'), findsWidgets);
      // Day axes are formatted in the Ethiopian calendar (Nov 20, 2026 = Hidar 11).
      expect(find.text('Hidar 11'), findsWidgets);
      // Scope changes are reported in words as well.
      expect(find.text('Scope changes: +5 / −2 points'), findsOneWidget);
    });

    testWidgets('empty reports show empty states', (tester) async {
      await tester.pumpWidget(_app(const SingleChildScrollView(
        child: Column(children: [
          BurnChart(report: BurndownReport(), mode: BurnMode.burndown),
          VelocityChart(report: VelocityReport()),
          CumulativeFlowChart(report: CumulativeFlowReport()),
          CycleTimeChart(distribution: Distribution(), lead: true),
          CreatedResolvedChart(report: CreatedVsResolvedReport()),
        ]),
      )));
      expect(find.text('No data for this sprint yet.'), findsOneWidget);
      expect(find.text('Complete a sprint to see velocity.'), findsOneWidget);
      expect(find.text('Nothing in this period.'), findsNWidgets(2));
      expect(find.text('Nothing was finished in this period.'), findsOneWidget);
    });
  });

  // ------------------------------------------------------- reports screen
  group('reports layout', () {
    Future<List<double>> cardTops(WidgetTester tester, Size size) async {
      await _size(tester, size);
      await tester.pumpWidget(_app(
        ReportsView(boardId: _board, today: DateTime(2026, 11, 25)),
        overrides: [agileRepositoryProvider.overrideWithValue(_FakeRepo())],
        settings: _ethiopian,
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return [for (final e in find.byType(ReportCard).evaluate().take(2)) tester.getTopLeft(find.byWidget(e.widget)).dy];
    }

    testWidgets('desktop puts charts side by side', (tester) async {
      final tops = await cardTops(tester, const Size(1280, 1000));
      expect(tops[0], tops[1]);
      expect(find.text('By Ethiopian month'), findsOneWidget);
    });

    testWidgets('phone stacks charts', (tester) async {
      final tops = await cardTops(tester, const Size(390, 1000));
      expect(tops[1], greaterThan(tops[0]));
    });
  });

  // ------------------------------------------------------------- columns
  test('sprint and item_type columns are registered', () {
    expect(ColumnTypes.isRegistered('sprint'), isTrue);
    expect(ColumnTypes.isRegistered('item_type'), isTrue);
    expect(ColumnTypes.of('sprint'), isNot(isA<FallbackColumnType>()));
    expect(ColumnTypes.pickable.map((d) => d.id), isNot(contains('sprint')));
  });

  test('item type slugs are unique', () {
    expect(itemTypeSlug('User story', const []), 'user-story');
    expect(itemTypeSlug('User story', const ['user-story']), 'user-story-2');
    expect(itemTypeSlug('???', const []), 'type');
  });

}
