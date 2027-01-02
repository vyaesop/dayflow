import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/api/client_identity.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/realtime/realtime_client.dart';
import 'package:dayflow/features/board/board_controller.dart';
import 'package:dayflow/features/board/board_paging.dart';
import 'package:dayflow/features/board/board_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Event backbone on the client: resume bookkeeping, the version/presence
/// fields the server added, and how the board controller handles a 409.
void main() {
  group('SeqTracker', () {
    test('only moves forward and reports duplicates', () {
      final seqs = SeqTracker();
      expect(seqs['b1'], isNull);
      expect(seqs.note('b1', 4), isTrue);
      expect(seqs.note('b1', 5), isTrue);
      expect(seqs.note('b1', 5), isFalse, reason: 'replay overlap');
      expect(seqs.note('b1', 2), isFalse);
      expect(seqs['b1'], 5);
      expect(seqs.note('b1', null), isFalse);
      seqs.forget('b1');
      expect(seqs['b1'], isNull);
    });

    test('tracks boards independently', () {
      final seqs = SeqTracker()
        ..note('a', 10)
        ..note('b', 3);
      expect(seqs['a'], 10);
      expect(seqs['b'], 3);
    });
  });

  group('BoardEvent', () {
    test('reads seq and the item version from either place the server puts it', () {
      final cell = BoardEvent('cell.changed', {'boardId': 'b', 'seq': 7, 'version': 4});
      expect(cell.seq, 7);
      expect(cell.version, 4);
      final rename = BoardEvent('item.updated', {
        'boardId': 'b',
        'seq': 8,
        'patch': {'name': 'x', 'version': 5},
      });
      expect(rename.version, 5);
      expect(BoardEvent('presence', {'boardId': 'b'}).seq, isNull);
    });
  });

  group('models', () {
    test('items carry their version; boards their seq', () {
      final board = BoardDetail.fromJson({
        'id': 'b',
        'name': 'Board',
        'seq': 42,
        'groups': [
          {
            'id': 'g',
            'title': 'G',
            'color': 'blue',
            'collapsed': false,
            'items': [
              {'id': 'i', 'name': 'Item', 'position': 1, 'updatesCount': 0, 'values': <String, dynamic>{}, 'version': 3},
            ],
          },
        ],
      });
      expect(board.seq, 42);
      expect(board.findItem('i')!.version, 3);
      expect(board.findItem('i')!.copyWith(version: 4).version, 4);
      expect(BoardItem.fromJson({'id': 'old', 'name': 'Legacy'}).version, 0, reason: 'older servers send none');
    });

    test('viewers survive copyWith and parse from presence frames', () {
      const viewer = BoardViewer(userId: 'u1', fullName: 'Ada');
      final board = _board(version: 1).copyWith(viewers: [viewer]);
      expect(board.copyWith(name: 'Renamed').viewers.single.userId, 'u1');
      final parsed = BoardViewer.fromJson({'userId': 'u2', 'fullName': 'Grace', 'avatarUrl': null});
      expect(parsed.fullName, 'Grace');
    });
  });

  group('ClientIdentity', () {
    test('is stable within a run and safe to send as a header', () {
      final id = ClientIdentity.instance.id;
      expect(ClientIdentity.instance.id, id);
      expect(RegExp(r'^[A-Za-z0-9._:-]{1,100}$').hasMatch(id), isTrue);
    });
  });

  group('BoardController versioned writes', () {
    late _FakeRepository repo;
    late ProviderContainer container;

    setUp(() {
      repo = _FakeRepository();
      container = ProviderContainer(overrides: [boardRepositoryProvider.overrideWithValue(repo)]);
    });

    tearDown(() => container.dispose());

    Future<BoardController> load() async {
      container.listen(boardControllerProvider('b'), (_, _) {});
      await container.read(boardControllerProvider('b').future);
      return container.read(boardControllerProvider('b').notifier);
    }

    BoardItem item() => container.read(boardControllerProvider('b')).value!.findItem('i')!;

    test('sends the version it holds and adopts the one the server returns', () async {
      final controller = await load();
      repo.cellResult = (value: {'text': 'mine'}, version: 4);

      await controller.setCell(itemId: 'i', columnId: 'c', value: {'text': 'mine'});

      expect(repo.expectedVersions, [3]);
      expect(item().version, 4);
      expect(item().values['c'], {'text': 'mine'});
    });

    test('on 409 rolls back, shows the server copy and says so', () async {
      final controller = await load();
      repo.cellError = const ApiException(
        'Someone else changed this item — reload and try again',
        statusCode: 409,
        data: {
          'item': {
            'id': 'i',
            'name': 'Item',
            'position': 1,
            'updatesCount': 0,
            'values': {
              'c': {'text': 'theirs'},
            },
            'version': 5,
          },
        },
      );

      await expectLater(
        controller.setCell(itemId: 'i', columnId: 'c', value: {'text': 'mine'}),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', BoardController.conflictMessage)),
      );
      expect(item().version, 5);
      expect(item().values['c'], {'text': 'theirs'});
    });

    test('a 409 without an item body falls back to refetching the board', () async {
      final controller = await load();
      repo.renameError = const ApiException('conflict', statusCode: 409);
      repo.nextBoard = _board(version: 9, name: 'Server name');

      await expectLater(controller.renameItem('i', 'Mine'), throwsA(isA<ApiException>()));
      expect(item().version, 9);
      expect(item().name, 'Server name');
      expect(repo.fetches, 2);
    });

    test('other failures still roll back and rethrow untouched', () async {
      final controller = await load();
      repo.cellError = const ApiException('Invalid value', statusCode: 400);

      await expectLater(
        controller.setCell(itemId: 'i', columnId: 'c', value: {'text': 'bad'}),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Invalid value')),
      );
      expect(item().values.containsKey('c'), isFalse);
      expect(item().version, 3);
    });
  });
}

