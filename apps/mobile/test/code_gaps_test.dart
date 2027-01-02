import 'dart:convert';

import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/admin/admin_common.dart';
import 'package:dayflow/features/agile/agile_models.dart';
import 'package:dayflow/features/agile/agile_setup_screen.dart';
import 'package:dayflow/features/board/board_controller.dart';
import 'package:dayflow/features/board/board_filters.dart';
import 'package:dayflow/features/board/board_repository.dart';
import 'package:dayflow/features/board/board_screen.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/features/item/status_history_sheet.dart';
import 'package:dayflow/features/maps/geojson_transfer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

BoardDetail _board() => BoardDetail.fromJson({
      'id': 'b1',
      'name': 'Sites',
      'type': 'main',
      'workspace': {'id': 'w1', 'name': 'Main'},
      'isFavorite': false,
      'me': {'canEdit': true, 'canManage': true, 'canCreateItems': true},
      'columns': [
        {
          'id': 's',
          'type': 'status',
          'title': 'Status',
          'position': 0,
          'scope': 'items',
          'settings': {
            'labels': [
              {'id': 'todo', 'label': 'To do', 'color': 'amber', 'isDone': false},
              {'id': 'done', 'label': 'Done', 'color': 'green', 'isDone': true},
            ],
          },
        },
        {'id': 't', 'type': 'text', 'title': 'Notes', 'position': 1, 'scope': 'items', 'settings': <String, dynamic>{}},
        {'id': 'g', 'type': 'geo', 'title': 'Site', 'position': 2, 'scope': 'items', 'settings': <String, dynamic>{}},
      ],
      'groups': [
        {
          'id': 'g1',
          'title': 'All',
          'color': 'blue',
          'collapsed': false,
          'items': [
            {
              'id': 'i1',
              'name': 'Clinic',
              'position': 1,
              'updatesCount': 0,
              'serial': 1,
              'values': {
                's': {'labelId': 'done'},
              },
              'subitems': const <dynamic>[],
            },
          ],
        },
      ],
      'members': const <dynamic>[],
    });

class _NoActions implements BoardTableActions {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeApi implements ApiClient {
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> post(String path, {Object? body, bool noAuth = false, bool cacheRead = false}) async {
    bodies.add(body! as Map<String, dynamic>);
    final sent = ((body as Map)['featureCollection'] as Map)['features'] as List;
    return {
      'created': sent.length - 1,
      'errors': [
        {'feature': 0, 'message': 'bad'},
      ],
    };
  }

  @override
  Future<String> getText(String path) async => '{"path":"$path"}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoRepository implements BoardRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not loaded in this test');
}

Widget _app(Widget child, {List<Override> overrides = const []}) => ProviderScope(
      overrides: [boardRepositoryProvider.overrideWithValue(_NoRepository()), ...overrides],
      child: MaterialApp(theme: dayflowLightTheme(), home: Scaffold(body: child)),
    );

void main() {
  group('list view', () {
    Widget table({required bool condensed}) => _app(BoardTableBody(
          board: _board(),
          actions: _NoActions(),
          config: const ViewConfig.empty(),
          quickFilter: const BoardFilter(),
          condensed: condensed,
        ));

    testWidgets('shows only filled cells, as rows on a wide window too', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(table(condensed: false));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Notes'), findsWidgets, reason: 'the table has a header or placeholder per column');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(table(condensed: true));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Clinic'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Notes'), findsNothing);
    });
  });

  group('status history', () {
    final now = DateTime(2026, 5, 10, 12);
    final changes = [
      StatusChange(id: '2', columnId: 's', fromLabelId: 'todo', toLabelId: 'done', at: DateTime(2026, 5, 9, 12), actorName: 'Sara'),
      StatusChange(id: '1', columnId: 's', toLabelId: 'todo', at: DateTime(2026, 5, 6, 12)),
    ];

    test('each status lasts until the next change of its column', () {
      expect(statusDurations(changes, now), {'2': const Duration(days: 1), '1': const Duration(days: 3)});
    });

    testWidgets('lists labels, who changed them and how long they lasted', (tester) async {
      await tester.pumpWidget(_app(
        StatusHistorySheet(itemId: 'i1', columns: _board().columns),
        overrides: [statusHistoryProvider('i1').overrideWith((ref) async => changes)],
      ));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('To do'), findsNWidgets(2));
      expect(find.textContaining('Sara'), findsOneWidget);
      expect(find.textContaining('Automatic'), findsOneWidget);
      expect(find.text('3 days'), findsOneWidget);
    });

    testWidgets('shows a load error', (tester) async {
      await tester.pumpWidget(_app(
        StatusHistorySheet(itemId: 'i1', columns: _board().columns),
        overrides: [statusHistoryProvider('i1').overrideWith((ref) => throw StateError('x'))],
      ));
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('GeoJSON', () {
    test('only a FeatureCollection is accepted', () {
      expect(parseFeatureCollection(utf8.encode('{"type":"FeatureCollection","features":[]}')), isNotNull);
      expect(parseFeatureCollection(utf8.encode('{"type":"Point"}')), isNull);
      expect(parseFeatureCollection(utf8.encode('not json')), isNull);
      expect(parseFeatureCollection([0xff, 0xfe]), isNull);
    });

    test('large files go in batches, with errors numbered across the file', () async {
      final api = _FakeApi();
      final result = await GeoJsonApi(api).import('b1', {'type': 'FeatureCollection', 'features': List.filled(150, const <String, dynamic>{})});
      expect(api.bodies, hasLength(2));
      expect(result.created, 148);
      expect(result.errors, ['#1: bad', '#101: bad']);
    });

    testWidgets('exports the current view and reports import problems', (tester) async {
      final saved = <String, String>{};
      await tester.pumpWidget(_app(
        GeoJsonMenu(board: _board(), viewId: 'v1'),
        overrides: [
          geoJsonApiProvider.overrideWithValue(GeoJsonApi(_FakeApi())),
          geoJsonPickerProvider.overrideWithValue(() async => utf8.encode('{"type":"FeatureCollection","features":[{},{}]}')),
          adminFileSaverProvider.overrideWithValue((name, bytes, {bool isText = false}) async {
            saved[name] = utf8.decode(bytes);
            return FileSaveOutcome.saved;
          }),
        ],
      ));
      await tester.tap(find.byKey(const ValueKey('map-geojson-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Export GeoJSON'));
      await tester.pumpAndSettle();
      expect(saved['map.geojson'], contains('viewId=v1'));

      await tester.tap(find.byKey(const ValueKey('map-geojson-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import GeoJSON'));
      await tester.pumpAndSettle();
      expect(find.text('1 item created'), findsOneWidget);
      expect(find.text('#1: bad'), findsOneWidget);
    });
  });

  testWidgets('agile setup imports older history and says how much', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_app(AgileSetupForm(
      board: _board(),
      settings: AgileSettings.fromJson(const {'boardId': 'b1'}),
      flagged: const [],
      onSave: (_) async {},
      onBackfill: () async => ++calls + 4,
    )));
    await tester.tap(find.byKey(const ValueKey('agile-backfill')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('5 changes added'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });
}
