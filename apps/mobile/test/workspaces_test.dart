import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/home/home_providers.dart';
import 'package:dayflow/features/home/home_screen.dart';
import 'package:dayflow/features/shell/app_shell.dart';
import 'package:dayflow/features/workspaces/workspace_api.dart';
import 'package:dayflow/features/workspaces/workspace_sheets.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _phone = Size(390, 844);
const _desktop = Size(1440, 1000);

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

List<WorkspaceSummary> _workspaces({bool emptyMarketing = false}) => [
      WorkspaceSummary.fromJson({
        'id': 'w1',
        'name': 'Main workspace',
        'kind': 'open',
        'myRole': 'owner',
        'isMember': true,
        'canManage': true,
        'canAddBoards': true,
        'folders': [
          {'id': 'f1', 'name': 'Projects', 'parentFolderId': null, 'position': 1},
          {'id': 'f2', 'name': 'Archive 2026', 'parentFolderId': 'f1', 'position': 1},
        ],
        'boards': [
          {'id': 'b1', 'name': 'Launch plan', 'isFavorite': false, 'folderId': null},
          {'id': 'b2', 'name': 'Roadmap', 'isFavorite': false, 'folderId': 'f1'},
          {'id': 'b3', 'name': 'Old roadmap', 'isFavorite': false, 'folderId': 'f2'},
        ],
      }),
      WorkspaceSummary.fromJson({
        'id': 'w2',
        'name': 'Marketing',
        'kind': 'closed',
        'myRole': 'owner',
        'isMember': true,
        'canManage': true,
        'canAddBoards': true,
        'folders': const [],
        'boards': emptyMarketing ? const [] : [
          {'id': 'b4', 'name': 'Campaigns', 'isFavorite': false},
        ],
      }),
    ];

class _FakeWorkspaceApi extends WorkspaceApi {
  final calls = <String>[];
  Map<String, dynamic>? moveBody;
  String? movedBoardId;
  String? deletedId;
  String? deleteTarget;

  /// Answers the first delete without a target with 409 workspace_not_empty.
  bool refuseUntargetedDelete = false;

  @override
  Future<void> moveBoard(String boardId, {String? workspaceId, String? folderId}) async {
    movedBoardId = boardId;
    moveBody = moveBoardBody(workspaceId: workspaceId, folderId: folderId);
  }

  @override
  Future<void> delete(String id, {String? moveBoardsTo}) async {
    calls.add('delete:$id:$moveBoardsTo');
    if (moveBoardsTo == null && refuseUntargetedDelete) {
      throw const ApiException(
        'Workspace still has boards',
        statusCode: 409,
        data: {'code': 'workspace_not_empty', 'boardCount': 3},
      );
    }
    deletedId = id;
    deleteTarget = moveBoardsTo;
  }
}

Widget _host(Widget child, _FakeWorkspaceApi api, {List<WorkspaceSummary>? workspaces}) => ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_SignedInAuth.new),
        workspacesProvider.overrideWith((ref) async => workspaces ?? _workspaces()),
        homeOverviewProvider.overrideWith((ref) async => HomeOverview.fromJson(const {'greetingName': 'Ada'})),
        workspaceApiProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        theme: dayflowLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );

Widget _sidebar() => const Scaffold(body: Row(children: [DfSidebar(location: '/home'), Expanded(child: SizedBox())]));

