import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/realtime/realtime_client.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/board/board_controller.dart';
import 'package:dayflow/features/board/board_paging.dart';
import 'package:dayflow/features/board/board_repository.dart';
import 'package:dayflow/features/board/cell_editors.dart';
import 'package:dayflow/features/board/column_types/column_type_registry.dart';
import 'package:dayflow/features/board/relations/formula_editor.dart';
import 'package:dayflow/features/board/relations/relation_settings.dart';
import 'package:dayflow/features/board/relations/relations_api.dart';
import 'package:dayflow/features/board/relations/time_tracking.dart';
import 'package:dayflow/features/board/view_engine.dart' show NumberSummary;
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _sizes = [('desktop', Size(1280, 800)), ('phone', Size(390, 844))];

class FakeRelationsApi extends RelationsApi {
  final calls = <String>[];
  Map<String, dynamic>? timeValue;
  List<TimeEntry> entries = const [];
  DateTime Function() clock = DateTime.now;
  Map<String, Map<String, dynamic>> computedValues = const {};

  @override
  Future<List<FormulaFunction>> formulaFunctions() async => const [
        FormulaFunction(name: 'SUM', minArgs: 0, params: ['number'], returns: 'number'),
        FormulaFunction(name: 'IF', minArgs: 2, maxArgs: 3, params: ['boolean', 'any', 'any']),
      ];

  @override
  Future<FormulaValidation> validateFormula(String boardId, String formula, {String? columnId, String scope = 'items'}) async {
    calls.add('validate:$formula');
    if (formula.contains('Nope')) {
      throw const ApiException('Formula error: Unknown column "Nope" (at position 1)', statusCode: 400);
    }
    return FormulaValidation(formula: formula.replaceAll('{Budget}', '{c-budget}'), display: formula, resultType: 'number');
  }

  @override
  Future<({List<TimeEntry> entries, Map<String, dynamic>? value})> timeEntries(String itemId, String columnId) async =>
      (entries: entries, value: timeValue);

  @override
  Future<Map<String, dynamic>?> startTimer(String itemId, String columnId) async {
    calls.add('start');
    final now = clock();
    timeValue = {
      'totalSeconds': 60,
      'completedSeconds': 60,
      'running': [
        {'userId': 'me', 'startedAt': now.toUtc().toIso8601String()},
      ],
      'entryCount': 2,
    };
    entries = [
      TimeEntry(id: 'run', userId: 'me', userName: 'Me', startedAt: now, running: true),
      ...entries,
    ];
    return timeValue;
  }

  @override
  Future<Map<String, dynamic>?> stopTimer(String itemId, String columnId) async {
    calls.add('stop');
    timeValue = {'totalSeconds': 70, 'completedSeconds': 70, 'running': [], 'entryCount': 2};
    return timeValue;
  }

  @override
  Future<void> addTimeEntry(String itemId, String columnId, {required DateTime startedAt, required int durationSeconds, String? note}) async =>
      calls.add('add:$durationSeconds:${note ?? ''}');

  @override
  Future<void> updateTimeEntry(String entryId, {required DateTime startedAt, int? durationSeconds, String? note}) async =>
      calls.add('update:$entryId:$durationSeconds');

  @override
  Future<void> deleteTimeEntry(String entryId) async => calls.add('delete:$entryId');

  @override
  Future<Map<String, Map<String, dynamic>>> computed(String boardId, List<String> itemIds) async {
    calls.add('computed:${itemIds.join(',')}');
    return computedValues;
  }
}

BoardColumn _col(String type, {String id = '', Map<String, dynamic> settings = const {}, String title = ''}) => BoardColumn(
      id: id.isEmpty ? 'c-$type' : id,
      type: type,
      title: title.isEmpty ? type : title,
      settings: settings,
      position: 1,
    );

BoardItem _item(Map<String, dynamic> values) =>
    BoardItem(id: 'i1', name: 'Item', position: 1, updatesCount: 0, values: values);

Future<void> _pump(WidgetTester tester, Size size, Widget body) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: dayflowLightTheme(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: body),
  ));
  await tester.pump();
}

