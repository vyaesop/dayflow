import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'dart:async';

import 'package:dayflow/features/board/board_controller.dart';
import 'package:dayflow/features/board/board_filters.dart';
import 'package:dayflow/features/board/board_screen.dart';
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:dayflow/features/item/item_detail_screen.dart';
import 'package:dayflow/features/shell/app_shell.dart';
import 'package:dayflow/features/shell/home_shell.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/ui/layout/adaptive.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

// ------------------------------------------------------------------ helpers

const _phone = Size(390, 844);
const _tablet = Size(834, 1112);
const _desktop = Size(1440, 900);

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Me _me() => Me.fromJson({
      'user': {'id': 'u1', 'email': 'ada@example.com', 'fullName': 'Ada Lovelace', 'language': 'en'},
      'account': {'id': 'a1', 'name': 'Acme', 'slug': 'acme', 'role': 'admin'},
      'accounts': const [],
    });

class _SignedInAuth extends AuthController {
  @override
  AuthState build() => SignedIn(_me());
}

final _workspaces = [
  WorkspaceSummary.fromJson({
    'id': 'w1',
    'name': 'Main workspace',
    'boards': [
      {'id': 'b1', 'name': 'Launch plan', 'isFavorite': true},
      {'id': 'b2', 'name': 'Hiring', 'isFavorite': false, 'type': 'private'},
    ],
  }),
];

/// A router with the real shell (adaptive chrome + tab shell) around
/// placeholder pages, so the shell is tested without any network.
GoRouter _router({String initial = '/home'}) {
  Widget page(String name) => Scaffold(body: Center(child: Text('page:$name')));
  return GoRouter(
    initialLocation: initial,
    routes: [
      ShellRoute(
        builder: (context, state, child) => AdaptiveAppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/search', builder: (_, _) => page('search')),
          GoRoute(path: '/feed', builder: (_, _) => page('feed')),
          GoRoute(path: '/settings', builder: (_, _) => page('settings')),
          GoRoute(path: '/boards-new', builder: (_, _) => page('boards-new')),
          GoRoute(path: '/boards/:id', builder: (_, state) => page('board:${state.pathParameters['id']}')),
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => HomeShell(navigationShell: shell),
            branches: [
              for (final path in ['/home', '/my-work', '/notifications', '/more'])
                StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => page(path))]),
            ],
          ),
        ],
      ),
    ],
  );
}

