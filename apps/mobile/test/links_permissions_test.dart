import 'dart:convert';

import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/board/board_controller.dart';
import 'package:dayflow/features/board/board_filters.dart';
import 'package:dayflow/features/board/board_members_sheet.dart';
import 'package:dayflow/features/board/board_permissions.dart';
import 'package:dayflow/features/board/board_repository.dart';
import 'package:dayflow/features/board/board_screen.dart';
import 'package:dayflow/features/board/cell_editors.dart';
import 'package:dayflow/features/board/relations/relations_api.dart' show ItemRef;
import 'package:dayflow/features/board/view_engine.dart';
import 'package:dayflow/features/item/item_links.dart';
import 'package:dayflow/features/members/members_providers.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _sizes = [('desktop', Size(1280, 800)), ('phone', Size(390, 844))];

final _en = lookupAppLocalizations(const Locale('en'));

const _members = [
  BoardMember(userId: 'u1', fullName: 'Ada Lovelace', role: 'member'),
  BoardMember(userId: 'u2', fullName: 'Grace Hopper', role: 'member'),
];

Future<void> _pump(WidgetTester tester, Size size, Widget body, {List<Override> overrides = const []}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [assignableMembersProvider.overrideWith((ref) async => _members), ...overrides],
    child: MaterialApp(
      theme: dayflowLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: body),
    ),
  ));
  await tester.pump();
}

// ------------------------------------------------------------------ fakes

class _FakeLinks extends ItemLinksApi {
  _FakeLinks(this.current);

  ItemLinks current;
  List<ItemRef> results = const [
    ItemRef(id: 'i9', name: 'Write spec', boardId: 'b2', boardName: 'Docs'),
    ItemRef(id: 'i1', name: 'This item', boardId: 'b1', boardName: 'Launch'),
  ];
  ApiException? addError;
  final calls = <String>[];

  @override
  Future<ItemLinks> fetch(String itemId) async => current;

  @override
  Future<ItemLinks> add(String itemId, {required String type, required String otherItemId}) async {
    calls.add('add:$type:$otherItemId');
    final error = addError;
    if (error != null) throw error;
    return current = ItemLinks(links: [
      ...current.links,
      ItemLink(id: 'new', type: type, item: results.firstWhere((r) => r.id == otherItemId)),
    ]);
  }

  @override
  Future<void> remove(String linkId) async {
    calls.add('remove:$linkId');
    current = ItemLinks(
      links: current.links.where((l) => l.id != linkId).toList(),
      childDone: current.childDone,
      childTotal: current.childTotal,
    );
  }

  @override
  Future<List<ItemRef>> search(String query) async {
    calls.add('search:$query');
    return results;
  }
}

class _FakeRepo extends BoardRepository {
  _FakeRepo() : super(ApiClient.instance);

  final calls = <String>[];
  Object? lastPermissions;
  BoardMemberList members = BoardMemberList.fromJson(_json({
    'canManage': true,
    'members': [
      {'userId': 'u1', 'fullName': 'Ada Lovelace', 'email': 'ada@x.io', 'role': 'owner', 'accountRole': 'admin', 'isYou': true},
    ],
    'teams': [
      {'teamId': 't1', 'name': 'Design', 'color': 'pink', 'role': 'member', 'memberCount': 3, 'isMine': true},
    ],
  }));

  @override
  Future<List<({String id, String name, String? color, int memberCount})>> accountTeams() async => const [
        (id: 't1', name: 'Design', color: 'pink', memberCount: 3),
        (id: 't2', name: 'Platform', color: 'teal', memberCount: 5),
      ];

  @override
  Future<BoardMemberList> boardMembers(String boardId) async => members;

  @override
  Future<BoardMemberList> addBoardTeam({required String boardId, required String teamId, String role = 'member'}) async {
    calls.add('addTeam:$teamId:$role');
    members = BoardMemberList(members: members.members, canManage: true, teams: [
      ...members.teams,
      BoardTeam(teamId: teamId, name: 'Platform', role: role, memberCount: 5),
    ]);
    return members;
  }