BoardDetail _board({required int version, String name = 'Item'}) => BoardDetail(
      id: 'b',
      name: 'Board',
      type: 'main',
      workspaceName: 'W',
      isFavorite: false,
      columns: const [],
      members: const [],
      seq: 10,
      groups: [
        BoardGroup(
          id: 'g',
          title: 'G',
          color: 'blue',
          collapsed: false,
          items: [BoardItem(id: 'i', name: name, position: 1, updatesCount: 0, values: const {}, version: version)],
        ),
      ],
    );

class _FakeRepository extends BoardRepository {
  _FakeRepository() : super(ApiClient.instance);

  int fetches = 0;
  BoardDetail? nextBoard;
  final expectedVersions = <int?>[];
  ({Map<String, dynamic>? value, int? version})? cellResult;
  ApiException? cellError;
  ApiException? renameError;

  @override
  Future<BoardDetail> fetch(String boardId) async {
    fetches += 1;
    return fetches == 1 ? _board(version: 3) : (nextBoard ?? _board(version: 3));
  }

  /// The controller loads through `items=auto`; a small board comes back whole.
  @override
  Future<BoardLoad> fetchAuto(String boardId, {int maxItems = pagedBoardThreshold}) async {
    final board = await fetch(boardId);
    return BoardLoad(board: board, itemsIncluded: true, itemCount: board.itemCount, groupItemCounts: const {});
  }

  @override
  Future<void> recordVisit(String boardId) async {}

  @override
  Future<({Map<String, dynamic>? value, int? version})> writeCell({
    required String itemId,
    required String columnId,
    required Map<String, dynamic>? value,
    int? expectedVersion,
  }) async {
    expectedVersions.add(expectedVersion);
    if (cellError != null) throw cellError!;
    return cellResult ?? (value: value, version: (expectedVersion ?? 0) + 1);
  }

  @override
  Future<int?> renameItem(String itemId, String name, {int? expectedVersion}) async {
    expectedVersions.add(expectedVersion);
    if (renameError != null) throw renameError!;
    return (expectedVersion ?? 0) + 1;
  }
}