Widget _app(GoRouter router, {Locale? locale, double textScale = 1}) => ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_SignedInAuth.new),
        workspacesProvider.overrideWith((ref) async => _workspaces),
      ],
      child: MaterialApp.router(
        theme: dayflowLightTheme(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );

// -------------------------------------------------------------- board fixture

Map<String, dynamic> _col(String id, String type, String title, {Map<String, dynamic> settings = const {}}) =>
    {'id': id, 'type': type, 'title': title, 'position': 0, 'scope': 'items', 'settings': settings};

const _labels = {
  'labels': [
    {'id': 'todo', 'label': 'To do', 'color': 'amber', 'isDone': false},
    {'id': 'done', 'label': 'Done', 'color': 'green', 'isDone': true},
  ],
};

BoardDetail _board({int items = 3, bool canEdit = true}) => BoardDetail.fromJson({
      'id': 'b1',
      'name': 'Launch',
      'type': 'main',
      'workspace': {'id': 'w1', 'name': 'Main workspace'},
      'isFavorite': false,
      'columns': [
        _col('c_status', 'status', 'Status', settings: _labels),
        _col('c_num', 'number', 'Budget'),
        _col('c_text', 'text', 'Notes'),
        _col('c_date', 'date', 'Due'),
        _col('c_long', 'long_text', 'Description'),
        _col('c_link', 'link', 'Link'),
        _col('c_tags', 'tags', 'Tags'),
      ],
      'groups': [
        {
          'id': 'g1',
          'title': 'This week',
          'color': 'blue',
          'collapsed': false,
          'items': [
            for (var i = 0; i < items; i++)
              {
                'id': 'i$i',
                'name': 'Item $i',
                'position': i + 1,
                'updatesCount': i == 0 ? 2 : 0,
                'serial': i + 1,
                'values': {
                  'c_status': {'labelId': i.isEven ? 'done' : 'todo'},
                  'c_num': {'number': i * 10},
                  'c_text': {'text': 'Note $i'},
                },
                'subitems': const [],
              },
          ],
        },
        {'id': 'g2', 'title': 'Next week', 'color': 'green', 'collapsed': false, 'items': const []},
      ],
      'members': [
        {'userId': 'u1', 'fullName': 'Ada Lovelace', 'role': 'owner'},
      ],
      'views': const [],
      'me': {'userId': 'u1', 'canEdit': canEdit, 'canManage': true},
    });

class _FixtureBoardController extends BoardController {
  @override
  Future<BoardDetail> build(String boardId) async => _board();
}

class _Actions implements BoardTableActions {
  final calls = <String>[];

  @override
  Future<void> addItem({required String groupId, required String name}) async => calls.add('addItem:$name');
  @override
  Future<void> addItemAfter({required String groupId, required String afterItemId, required String name}) async =>
      calls.add('addItemAfter:$afterItemId:$name');
  @override
  Future<BoardItem?> addSubitem({required String parentItemId, required String name}) async => null;
  @override
  Future<void> renameItem(String itemId, String name) async => calls.add('rename:$itemId:$name');
  @override
  Future<void> duplicateItem(String itemId) async => calls.add('duplicate:$itemId');
  @override
  Future<void> archiveItem(String itemId) async => calls.add('archive:$itemId');
  @override
  Future<void> trashItem(String itemId) async => calls.add('trash:$itemId');
  @override
  Future<void> moveItem({required String itemId, required String groupId, String? afterItemId}) async =>
      calls.add('move:$itemId:$groupId:$afterItemId');
  @override
  Future<void> setCell({required String itemId, required String columnId, required Map<String, dynamic>? value}) async =>
      calls.add('setCell:$itemId:$columnId');
  @override
  Future<void> addGroup(String title) async {}
  @override
  Future<void> renameGroup(String groupId, String title) async {}
  @override
  Future<void> recolorGroup(String groupId, String color) async {}
  @override
  Future<void> deleteGroup(String groupId) async {}
  @override
  Future<void> toggleCollapsed(String groupId) async => calls.add('toggle:$groupId');
  @override
  Future<void> resizeColumn(String columnId, double width) async => calls.add('resize:$columnId:${width.round()}');
  @override
  Future<void> refresh() async {}
}

Widget _table(
  BoardDetail board,
  _Actions actions, {
  BoardTableLayout? layout,
  ValueChanged<BoardItem>? onOpenItem,
  double textScale = 1,
  Locale? locale,
}) =>
    ProviderScope(
      child: MaterialApp(
        theme: dayflowLightTheme(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: BoardTableBody(
            board: board,
            actions: actions,
            config: const ViewConfig.empty(),
            quickFilter: const BoardFilter(),
            meUserId: 'u1',
            layout: layout,
            onOpenItem: onOpenItem,
          ),
        ),
      ),
    );

/// Lets a transition start, run and clean up (the panel's card shows a
/// spinner, so pumpAndSettle would never return).
Future<void> _pumpTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

// -------------------------------------------------------------------- tests

void main() {
  group('breakpoints', () {
    test('classify widths', () {
      expect(DfWindowSize.forWidth(390), DfWindowSize.compact);
      expect(DfWindowSize.forWidth(599), DfWindowSize.compact);
      expect(DfWindowSize.forWidth(600), DfWindowSize.medium);
      expect(DfWindowSize.forWidth(1023), DfWindowSize.medium);
      expect(DfWindowSize.forWidth(1024), DfWindowSize.expanded);
    });
  });

  group('adaptive shell', () {
    testWidgets('phone keeps the bottom navigation', (tester) async {
      _setSize(tester, _phone);
      await tester.pumpWidget(_app(_router()));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(DfSidebar), findsNothing);
      expect(find.byType(FloatingActionButton), findsOneWidget);
    });

    testWidgets('tablet shows a navigation rail and no bottom bar', (tester) async {
      _setSize(tester, _tablet);
      await tester.pumpWidget(_app(_router()));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(DfSidebar), findsNothing);

      await tester.tap(find.text('My work'));
      await tester.pumpAndSettle();
      expect(find.text('page:/my-work'), findsOneWidget);
    });

    testWidgets('desktop shows sidebar with workspaces, favorites and a top bar', (tester) async {
      _setSize(tester, _desktop);
      await tester.pumpWidget(_app(_router()));
      await tester.pumpAndSettle();

      expect(find.byType(DfSidebar), findsOneWidget);
      expect(find.byKey(const ValueKey('shell-top-bar')), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      // Favorites + workspace listing.
      expect(find.byKey(const ValueKey('sidebar-fav-board-b1')), findsOneWidget);
      expect(find.byKey(const ValueKey('sidebar-ws-board-b2')), findsOneWidget);

      // Boards open inside the shell; the sidebar stays.
      await tester.tap(find.byKey(const ValueKey('sidebar-ws-board-b2')));
      await tester.pumpAndSettle();
      expect(find.text('page:board:b2'), findsOneWidget);
      expect(find.byType(DfSidebar), findsOneWidget);

      // Destinations navigate.
      await tester.tap(find.byKey(const ValueKey('sidebar-/feed')));
      await tester.pumpAndSettle();
      expect(find.text('page:feed'), findsOneWidget);
    });

    testWidgets('desktop sidebar collapses to icons', (tester) async {
      final semantics = tester.ensureSemantics();
      _setSize(tester, _desktop);
      await tester.pumpWidget(_app(_router()));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byKey(const ValueKey('shell-sidebar'))).width, DfSidebar.expandedWidth);
      await tester.tap(find.byKey(const ValueKey('sidebar-collapse')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(const ValueKey('shell-sidebar'))).width, DfSidebar.collapsedWidth);
      // Collapsed rows keep their names for screen readers and tooltips.
      expect(find.bySemanticsLabel('Home'), findsWidgets);
      expect(find.byKey(const ValueKey('sidebar-fav-board-b1')), findsNothing);
      semantics.dispose();
    });

    for (final (name, size) in [('phone', _phone), ('tablet', _tablet), ('desktop', _desktop)]) {
      testWidgets('$name shell survives 200% text without overflow', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_app(_router(), textScale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shell renders in Chinese and Spanish', (tester) async {
      _setSize(tester, _phone);
      await tester.pumpWidget(_app(_router(), locale: const Locale('zh')));
      await tester.pumpAndSettle();
      expect(find.text('主页'), findsOneWidget);
      expect(find.text('我的工作'), findsOneWidget);

      await tester.pumpWidget(_app(_router(), locale: const Locale('es')));
      await tester.pumpAndSettle();
      expect(find.text('Inicio'), findsOneWidget);
    });

    testWidgets('Ctrl+K and / open search; ? lists shortcuts', (tester) async {
      _setSize(tester, _desktop);
      final router = _router();
      await tester.pumpWidget(_app(router));
      await tester.pumpAndSettle();

      // Give a page widget focus so key events have a route to travel.
      await tester.tap(find.byKey(const ValueKey('sidebar-/home')));
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.text('page:search'), findsOneWidget);

      router.go('/home');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sidebar-/home')));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.slash);
      await tester.pumpAndSettle();
      expect(find.text('page:search'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('top-bar-shortcuts')));
      await tester.pumpAndSettle();
      expect(find.text('Keyboard shortcuts'), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('board table', () {
    testWidgets('phone and tablet keep the list layout', (tester) async {
      for (final size in [_phone, _tablet]) {
        _setSize(tester, size);
        await tester.pumpWidget(_table(_board(), _Actions()));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('grid-header')), findsNothing);
        expect(find.text('Item 0'), findsOneWidget);
      }
    });

    testWidgets('desktop renders the grid with a sticky header and name column', (tester) async {
      // Narrow enough that the columns overflow and scroll sideways.
      _setSize(tester, const Size(1100, 800));
      await tester.pumpWidget(_table(_board(), _Actions()));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('grid-header')), findsOneWidget);
      expect(find.byKey(const ValueKey('grid-header:c_status')), findsOneWidget);
      expect(find.byKey(const ValueKey('grid-name:i0')), findsOneWidget);

      // Scrolling horizontally moves the cells, never the name column.
      final nameBefore = tester.getTopLeft(find.byKey(const ValueKey('grid-name:i0')));
      final cellBefore = tester.getTopLeft(find.byKey(const ValueKey('grid-cell:i0:c_status')));
      final headerBefore = tester.getTopLeft(find.byKey(const ValueKey('grid-header:c_status')));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      final center = tester.getCenter(find.byKey(const ValueKey('grid-cell:i1:c_num')));
      await tester.sendEventToBinding(pointer.hover(center));
      await tester.sendEventToBinding(pointer.scroll(const Offset(300, 0)));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(find.byKey(const ValueKey('grid-name:i0'))), nameBefore);
      final cellAfter = tester.getTopLeft(find.byKey(const ValueKey('grid-cell:i0:c_status')));
      final headerAfter = tester.getTopLeft(find.byKey(const ValueKey('grid-header:c_status')));
      expect(cellAfter.dx, lessThan(cellBefore.dx));
      // Header scrolls in lockstep with the cells.
      expect(headerBefore.dx - headerAfter.dx, closeTo(cellBefore.dx - cellAfter.dx, 0.01));
    });

    testWidgets('dragging a header edge resizes and persists the column', (tester) async {
      _setSize(tester, _desktop);
      final actions = _Actions();
      await tester.pumpWidget(_table(_board(), actions));
      await tester.pumpAndSettle();

      final header = find.byKey(const ValueKey('grid-header:c_status'));
      final before = tester.getSize(header).width;
      await tester.drag(find.byKey(const ValueKey('grid-resize:c_status')), const Offset(60, 0));
      await tester.pumpAndSettle();

      expect(tester.getSize(header).width, greaterThan(before + 40));
      expect(tester.getSize(find.byKey(const ValueKey('grid-cell:i0:c_status'))).width, tester.getSize(header).width);
      expect(actions.calls.where((c) => c.startsWith('resize:c_status')), hasLength(1));
    });

    testWidgets('rows are virtualized: 3000 items build only what is visible', (tester) async {
      _setSize(tester, _desktop);
      await tester.pumpWidget(_table(_board(items: 3000), _Actions()));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('grid-name:i0')), findsOneWidget);
      expect(find.byKey(const ValueKey('grid-name:i2999')), findsNothing);
      final built = find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('grid-name:'));
      expect(built.evaluate().length, lessThan(80));

      await tester.fling(find.byKey(const ValueKey('grid-name:i5')), const Offset(0, -3000), 5000);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('grid-name:i0')), findsNothing);
    });

    testWidgets('clicking a name opens the item through onOpenItem (side panel)', (tester) async {
      _setSize(tester, _desktop);
      BoardItem? opened;
      await tester.pumpWidget(_table(_board(), _Actions(), onOpenItem: (item) => opened = item));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('grid-name:i1')));
      await tester.pumpAndSettle();
      expect(opened?.id, 'i1');
    });

    testWidgets('keyboard: arrows move the cursor, Enter edits, Ctrl+Enter adds below', (tester) async {
      _setSize(tester, _desktop);
      final actions = _Actions();
      BoardItem? opened;
      await tester.pumpWidget(_table(_board(), actions, onOpenItem: (item) => opened = item));
      await tester.pumpAndSettle();

      // Focus the grid by clicking a name cell (also opens it).
      await tester.tap(find.byKey(const ValueKey('grid-name:i0')));
      await tester.pumpAndSettle();
      expect(opened?.id, 'i0');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      // Shift+Enter opens the focused row.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(opened?.id, 'i1');

      // Enter on the name column renames.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsWidgets);
      await tester.enterText(find.byType(TextField).last, 'Renamed');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        await tester.tap(find.text('Save').last);
        await tester.pumpAndSettle();
      }
      expect(actions.calls, contains('rename:i1:Renamed'));

      // Ctrl+Enter adds an item below the cursor row.
      await tester.tap(find.byKey(const ValueKey('grid-cell:i1:c_text')), warnIfMissed: false);
      await tester.pumpAndSettle();
      // That click opened the text editor; dismiss it.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Inserted');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        await tester.tap(find.text('Save').last);
        await tester.pumpAndSettle();
      }
      expect(actions.calls, contains('addItemAfter:i1:Inserted'));
    });

    testWidgets('right-click opens the item context menu', (tester) async {
      _setSize(tester, _desktop);
      final actions = _Actions();
      await tester.pumpWidget(_table(_board(), actions));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('grid-name:i2')), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Open item'), findsOneWidget);
      expect(find.text('Move to board'), findsOneWidget);
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      expect(actions.calls, contains('duplicate:i2'));
    });

    testWidgets('right-click works on the phone list rows too', (tester) async {
      _setSize(tester, _phone);
      final actions = _Actions();
      await tester.pumpWidget(_table(_board(), actions));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Item 1'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(actions.calls, contains('archive:i1'));
    });

    testWidgets('mouse-drag on the grip reorders, also into another group', (tester) async {
      _setSize(tester, _desktop);
      final actions = _Actions();
      await tester.pumpWidget(_table(_board(), actions));
      await tester.pumpAndSettle();

      final grip = find.descendant(
        of: find.byKey(const ValueKey('grid-name:i0')),
        matching: find.byIcon(Icons.drag_indicator_rounded),
      );
      final target = tester.getCenter(find.byKey(const ValueKey('grid-group:g2')));
      final gesture = await tester.startGesture(tester.getCenter(grip), kind: PointerDeviceKind.mouse);
      await tester.pump(kLongPressTimeout);
      final start = tester.getCenter(grip);
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(Offset.lerp(start, target + const Offset(0, 30), i / 10)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(actions.calls.where((c) => c.startsWith('move:i0:g2')), hasLength(1));
    });

    for (final (name, size, layout) in [
      ('phone', _phone, BoardTableLayout.list),
      ('tablet', _tablet, BoardTableLayout.list),
      ('desktop', _desktop, BoardTableLayout.grid),
    ]) {
      testWidgets('$name table survives 200% text without overflow', (tester) async {
        _setSize(tester, size);
        await tester.pumpWidget(_table(_board(), _Actions(), layout: layout, textScale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Item 0'), findsOneWidget);
      });
    }

    testWidgets('grid renders localized chrome', (tester) async {
      _setSize(tester, _desktop);
      await tester.pumpWidget(_table(_board(), _Actions(), locale: const Locale('zh')));
      await tester.pumpAndSettle();
      expect(find.text('项目'), findsOneWidget); // "Item" column header
    });
  });

  group('board screen', () {
    Widget host(Size size) => ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_SignedInAuth.new),
            boardControllerProvider.overrideWith(_FixtureBoardController.new),
            // The panel's card stays loading: no network in widget tests.
            itemDetailProvider.overrideWith((ref, id) => Completer<ItemDetail>().future),
            itemFilesProvider.overrideWith((ref, id) => Completer<List<AppFile>>().future),
          ],
          child: MaterialApp(
            theme: dayflowLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BoardScreen(boardId: 'b1'),
          ),
        );

    testWidgets('desktop opens items in a side panel that Esc closes', (tester) async {
      _setSize(tester, _desktop);
      await tester.pumpWidget(host(_desktop));
      await tester.pumpAndSettle();await _pumpTransition(tester);

      expect(find.byKey(const ValueKey('grid-header')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('grid-name:i1')));
      await _pumpTransition(tester);
      expect(find.byType(ItemDetailScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('item-panel-close')), findsOneWidget);
      // The board stays visible beside the panel.
      expect(find.byKey(const ValueKey('grid-name:i0')), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pumpTransition(tester);
      expect(find.byType(ItemDetailScreen), findsNothing);

      // The close button works too.
      await tester.tap(find.byKey(const ValueKey('grid-name:i2')));
      await _pumpTransition(tester);
      await tester.tap(find.byKey(const ValueKey('item-panel-close')));
      await _pumpTransition(tester);
      expect(find.byType(ItemDetailScreen), findsNothing);
    });

    testWidgets('board screen at 200% text on phone and desktop', (tester) async {
      for (final size in [_phone, _desktop]) {
        _setSize(tester, size);
        await tester.pumpWidget(MediaQuery(
          data: MediaQueryData(size: size, textScaler: const TextScaler.linear(2)),
          child: host(size),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('layout primitives', () {
    testWidgets('DfSidePanelLayout shows and hides the panel', (tester) async {
      _setSize(tester, _desktop);
      Widget host(Widget? panel) => MaterialApp(
            home: Scaffold(body: DfSidePanelLayout(panel: panel, child: const Text('content'))),
          );
      await tester.pumpWidget(host(null));
      expect(find.text('panel'), findsNothing);
      await tester.pumpWidget(host(const Text('panel', key: ValueKey('p'))));
      await tester.pumpAndSettle();
      expect(find.text('panel'), findsOneWidget);
      expect(tester.getTopLeft(find.text('panel')).dx, greaterThan(_desktop.width - 440 - 1));
    });

    testWidgets('DfAdaptiveBuilder follows the given width', (tester) async {
      Widget host(double width) => MaterialApp(
            home: Center(
              child: SizedBox(
                width: width,
                child: DfAdaptiveBuilder(
                  compact: (_) => const Text('compact'),
                  medium: (_) => const Text('medium'),
                  expanded: (_) => const Text('expanded'),
                ),
              ),
            ),
          );
      _setSize(tester, _desktop);
      await tester.pumpWidget(host(300));
      expect(find.text('compact'), findsOneWidget);
      await tester.pumpWidget(host(700));
      expect(find.text('medium'), findsOneWidget);
      await tester.pumpWidget(host(1200));
      expect(find.text('expanded'), findsOneWidget);
    });
  });
}