  @override
  Future<void> setPermissionMode(String boardId, String mode, {String? assignedColumnId}) async =>
      calls.add('mode:$mode:$assignedColumnId');

  @override
  Future<void> setColumnPermissions(String columnId, Map<String, dynamic>? permissions) async {
    calls.add('columnPermissions:$columnId');
    lastPermissions = permissions;
  }
}

// ---------------------------------------------------------------- fixtures

ItemLinks _links() => ItemLinks.fromJson(_json({
      'itemId': 'i1',
      'childProgress': {'done': 1, 'total': 2},
      'links': [
        {
          'id': 'l1',
          'type': 'is_blocked_by',
          'restricted': false,
          'item': {
            'id': 'i2',
            'name': 'Design review',
            'boardId': 'b1',
            'boardName': 'Launch',
            'status': {'label': 'Working on it', 'color': 'amber', 'isDone': false},
          },
        },
        {'id': 'l2', 'type': 'relates_to', 'restricted': true},
        {
          'id': 'l3',
          'type': 'child',
          'item': {'id': 'i3', 'name': 'Copy deck', 'boardId': 'b1', 'boardName': 'Launch'},
        },
      ],
    }));

/// Fixture maps typed as decoded JSON is.
Map<String, dynamic> _json(Map<String, Object?> raw) => jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;

Map<String, dynamic> _col(String id, String type, String title, {String scope = 'items', bool canEdit = true}) =>
    {'id': id, 'type': type, 'title': title, 'position': 0, 'scope': scope, 'settings': const {}, 'canEdit': canEdit};

BoardDetail _board({
  String mode = 'edit_everything',
  bool canEdit = true,
  bool canManage = false,
  bool structure = true,
  bool create = true,
  bool all = true,
  String? assignedColumnId,
  List<String> teamIds = const [],
  bool notesEditable = true,
}) =>
    BoardDetail.fromJson(_json({
      'id': 'b1',
      'name': 'Launch',
      'type': 'main',
      'workspace': {'id': 'w1', 'name': 'Main'},
      'permissionMode': mode,
      'assignedColumnId': assignedColumnId,
      'columns': [
        _col('c_people', 'people', 'Owner'),
        _col('c_text', 'text', 'Notes', canEdit: notesEditable),
      ],
      'groups': [
        {
          'id': 'g1',
          'title': 'This week',
          'color': 'blue',
          'position': 0,
          'items': [
            {
              'id': 'i1',
              'name': 'Mine',
              'position': 1,
              'values': {
                'c_people': {'userIds': <String>[], 'teamIds': ['t1']},
              },
            },
            {'id': 'i2', 'name': 'Theirs', 'position': 2, 'values': const <String, dynamic>{}},
          ],
        },
      ],
      'members': const [],
      'me': {
        'userId': 'u1',
        'role': canManage ? 'owner' : 'member',
        'canEdit': canEdit,
        'canManage': canManage,
        'canEditStructure': structure,
        'canCreateItems': create,
        'canEditAllItems': all,
        'canPostUpdates': true,
        'teamIds': teamIds,
      },
    }));

class _NoopActions implements BoardTableActions {
  final calls = <String>[];
  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation.memberName.toString());
    return Future<void>.value();
  }
}