/// Renders the registered chip of [column] for a cell value.
Widget _chip(BoardColumn column, Map<String, dynamic>? value, {List<BoardMember> members = const []}) =>
    Builder(builder: (context) => Center(
          child: cellChip(context, column, _item({column.id: ?value}), members) ??
              const Text('<empty>'),
        ));

void main() {
  late FakeRelationsApi api;
  setUp(() => RelationsApi.instance = api = FakeRelationsApi());

  group('registry', () {
    test('relation types are registered, pickable, and computed ones read-only', () {
      for (final type in ['dependency', 'connect_boards', 'mirror', 'formula', 'time_tracking', 'progress']) {
        expect(ColumnTypes.of(type).pickerIcon, isNotNull, reason: type);
        expect(ColumnTypes.of(type).hasSettingsSheet, type != 'time_tracking', reason: type);
      }
      expect(readOnlyColumnTypes, containsAll(['formula', 'mirror', 'progress']));
      expect(readOnlyColumnTypes, isNot(contains('time_tracking')));
      expect(ColumnTypes.of('mirror').allowedOnSubitems, isFalse);
      expect(ColumnTypes.of('formula').allowedOnSubitems, isTrue);
    });

    test('footers: time tracking sums, progress averages, formula numbers sum', () {
      final tt = _col('time_tracking');
      final items = [
        _item({tt.id: {'totalSeconds': 3600}}),
        _item({tt.id: {'totalSeconds': 61}}),
      ];
      expect((ColumnTypes.of('time_tracking').summarize(tt, items)! as NumberSummary).formatted, '1:01:01');

      final progress = _col('progress');
      final p = ColumnTypes.of('progress').summarize(progress, [
        _item({progress.id: {'percent': 50}}),
        _item({progress.id: {'percent': 25}}),
      ])! as NumberSummary;
      expect(p.formatted, '37.5%');
      expect(p.mode, 'avg');

      final formula = _col('formula', settings: {'resultType': 'number'});
      final f = ColumnTypes.of('formula').summarize(formula, [
        _item({formula.id: {'type': 'number', 'value': 2, 'display': '2'}}),
        _item({formula.id: {'type': 'error', 'error': {'code': '#REF!'}, 'display': '#REF!'}}),
        _item({formula.id: {'type': 'number', 'value': 3, 'display': '3'}}),
      ])! as NumberSummary;
      expect(f.value, 5);
    });

    test('displayFormula shows titles for canonical references', () {
      final cols = [_col('number', id: 'n1', title: 'Budget'), _col('timeline', id: 't1', title: 'Plan')];
      expect(displayFormula('{n1} * 2 + DAYS({t1#end}, {t1#start}) & {@name} & {gone}', cols),
          '{Budget} * 2 + DAYS({Plan#end}, {Plan#start}) & {Name} & {gone}');
    });

    test('time tracking value ticks running timers from their start', () {
      final start = DateTime.utc(2026, 1, 1, 10);
      final value = TimeTrackingValue.fromCell({
        'totalSeconds': 100,
        'completedSeconds': 40,
        'running': [
          {'userId': 'u', 'startedAt': start.toIso8601String()},
        ],
      });
      expect(value.secondsAt(start.add(const Duration(seconds: 30))), 70);
      expect(formatDuration(3725), '1:02:05');
    });
  });

  group('computed refetch', () {
    test('item.computed_changed re-reads computed values into the items', () async {
      final container = ProviderContainer(overrides: [boardRepositoryProvider.overrideWithValue(_Repo())]);
      addTearDown(container.dispose);
      container.listen(boardControllerProvider('b'), (_, _) {});
      await container.read(boardControllerProvider('b').future);
      api.computedValues = {
        'i1': {
          'f': {'type': 'number', 'value': 9, 'display': '9'},
        },
      };
      container
          .read(boardControllerProvider('b').notifier)
          .debugApplyEvent(const BoardEvent('item.computed_changed', {'boardId': 'b', 'itemIds': ['i1', 'unknown']}));
      await Future<void>.delayed(Duration.zero);
      expect(api.calls, ['computed:i1']);
      expect(container.read(boardControllerProvider('b')).value!.findItem('i1')!.values['f'], {
        'type': 'number',
        'value': 9,
        'display': '9',
      });
    });
  });

  for (final (name, size) in _sizes) {
    group('at $name size', () {
      testWidgets('mirror renders each result kind', (tester) async {
        final mirror = _col('mirror');
        await _pump(tester, size, _chip(mirror, {'kind': 'number', 'aggregation': 'sum', 'number': 12, 'count': 2, 'display': '12'}));
        expect(find.text('12'), findsOneWidget);

        await _pump(tester, size, _chip(mirror, {
          'kind': 'status',
          'aggregation': 'list',
          'labels': [
            {'label': 'Done', 'color': 'green', 'isDone': true},
            {'label': 'Stuck', 'color': 'red', 'isDone': false},
          ],
          'display': 'Done, Stuck',
        }));
        expect(find.byKey(const ValueKey('mirror-labels')), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
        expect(find.text('Stuck'), findsOneWidget);

        await _pump(tester, size, _chip(mirror, {
          'kind': 'status',
          'aggregation': 'battery',
          'battery': [
            {'label': 'Done', 'color': 'green', 'isDone': true, 'count': 3},
            {'label': 'Working', 'color': 'amber', 'isDone': false, 'count': 1},
          ],
          'done': 3,
          'total': 4,
          'display': '3/4',
        }));
        expect(find.byKey(const ValueKey('mirror-battery')), findsOneWidget);
        expect(find.byTooltip('3/4 done'), findsOneWidget);

        await _pump(tester, size, _chip(mirror, {'kind': 'date', 'aggregation': 'range', 'from': '2026-01-02', 'to': '2026-02-01', 'display': '2026-01-02 - 2026-02-01'}));
        expect(find.text('2026-01-02 - 2026-02-01'), findsOneWidget);
        expect(find.byIcon(Icons.event_outlined), findsOneWidget);

        await _pump(
          tester,
          size,
          _chip(mirror, {'kind': 'people', 'aggregation': 'union', 'userIds': ['u1', 'u2'], 'display': 'A, B'},
              members: const [BoardMember(userId: 'u1', fullName: 'Alex Smith', role: 'member')]),
        );
        expect(find.byKey(const ValueKey('mirror-people')), findsOneWidget);

        await _pump(tester, size, _chip(mirror, {'kind': 'text', 'aggregation': 'join', 'text': 'a; b', 'count': 2, 'display': 'a; b'}));
        expect(find.text('a; b'), findsOneWidget);

        await _pump(tester, size, _chip(mirror, null));
        expect(find.text('<empty>'), findsOneWidget);
      });

      testWidgets('progress renders a bar with its percentage', (tester) async {
        final progress = _col('progress');
        await _pump(tester, size, _chip(progress, {'percent': 42.5}));
        expect(find.byKey(const ValueKey('progress-bar')), findsOneWidget);
        expect(find.text('42.5%'), findsOneWidget);
        final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
        expect(bar.value, closeTo(0.425, 1e-9));

        await _pump(tester, size, _chip(progress, {'percent': 100}));
        expect(find.text('100%'), findsOneWidget);

        await _pump(tester, size, _chip(progress, null));
        expect(find.text('<empty>'), findsOneWidget);
      });

      testWidgets('formula results render, errors as their code with the message', (tester) async {
        final formula = _col('formula');
        await _pump(tester, size, _chip(formula, {'type': 'number', 'value': 3.5, 'display': '3.5'}));
        expect(find.text('3.5'), findsOneWidget);

        await _pump(tester, size, _chip(formula, {
          'type': 'error',
          'error': {'code': '#REF!', 'message': 'The column Budget was deleted'},
          'display': '#REF!',
        }));
        expect(find.byKey(const ValueKey('formula-error')), findsOneWidget);
        expect(find.text('#REF!'), findsOneWidget);
        expect(find.byTooltip('The column Budget was deleted'), findsOneWidget);
      });

      testWidgets('dependency warns about conflicting blockers; connect shows restricted links', (tester) async {
        await _pump(tester, size, _chip(_col('dependency'), {
          'itemIds': ['a', 'b'],
          'items': [
            {'id': 'a', 'name': 'Design'},
            {'id': 'b', 'name': 'Build'},
          ],
          'conflicts': ['b'],
        }));
        expect(find.text('Design +1'), findsOneWidget);
        expect(find.byKey(const ValueKey('dependency-conflict')), findsOneWidget);

        await _pump(tester, size, _chip(_col('connect_boards'), {
          'itemIds': ['x'],
          'items': [
            {'id': 'x', 'name': 'Client A', 'boardId': 'b2'},
          ],
          'restrictedCount': 2,
        }));
        expect(find.text('Client A'), findsOneWidget);
        expect(find.byTooltip('2 restricted'), findsOneWidget);
      });

      testWidgets('formula editor validates live, autocompletes columns and lists functions', (tester) async {
        final columns = [
          _col('number', id: 'c-budget', title: 'Budget'),
          _col('people', id: 'c-owner', title: 'Owner'),
          _col('formula', id: 'f1', title: 'Total'),
        ];
        Map<String, dynamic>? saved;
        await _pump(
          tester,
          size,
          Builder(builder: (context) => Center(
                child: TextButton(
                  onPressed: () async => saved = await showFormulaEditor(context, boardId: 'b', column: columns[2], columns: columns),
                  child: const Text('open'),
                ),
              )),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        // Functions come from the API; typing filters them.
        expect(find.byKey(const ValueKey('formula-fn-SUM')), findsOneWidget);
        expect(find.byKey(const ValueKey('formula-fn-IF')), findsOneWidget);
        // The formula column itself is not offered as a reference.
        expect(find.byKey(const ValueKey('formula-col-Total')), findsNothing);

        await tester.enterText(find.byKey(const ValueKey('formula-input')), '{Bu');
        await tester.pump();
        expect(find.byKey(const ValueKey('formula-col-Budget')), findsOneWidget);
        expect(find.byKey(const ValueKey('formula-col-Owner')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('formula-col-Budget')));
        await tester.pump();
        expect(tester.widget<TextField>(find.byKey(const ValueKey('formula-input'))).controller!.text, '{Budget}');

        await tester.enterText(find.byKey(const ValueKey('formula-input')), '{Budget} * 2');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.byKey(const ValueKey('formula-valid')), findsOneWidget);
        expect(find.textContaining('number'), findsWidgets);

        await tester.enterText(find.byKey(const ValueKey('formula-input')), '{Nope} + 1');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.byKey(const ValueKey('formula-invalid')), findsOneWidget);
        expect(find.textContaining('Unknown column "Nope"'), findsOneWidget);
        // Debounced: one validation per settled edit, none for "{Bu" (still typing).
        expect(api.calls.where((c) => c.startsWith('validate:')), hasLength(2));

        final save = find.byKey(const ValueKey('formula-save'));
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(saved, isNull, reason: 'invalid formulas cannot be saved');

        await tester.enterText(find.byKey(const ValueKey('formula-input')), 'SU');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.byKey(const ValueKey('formula-fn-SUM')), findsOneWidget);
        expect(find.byKey(const ValueKey('formula-fn-IF')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('formula-fn-SUM')));
        await tester.pump();
        await tester.enterText(find.byKey(const ValueKey('formula-input')), 'SUM({Budget})');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.byKey(const ValueKey('formula-valid')), findsOneWidget);
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(saved?['formula'], 'SUM({c-budget})', reason: 'the canonical form is saved');
      });

      testWidgets('timer: start/stop with live elapsed time, manual entry, edit and delete', (tester) async {
        var now = DateTime(2026, 3, 2, 12);
        api.clock = () => now;
        api.timeValue = {'totalSeconds': 60, 'completedSeconds': 60, 'running': [], 'entryCount': 1};
        api.entries = [
          TimeEntry(
            id: 'e1',
            userId: 'me',
            userName: 'Me',
            startedAt: DateTime(2026, 3, 1, 9),
            endedAt: DateTime(2026, 3, 1, 9, 1),
            durationSeconds: 60,
            source: 'manual',
          ),
        ];
        var changed = false;
        await _pump(
          tester,
          size,
          TimeTrackingPanel(
            itemId: 'i1',
            column: _col('time_tracking', title: 'Time'),
            initialCell: api.timeValue,
            meUserId: 'me',
            clock: () => now,
            onChanged: () => changed = true,
          ),
        );
        await tester.pump();
        Text elapsed() => tester.widget<Text>(find.byKey(const ValueKey('time-tracking-elapsed')));
        expect(elapsed().data, '0:01:00');
        expect(find.byKey(const ValueKey('time-entry-e1')), findsOneWidget);

        await tester.tap(find.text('Start timer'));
        await tester.pump();
        await tester.pump();
        expect(api.calls, ['start']);
        expect(changed, isTrue);
        expect(find.text('Stop timer'), findsOneWidget);

        now = now.add(const Duration(seconds: 5));
        await tester.pump(const Duration(seconds: 1));
        expect(elapsed().data, '0:01:05', reason: 'ticks every second while running');

        await tester.tap(find.text('Stop timer'));
        await tester.pump();
        await tester.pump();
        expect(api.calls.last, 'stop');
        expect(elapsed().data, '0:01:10');

        // Manual entry.
        await tester.tap(find.byKey(const ValueKey('time-tracking-add')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('time-entry-save')));
        await tester.pump();
        expect(find.text('Enter a duration above zero'), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('time-entry-hours')), '1');
        await tester.enterText(find.byKey(const ValueKey('time-entry-minutes')), '30');
        await tester.enterText(find.byKey(const ValueKey('time-entry-note')), 'Review');
        await tester.tap(find.byKey(const ValueKey('time-entry-save')));
        await tester.pumpAndSettle();
        expect(api.calls.last, 'add:5400:Review');

        // Edit an entry.
        await tester.tap(find.byKey(const ValueKey('time-entry-menu-e1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit').last);
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(find.byKey(const ValueKey('time-entry-minutes'))).controller!.text, '1');
        await tester.enterText(find.byKey(const ValueKey('time-entry-minutes')), '45');
        await tester.tap(find.byKey(const ValueKey('time-entry-save')));
        await tester.pumpAndSettle();
        expect(api.calls.last, 'update:e1:2700');

        // Delete it.
        await tester.tap(find.byKey(const ValueKey('time-entry-menu-e1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('time-entry-delete-confirm')));
        await tester.pumpAndSettle();
        expect(api.calls.last, 'delete:e1');

        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('progress settings save the chosen status columns with weights', (tester) async {
        final board = BoardDetail(
          id: 'b',
          name: 'Board',
          type: 'main',
          workspaceName: 'W',
          isFavorite: false,
          columns: [_col('status', id: 's1', title: 'Design'), _col('status', id: 's2', title: 'QA'), _col('progress', id: 'p')],
          groups: const [],
          members: const [],
        );
        Map<String, dynamic>? saved;
        await _pump(
          tester,
          size,
          Builder(builder: (context) => Center(
                child: TextButton(
                  onPressed: () async => saved = await editProgressSettings(context, board.columns[2], board),
                  child: const Text('open'),
                ),
              )),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('progress-col-s1')));
        await tester.tap(find.byKey(const ValueKey('progress-col-s2')));
        await tester.pump();
        await tester.enterText(find.byKey(const ValueKey('progress-weight-s2')), '3');
        await tester.tap(find.byKey(const ValueKey('relation-settings-save')));
        await tester.pumpAndSettle();
        expect(saved?['columns'], [
          {'columnId': 's1', 'weight': 1},
          {'columnId': 's2', 'weight': 3},
        ]);
      });
    });
  }
}

class _Repo extends BoardRepository {
  _Repo() : super(ApiClient.instance);

  @override
  Future<BoardLoad> fetchAuto(String boardId, {int maxItems = pagedBoardThreshold}) async {
    final board = BoardDetail(
      id: 'b',
      name: 'Board',
      type: 'main',
      workspaceName: 'W',
      isFavorite: false,
      columns: [_col('formula', id: 'f')],
      groups: [
        BoardGroup(id: 'g', title: 'G', color: 'blue', collapsed: false, items: [_item(const {})]),
      ],
      members: const [],
    );
    return BoardLoad(board: board, itemsIncluded: true, itemCount: 1, groupItemCounts: const {});
  }

  @override
  Future<void> recordVisit(String boardId) async {}
}
