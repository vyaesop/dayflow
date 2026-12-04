import 'dart:math';

import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/offline/connectivity_monitor.dart';
import 'package:dayflow/core/offline/offline_db.dart';
import 'package:dayflow/core/offline/offline_scope.dart';
import 'package:dayflow/core/offline/offline_session.dart';
import 'package:dayflow/core/offline/outbox.dart';
import 'package:dayflow/core/offline/response_cache.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers queued writes from a script: a map is a 2xx body, an
/// [ApiException] is thrown.
class FakeTransport implements OutboxTransport {
  final sent = <OutboxEntry>[];
  final script = <Object>[];

  @override
  Future<Map<String, dynamic>> send(OutboxEntry entry) async {
    sent.add(entry);
    final next = script.isEmpty ? <String, dynamic>{} : script.removeAt(0);
    if (next is ApiException) throw next;
    return next as Map<String, dynamic>;
  }
}

const offlineError = ApiException("Can't reach Dayflow.", network: true);
ApiException rejected(int status, String code, [String message = 'Rejected']) =>
    ApiException(message, statusCode: status, data: {'code': code, 'message': message});

Map<String, dynamic> session(String accountId, String userId) => {
      'user': {'id': userId, 'email': '$userId@example.test', 'fullName': 'Field Worker'},
      'account': {'id': accountId, 'name': 'Planning', 'slug': 'planning', 'role': 'member'},
      'accounts': const [],
    };