void main() {
  group('BoardDetail permissions', () {
    test('edit_assigned_rows: team assignment through any People column', () {
      final board = _board(mode: 'edit_assigned_rows', structure: false, create: false, all: false, teamIds: ['t1']);
      final mine = board.findItem('i1')!;
      final theirs = board.findItem('i2')!;
      expect(board.canEditItem(mine), isTrue);
      expect(board.canEditItem(theirs), isFalse);
      expect(board.canEditCell(mine, board.columns[1]), isTrue);
      expect(boardEditRefusal(_en, board, theirs, board.columns[1]), _en.errBoardAssignedRowsOnly);
    });

    test('column edit restriction and view-only refusals', () {
      final restricted = _board(notesEditable: false);
      expect(restricted.canEditCell(restricted.findItem('i1')!, restricted.columns[1]), isFalse);
      expect(boardEditRefusal(_en, restricted, restricted.findItem('i1')!, restricted.columns[1]), _en.errColumnEditRestricted);

      final viewOnly = _board(mode: 'view_only', canEdit: false, structure: false, create: false, all: false);
      expect(viewOnly.canEditItem(viewOnly.findItem('i1')!), isFalse);
      expect(boardEditRefusal(_en, viewOnly, viewOnly.findItem('i1')!, viewOnly.columns[1]), _en.errBoardViewOnly(_en.term.board.one, _en.term.board.oneCap));
    });

    test('banner text per mode; nothing for owners', () {
      expect(boardPermissionNotice(_en, _board()), isNull);
      expect(boardPermissionNotice(_en, _board(mode: 'edit_content', structure: false)), _en.permBannerContent(_en.term.item.many, _en.term.item.manyCap, _en.term.group.many, _en.term.group.manyCap));
      expect(boardPermissionNotice(_en, _board(mode: 'edit_assigned_rows', all: false, create: false)), _en.permBannerAssigned);
      expect(
        boardPermissionNotice(_en, _board(mode: 'view_only', canEdit: false, structure: false, create: false, all: false)),
        _en.permBannerViewOnly(_en.term.board.one, _en.term.board.oneCap),
      );
      expect(boardPermissionNotice(_en, _board(mode: 'view_only', canManage: true)), isNull);
    });

    test('older servers without the fine-grained flags fall back to canEdit', () {
      final board = BoardDetail.fromJson({
        'id': 'b',
        'name': 'B',
        'columns': const [],
        'groups': const [],
        'members': const [],
        'me': {'canEdit': false},
      });
      expect(board.canEditStructure, isFalse);
      expect(board.canCreateItems, isFalse);
      expect(board.permissionMode, 'edit_everything');
    });
  });

  for (final (name, size) in _sizes) {
    group('at $name size', () {
      // ------------------------------------------------------------ links
      testWidgets('links panel groups links, shows restricted entries and the roll-up', (tester) async {
        final api = _FakeLinks(_links());
        await _pump(tester, size, const SingleChildScrollView(child: ItemLinksPanel(itemId: 'i1', canEdit: true)),
            overrides: [itemLinksApiProvider.overrideWithValue(api)]);
        await tester.pump();

        expect(find.text(_en.linksTypeBlockedBy), findsOneWidget);
        expect(find.text('Design review'), findsOneWidget);
        expect(find.text('Working on it'), findsOneWidget);
        expect(find.text(_en.linksTypeRelates), findsOneWidget);
        expect(find.text(_en.linksRestricted(_en.term.item.one, _en.term.item.oneCap)), findsOneWidget);
        expect(find.text(_en.linksTypeChildren), findsOneWidget);
        expect(find.text(_en.linksChildProgress(1, 2)), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('item-link-remove-l1')));
        await tester.pump();
        expect(api.calls, contains('remove:l1'));
        expect(find.text('Design review'), findsNothing);
        await tester.pump(const Duration(seconds: 4)); // toast
      });

      testWidgets('read-only links panel has no add or remove', (tester) async {
        await _pump(tester, size, const SingleChildScrollView(child: ItemLinksPanel(itemId: 'i1', canEdit: false)),
            overrides: [itemLinksApiProvider.overrideWithValue(_FakeLinks(_links()))]);
        await tester.pump();
        expect(find.byKey(const ValueKey('item-links-add')), findsNothing);
        expect(find.byKey(const ValueKey('item-link-remove-l1')), findsNothing);
      });

      testWidgets('adds a link of the chosen type; refusals are localized', (tester) async {
        final api = _FakeLinks(const ItemLinks(links: []));
        await _pump(tester, size, const SingleChildScrollView(child: ItemLinksPanel(itemId: 'i1', canEdit: true)),
            overrides: [itemLinksApiProvider.overrideWithValue(api)]);
        await tester.pump();
        expect(find.text(_en.linksEmpty), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('item-links-add')));
        await tester.pumpAndSettle();
        // The item itself is never offered.
        expect(find.byKey(const ValueKey('add-link-result-i1')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('add-link-type')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(_en.linksTypeBlocks).last);
        await tester.pumpAndSettle();

        // First attempt: the server refuses (cycle) and the sheet stays open.
        api.addError = const ApiException('cycle', statusCode: 400, data: {'code': 'link_cycle'});
        await tester.tap(find.byKey(const ValueKey('add-link-result-i9')));
        await tester.pumpAndSettle();
        expect(find.text(_en.errLinkCycle), findsOneWidget);

        api.addError = const ApiException('deep', statusCode: 400, data: {'code': 'link_max_depth', 'maxDepth': 5});
        await tester.tap(find.byKey(const ValueKey('add-link-result-i9')));
        await tester.pumpAndSettle();
        expect(find.text(_en.errLinkMaxDepth(5)), findsOneWidget);

        api.addError = null;
        await tester.tap(find.byKey(const ValueKey('add-link-result-i9')));
        await tester.pumpAndSettle();
        expect(api.calls.where((c) => c.startsWith('add:')).last, 'add:blocks:i9');
        expect(find.text('Write spec'), findsOneWidget);
        expect(find.text(_en.linksTypeBlocks), findsOneWidget);
      });

      // ------------------------------------------------- permission modes
      testWidgets('permission sheet explains modes and asks for the assigned column', (tester) async {
        final repo = _FakeRepo();
        await _pump(tester, size, BoardPermissionsSheet(board: _board(canManage: true)),
            overrides: [boardRepositoryProvider.overrideWithValue(repo)]);

        for (final mode in boardPermissionModes) {
          expect(find.byKey(ValueKey('perm-mode-$mode')), findsOneWidget);
        }
        expect(find.text(_en.permModeViewOnlyBody(_en.term.update.many, _en.term.update.manyCap)), findsOneWidget);
        expect(find.byKey(const ValueKey('perm-assigned-column')), findsNothing);

        await tester.tap(find.byKey(const ValueKey('perm-mode-edit_assigned_rows')));
        await tester.pump();
        expect(find.byKey(const ValueKey('perm-assigned-column')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('perm-assigned-column')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Owner').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('perm-save')));
        await tester.pump();
        expect(repo.calls, ['mode:edit_assigned_rows:c_people']);
        await tester.pump(const Duration(seconds: 4));
      });

      testWidgets('board table respects the permission mode', (tester) async {
        // Wide windows get the grid, phones the list (as BoardTableBody picks).
        final grid = size.width >= 1024;
        final addItem = grid ? find.byKey(const ValueKey('grid-add:g1')) : find.text(_en.boardScreenAddItem('item'));
        Future<void> pumpBoard(BoardDetail board) => _pump(
              tester,
              size,
              Column(children: [
                BoardPermissionBanner(board: board),
                Expanded(
                  child: BoardTableBody(
                    board: board,
                    actions: _NoopActions(),
                    config: const ViewConfig.empty(),
                    quickFilter: const BoardFilter(),
                    meUserId: 'u1',
                    layout: grid ? BoardTableLayout.grid : BoardTableLayout.list,
                  ),
                ),
              ]),
            );

        await pumpBoard(_board());
        expect(addItem, findsOneWidget);
        expect(find.byKey(const ValueKey('board-permission-banner')), findsNothing);

        await pumpBoard(_board(mode: 'view_only', canEdit: false, structure: false, create: false, all: false));
        expect(addItem, findsNothing);
        expect(find.text(_en.permBannerViewOnly(_en.term.board.one, _en.term.board.oneCap)), findsOneWidget);

        await pumpBoard(_board(mode: 'edit_assigned_rows', structure: false, create: false, all: false, teamIds: ['t1']));
        expect(addItem, findsNothing);
        expect(find.text(_en.permBannerAssigned), findsOneWidget);
        if (!grid) return;
        // An unassigned row's cell does not open an editor; the team's row does.
        await tester.ensureVisible(find.byKey(const ValueKey('grid-cell:i2:c_text')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('grid-cell:i2:c_text')));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNothing);
        await tester.ensureVisible(find.byKey(const ValueKey('grid-cell:i1:c_text')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('grid-cell:i1:c_text')));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
      });

      testWidgets('column permissions restrict editing to a team', (tester) async {
        final repo = _FakeRepo();
        final board = _board(canManage: true);
        await _pump(tester, size, ColumnPermissionsSheet(board: board, column: board.columns[1]),
            overrides: [boardRepositoryProvider.overrideWithValue(repo)]);
        await tester.pumpAndSettle();

        final editSection = find.byKey(const ValueKey('perm-edit'));
        await tester.tap(find.descendant(of: editSection, matching: find.text(_en.permOnlySelected)));
        await tester.pumpAndSettle();
        // Saving an empty restriction is refused locally.
        await tester.tap(find.byKey(const ValueKey('perm-column-save')));
        await tester.pump();
        expect(find.text(_en.permPickSomeone), findsOneWidget);

        await tester.tap(find.descendant(of: editSection, matching: find.text('Platform')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('perm-column-save')));
        await tester.pump();
        expect(repo.calls, ['columnPermissions:c_text']);
        expect(repo.lastPermissions, {
          'edit': {'userIds': <String>[], 'teamIds': ['t2']},
          'view': null,
        });
        await tester.pump(const Duration(seconds: 4));
      });

      // ------------------------------------------------- members and teams
      testWidgets('board members sheet lists teams and adds one with a role', (tester) async {
        final repo = _FakeRepo();
        await _pump(
          tester,
          size,
          Consumer(builder: (context, ref, _) => TextButton(
                onPressed: () => showBoardMembersSheet(context, ref, boardId: 'b1'),
                child: const Text('open'),
              )),
          overrides: [boardRepositoryProvider.overrideWithValue(repo)],
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(find.text('Design'), findsOneWidget);
        expect(find.textContaining(_en.boardTeamsYours), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('board-add-team')));
        await tester.pumpAndSettle();
        // Teams already on the board are not offered again.
        expect(find.byKey(const ValueKey('add-team-t1')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('add-team-t2')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('team-role-viewer')));
        await tester.pumpAndSettle();
        expect(repo.calls, ['addTeam:t2:viewer']);
        expect(find.byKey(const ValueKey('board-team-t2')), findsOneWidget);
      });

      // ------------------------------------------------------ people cells
      testWidgets('people editor assigns teams and keeps them', (tester) async {
        peopleTeamsLoader = () async => const [(id: 't1', name: 'Design', color: 'pink'), (id: 't2', name: 'Platform', color: null)];
        addTearDown(() => peopleTeamsLoader = null);
        const column = BoardColumn(id: 'c_people', type: 'people', title: 'Owner', settings: {}, position: 0);
        const item = BoardItem(id: 'i1', name: 'Mine', position: 0, updatesCount: 0, values: {
          'c_people': {'userIds': ['u1'], 'teamIds': ['t1']},
        });
        CellEditResult? result;
        await _pump(
          tester,
          size,
          Builder(builder: (context) => TextButton(
                onPressed: () async => result = await editCell(context: context, column: column, item: item, members: _members),
                child: const Text('edit'),
              )),
        );
        await tester.tap(find.text('edit'));
        await tester.pumpAndSettle();
        expect(find.text('Design'), findsOneWidget);
        expect(find.text('Ada Lovelace'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('people-team-t2')));
        await tester.pump();
        await tester.tap(find.text(_en.commonDone));
        await tester.pumpAndSettle();
        expect(result?.changed, isTrue);
        expect(result?.value, {
          'userIds': ['u1'],
          'teamIds': ['t1', 't2'],
        });

        // The chip shows the assigned teams next to the people.
        await _pump(
          tester,
          size,
          Builder(builder: (context) => cellChip(context, column, item, _members)!),
        );
        expect(find.byKey(const ValueKey('people-chip-team-t1')), findsOneWidget);
      });
    });
  }
}
