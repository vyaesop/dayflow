import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/dashboards/dashboard_models.dart';
import 'package:dayflow/features/dashboards/dashboards_screen.dart';
import 'package:dayflow/features/dashboards/widget_editor_sheet.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements DashboardsApi {
  _FakeApi({this.canEdit = true});
  final bool canEdit;
  List<DashboardWidgetConfig>? saved;

  late Dashboard dashboard = Dashboard(id: 'd1', name: 'Overview', isShared: true, canEdit: canEdit, widgets: const [
    DashboardWidgetConfig(id: 'late', type: 'number', metric: 'overdue', boardIds: ['b1']),
    DashboardWidgetConfig(id: 'who', type: 'chart', groupBy: 'person', boardIds: ['b1']),
    DashboardWidgetConfig(id: 'ring', type: 'chart', groupBy: 'status', chart: 'pie', boardIds: ['b1'], size: 'full'),
    DashboardWidgetConfig(id: 'bat', type: 'battery', title: 'Health', boardIds: ['b1']),
    DashboardWidgetConfig(id: 'next', type: 'upcoming', boardIds: ['b1']),
  ]);

  static const _statuses = [
    DashboardSlice(key: 'done', label: 'Done', color: 'green', count: 3),
    DashboardSlice(count: 1),
  ];

  @override
  Future<Dashboard> get(String id) async => dashboard;
  @override
  Future<List<Dashboard>> list() async => [dashboard];
  @override
  Future<Map<String, DashboardWidgetData>> data(String id) async => {
        // Anything added during a test.
        for (final w in saved ?? const <DashboardWidgetConfig>[]) w.id: const DashboardWidgetData(value: 0),
        'late': const DashboardWidgetData(value: 4, unavailableBoards: 1),
        'who': DashboardWidgetData(slices: [
          for (var i = 0; i < 10; i++) DashboardSlice(key: 'u$i', label: 'Person $i', count: 10 - i),
          const DashboardSlice(count: 2),
        ]),
        'ring': const DashboardWidgetData(slices: _statuses),
        'bat': const DashboardWidgetData(slices: _statuses),
        'next': DashboardWidgetData(
          items: [(itemId: 'i1', name: 'Ship it', date: DateTime(2026, 6, 12), boardName: 'Plan', color: 'blue')],
        ),
      };
  @override
  Future<Dashboard> update(String id, {String? name, bool? isShared, List<DashboardWidgetConfig>? widgets}) async {
    saved = widgets;
    return dashboard = Dashboard(id: id, name: name ?? dashboard.name, isShared: true, canEdit: canEdit, widgets: widgets ?? dashboard.widgets);
  }

  @override
  Future<Dashboard> create(String name) async => dashboard;
  @override
  Future<void> delete(String id) async {}
}

class _NoAuth extends AuthController {
  @override
  AuthState build() => const SignedOut();
}

Future<void> _pump(WidgetTester tester, _FakeApi api, Widget screen, {Size size = const Size(1200, 1000), double scale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      dashboardsApiProvider.overrideWithValue(api),
      authControllerProvider.overrideWith(_NoAuth.new),
      workspacesProvider.overrideWith((ref) async => const [
            WorkspaceSummary(id: 'w', name: 'Main', boards: [
              BoardSummary(id: 'b1', name: 'Plan', workspaceName: 'Main', isFavorite: false),
              BoardSummary(id: 'b2', name: 'Budget', workspaceName: 'Main', isFavorite: false),
            ]),
          ]),
      boardNumberColumnsProvider.overrideWith((ref, id) async => [
            BoardColumn.fromJson({'id': 'n-$id', 'type': 'number', 'title': 'Hours $id', 'position': 0, 'scope': 'items', 'settings': const <String, dynamic>{}}),
          ]),
    ],
    child: MaterialApp(
      theme: dayflowLightTheme(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: screen,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  const screen = DashboardDetailScreen(dashboardId: 'd1');

  testWidgets('draws every widget type on phone, desktop and at 200% text', (tester) async {
    for (final (size, scale) in [(const Size(1200, 1600), 1.0), (const Size(390, 800), 1.0), (const Size(390, 800), 2.0)]) {
      await _pump(tester, _FakeApi(), screen, size: size, scale: scale);
      expect(tester.takeException(), isNull);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('4'), findsWidgets);
    }
  });

  testWidgets('folds the tail into Other and names the empty bucket', (tester) async {
    await _pump(tester, _FakeApi(), screen, size: const Size(1200, 1600));
    expect(find.text('Person 0'), findsOneWidget);
    expect(find.text('Person 8'), findsNothing);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('No status · 1'), findsNWidgets(2));
    expect(find.textContaining('1 of the chosen boards'), findsOneWidget);
  });

  testWidgets('people who cannot edit get no editing controls', (tester) async {
    await _pump(tester, _FakeApi(canEdit: false), screen);
    expect(find.byKey(const Key('dashboard-add-widget')), findsNothing);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
  });

  testWidgets('adding a sum widget needs a board and a column', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api, screen);
    await tester.tap(find.byKey(const Key('dashboard-add-widget')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Sum'));
    await tester.pumpAndSettle();
    Future<void> tapIn(Finder target) async {
      await tester.dragUntilVisible(target, find.descendant(of: find.byType(WidgetEditorSheet), matching: find.byType(ListView)), const Offset(0, -100));
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tapIn(find.byKey(const Key('widget-board-b2')));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.saved, isNull);

    await tapIn(find.byKey(const Key('widget-column-n-b2')));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.saved, hasLength(6));
    expect(api.saved!.last.toJson(), containsPair('columnIds', ['n-b2']));
    expect(api.saved!.last.toJson(), containsPair('metric', 'sum'));
  });
}