void main() {
  late FakeTransport transport;
  late Outbox outbox;
  late DateTime now;
  final link = ConnectivityMonitor.instance;

  setUp(() async {
    await OfflineDb.instance.useMemory();
    ResponseCache.instance.resetForTest();
    link.resetForTest(online: false);
    transport = FakeTransport();
    now = DateTime(2026, 12, 4, 9);
    outbox = Outbox(transport: transport, clock: () => now);
    await outbox.load('acc-1:user-1');
  });

  tearDown(() {
    outbox.resetForTest();
    link.resetForTest();
  });

  Future<Map<String, dynamic>?> cell(String itemId, String value, {int? expectedVersion}) => outbox.submit(
        kind: OutboxKind.cell,
        method: 'PUT',
        path: '/items/$itemId/columns/col-1',
        body: {'value': {'text': value}, 'expectedVersion': ?expectedVersion},
        itemId: itemId,
      );

  Future<void> goOnline() async {
    link.online.value = true;
    await outbox.flush();
  }

  group('outbox', () {
    test('queues offline and replays in order when back online', () async {
      expect(await cell('i1', 'a'), isNull);
      expect(await cell('i2', 'b'), isNull);
      expect(await cell('i1', 'c'), isNull);
      expect(outbox.pendingCount, 3);
      expect(outbox.pendingItemIds, {'i1', 'i2'});
      expect(transport.sent, isEmpty);

      await goOnline();
      expect(transport.sent.map((e) => e.body!['value']['text']), ['a', 'b', 'c']);
      expect(transport.sent.map((e) => e.key).toSet(), hasLength(3));
      expect(outbox.isEmpty, isTrue);
    });

    test('persists the queue and resumes it after a restart', () async {
      await cell('i1', 'a');
      final restarted = Outbox(transport: transport, clock: () => now);
      await restarted.load('acc-1:user-1');
      expect(restarted.entries.single.body!['value'], {'text': 'a'});
      link.online.value = true;
      await restarted.flush();
      expect(transport.sent, hasLength(1));
      restarted.resetForTest();
    });

    test('reuses the idempotency key when a send never got an answer', () async {
      await cell('i1', 'a');
      transport.script.add(offlineError);
      await goOnline();
      expect(outbox.pendingCount, 1);
      expect(outbox.entries.single.nextAttemptAt, isNotNull);

      now = now.add(const Duration(minutes: 10));
      await outbox.flush();
      expect(transport.sent, hasLength(2));
      expect(transport.sent[0].key, transport.sent[1].key);
      expect(outbox.isEmpty, isTrue);
    });

    test('retries server errors with backoff, then marks the write failed', () async {
      await cell('i1', 'a');
      link.online.value = true;
      for (var i = 0; i < Outbox.maxTransientAttempts; i++) {
        transport.script.add(rejected(503, 'unavailable'));
        now = now.add(const Duration(hours: 1));
        await outbox.flush();
      }
      expect(outbox.failedCount, 1);
      expect(outbox.entries.single.errorCode, 'server_unavailable');
      expect(Outbox.backoffDelay(1, _FixedRandom()).inMilliseconds, 2000);
      expect(Outbox.backoffDelay(30, _FixedRandom()).inMinutes, 5);
    });

    test('a 409 stale_version fails with the reason, later writes continue, retry overwrites', () async {
      await cell('i1', 'mine', expectedVersion: 4);
      await cell('i2', 'other');
      transport.script.addAll([rejected(409, 'stale_version', 'Someone else changed this item'), <String, dynamic>{}]);
      await goOnline();

      expect(transport.sent, hasLength(2));
      final failed = outbox.entries.single;
      expect(failed.isFailed, isTrue);
      expect(failed.error, 'Someone else changed this item');
      expect(failed.errorCode, 'stale_version');
      expect(outbox.failedItemIds, {'i1'});

      final firstKey = failed.key;
      await outbox.retry(failed.id!);
      final overwrite = transport.sent.last;
      expect(overwrite.body!.containsKey('expectedVersion'), isFalse);
      expect(overwrite.key, isNot(firstKey));
      expect(outbox.isEmpty, isTrue);
    });

    test('workflow / permission rejections fail; discard drops the write', () async {
      await cell('i1', 'Done');
      transport.script.add(rejected(400, 'workflow_transition_denied', 'Done is not allowed from Draft'));
      await goOnline();
      final failed = outbox.entries.single;
      expect(failed.error, 'Done is not allowed from Draft');

      final events = <OutboxEvent>[];
      final sub = outbox.events.listen(events.add);
      await outbox.discard(failed.id!);
      await Future<void>.delayed(Duration.zero);
      expect(outbox.isEmpty, isTrue);
      expect(events.single.type, OutboxEventType.discarded);
      await sub.cancel();
    });

    test('rewrites local ids after a create syncs and carries versions forward', () async {
      final temp = Outbox.newTempId();
      await outbox.submit(
        kind: OutboxKind.itemCreate,
        method: 'POST',
        path: '/boards/b1/items',
        body: {'groupId': 'g1', 'name': 'Site visit'},
        boardId: 'b1',
        itemId: temp,
        tempId: temp,
      );
      await cell(temp, 'a');
      await cell('i9', 'x', expectedVersion: 3);
      await cell('i9', 'y', expectedVersion: 3);
      transport.script.addAll([
        {'id': 'real-1', 'version': 1},
        {'value': {'text': 'a'}, 'version': 2},
        {'value': {'text': 'x'}, 'version': 4},
        {'value': {'text': 'y'}, 'version': 5},
      ]);
      await goOnline();

      expect(transport.sent[1].path, '/items/real-1/columns/col-1');
      expect(transport.sent[1].itemId, 'real-1');
      expect(outbox.resolveId(temp), 'real-1');
      // The second edit of i9 is based on the version the first one produced.
      expect(transport.sent[3].body!['expectedVersion'], 4);
    });

    test('writes that depend on a failed create fail with it', () async {
      final temp = Outbox.newTempId();
      await outbox.submit(kind: OutboxKind.itemCreate, method: 'POST', path: '/boards/b1/items', body: {'groupId': 'g1', 'name': 'X'}, tempId: temp, itemId: temp);
      await cell(temp, 'a');
      transport.script.add(rejected(403, 'forbidden', 'Viewers cannot add items'));
      await goOnline();
      expect(outbox.failedCount, 2);
      expect(outbox.entries.last.errorCode, 'dependency_failed');
      expect(transport.sent, hasLength(1));
    });

    test('online with an empty queue sends at once; a rejection is thrown, not queued', () async {
      link.online.value = true;
      transport.script.add({'value': {'text': 'a'}, 'version': 2});
      expect(await cell('i1', 'a'), {'value': {'text': 'a'}, 'version': 2});
      transport.script.add(rejected(422, 'invalid', 'Bad value'));
      await expectLater(cell('i1', 'b'), throwsA(isA<ApiException>()));
      expect(outbox.isEmpty, isTrue);
    });

    test('large files are not queued offline', () async {
      await expectLater(
        outbox.submit(
          kind: OutboxKind.upload,
          method: 'POST',
          path: '/files',
          upload: OutboxUpload(filename: 'big.jpg', bytes: List.filled(Outbox.maxUploadBytes + 1, 0)),
        ),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'offline_upload_too_large')),
      );
    });
  });

  group('device data per tenant', () {
    test('switching accounts drops the other account\'s cache and hides its queue', () async {
      final cache = ResponseCache.instance;
      Outbox.instance.transport ??= transport;
      await OfflineSession.instance.begin(session('acc-a', 'u1'));
      final scopeA = OfflineScope.current!;
      await cache.write(scopeA, '/home/overview', {'boards': ['A secret']});
      await Outbox.instance.submit(kind: OutboxKind.cell, method: 'PUT', path: '/items/x/columns/y', body: {'value': null});
      expect(Outbox.instance.pendingCount, 1);

      await OfflineSession.instance.begin(session('acc-b', 'u1'));
      final scopeB = OfflineScope.current!;
      expect(scopeB, isNot(scopeA));
      expect(await cache.read(scopeA, '/home/overview'), isNull);
      expect(await cache.count(scopeA), 0);
      expect(Outbox.instance.entries, isEmpty);

      // Back in A: its queued write is still there; its cache is not.
      await OfflineSession.instance.begin(session('acc-a', 'u1'));
      expect(Outbox.instance.pendingCount, 1);
      expect(await cache.count(scopeA), 0);

      await OfflineSession.instance.wipe();
      expect(OfflineScope.current, isNull);
      expect(Outbox.instance.entries, isEmpty);
      expect(await OfflineSession.instance.lastSession(), isNull);
      Outbox.instance.resetForTest();
    });

    test('keeps the last session for an offline start until logout', () async {
      Outbox.instance.transport ??= transport;
      await OfflineSession.instance.begin(session('acc-a', 'u1'));
      final last = await OfflineSession.instance.lastSession();
      expect((last!['account'] as Map)['id'], 'acc-a');
      expect(last.containsKey('accessToken'), isFalse);
      Outbox.instance.resetForTest();
    });

    test('the cache is capped, evicting least recently used entries', () async {
      final cache = ResponseCache(maxBytes: 2000, maxEntryBytes: 1500);
      for (var i = 0; i < 6; i++) {
        await cache.write('s', '/boards/$i', {'pad': 'x' * 400});
      }
      expect(await cache.totalBytes(), lessThanOrEqualTo(2000));
      expect(await cache.read('s', '/boards/0'), isNull);
      expect(await cache.read('s', '/boards/5'), isNotNull);
      await cache.write('s', '/boards/huge', {'pad': 'x' * 2000});
      expect(await cache.read('s', '/boards/huge'), isNull);
    });

    test('only screens a field worker opens are cached', () {
      expect(isCacheablePath('/boards/abc'), isTrue);
      expect(isCacheablePath('/boards/abc/items/query'), isTrue);
      expect(isCacheablePath('/items/abc'), isTrue);
      expect(isCacheablePath('/search/full'), isFalse);
      expect(isCacheablePath('/admin/account/deletion'), isFalse);
      expect(cacheRequestKey('/my-work', query: {'b': 1, 'a': 2}), '/my-work?a=2&b=1');
    });
  });
}

class _FixedRandom implements Random {
  @override
  double nextDouble() => 0.5;
  @override
  bool nextBool() => false;
  @override
  int nextInt(int max) => 0;
}