void main() {
  test('move body always carries folderId and only a changed workspace', () {
    expect(moveBoardBody(folderId: 'f1'), {'folderId': 'f1'});
    expect(moveBoardBody(workspaceId: 'w2'), {'workspaceId': 'w2', 'folderId': null});
  });

  test('folder tree groups boards and one level of sub-folders', () {
    final ws = _workspaces().first;
    expect(ws.topFolders.map((f) => f.id), ['f1']);
    expect(ws.subfolders('f1').map((f) => f.id), ['f2']);
    expect(ws.boardsIn(null).map((b) => b.id), ['b1']);
    expect(ws.boardsIn('f2').map((b) => b.id), ['b3']);
    expect(_workspaces()[1].isClosed, isTrue);
  });

  testWidgets('sidebar shows folders, boards in folders and the closed badge (desktop)', (tester) async {
    _setSize(tester, _desktop);
    await tester.pumpWidget(_host(_sidebar(), _FakeWorkspaceApi()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('sidebar-folder-f1')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-folder-f2')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-ws-board-b2')), findsOneWidget);
    expect(find.byKey(const ValueKey('sidebar-ws-board-b3')), findsOneWidget);
    expect(find.byKey(const ValueKey('ws-closed-w2')), findsOneWidget);
    expect(find.byKey(const ValueKey('ws-closed-w1')), findsNothing);

    // Collapsing a folder hides its boards.
    await tester.tap(find.byKey(const ValueKey('sidebar-folder-f1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sidebar-ws-board-b2')), findsNothing);
    expect(find.byKey(const ValueKey('sidebar-ws-board-b1')), findsOneWidget);
  });

  testWidgets('home lists folders and the closed badge (phone)', (tester) async {
    _setSize(tester, _phone);
    await tester.pumpWidget(_host(const HomeScreen(), _FakeWorkspaceApi()));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(const ValueKey('home-folder-f2')), 200);
    expect(find.byKey(const ValueKey('home-folder-f1')), findsOneWidget);
    expect(find.text('Old roadmap'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('ws-closed-w2')), 200);
    expect(find.byKey(const ValueKey('ws-closed-w2')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting a workspace with boards asks where to move them', (tester) async {
    _setSize(tester, _desktop);
    final api = _FakeWorkspaceApi();
    await tester.pumpWidget(_host(_sidebar(), api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ws-menu-w1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete workspace'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ws-delete-has-boards')), findsOneWidget);
    expect(find.textContaining('It still holds 3 boards'), findsOneWidget);
    final confirm = find.byKey(const ValueKey('ws-delete-confirm'));
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('ws-delete-target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marketing').last);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(api.deletedId, 'w1');
    expect(api.deleteTarget, 'w2');
  });

  testWidgets('a 409 workspace_not_empty turns into the move choice (phone)', (tester) async {
    _setSize(tester, _phone);
    final api = _FakeWorkspaceApi()..refuseUntargetedDelete = true;
    final list = _workspaces(emptyMarketing: true);
    await tester.pumpWidget(_host(
      Scaffold(body: Consumer(builder: (context, ref, _) => TextButton(
        onPressed: () => showDeleteWorkspaceDialog(context, ref, list[1]),
        child: const Text('go'),
      ))),
      api,
      workspaces: list,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ws-delete-has-boards')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('ws-delete-confirm')));
    await tester.pumpAndSettle();
    expect(api.calls, ['delete:w2:null']);
    expect(find.textContaining('It still holds 3 boards'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ws-delete-target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main workspace').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ws-delete-confirm')));
    await tester.pumpAndSettle();
    expect(api.calls.last, 'delete:w2:w1');
  });

  testWidgets('move board from the sidebar row menu sends folderId only within a workspace', (tester) async {
    _setSize(tester, _desktop);
    final api = _FakeWorkspaceApi();
    await tester.pumpWidget(_host(_sidebar(), api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sidebar-ws-board-menu-b1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to…'));
    await tester.pumpAndSettle();

    final submit = find.byKey(const ValueKey('move-board-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull, reason: 'current location is selected');
    await tester.tap(find.byKey(const ValueKey('move-dest-w1-f2')));
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(api.movedBoardId, 'b1');
    expect(api.moveBody, {'folderId': 'f2'});
  });

  testWidgets('move board to another workspace (phone)', (tester) async {
    _setSize(tester, _phone);
    final api = _FakeWorkspaceApi();
    await tester.pumpWidget(_host(
      Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => showMoveBoardSheet(context, boardId: 'b2', boardName: 'Roadmap'),
        child: const Text('go'),
      ))),
      api,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('Current location'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('move-dest-w2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('move-board-submit')));
    await tester.pumpAndSettle();

    expect(api.moveBody, {'workspaceId': 'w2', 'folderId': null});
    expect(tester.takeException(), isNull);
  });
}
