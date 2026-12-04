import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/offline/connectivity_monitor.dart';
import 'package:dayflow/core/offline/offline_db.dart';
import 'package:dayflow/core/offline/outbox.dart';
import 'package:dayflow/features/offline/sync_status.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Transport implements OutboxTransport {
  final script = <Object>[];

  @override
  Future<Map<String, dynamic>> send(OutboxEntry entry) async {
    final next = script.isEmpty ? <String, dynamic>{} : script.removeAt(0);
    if (next is ApiException) throw next;
    return next as Map<String, dynamic>;
  }
}

Widget _host(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  final link = ConnectivityMonitor.instance;
  late Outbox outbox;
  late _Transport transport;

  setUp(() {
    transport = _Transport();
    outbox = Outbox(transport: transport);
  });

  tearDown(() {
    outbox.resetForTest();
    link.resetForTest();
  });

  /// One queued cell write, made offline (no timers are left running).
  Future<void> queueOne(WidgetTester tester, {String label = 'Site A'}) => tester.runAsync(() async {
        await OfflineDb.instance.useMemory();
        link.resetForTest(online: false);
        await outbox.load('acc:user');
        await outbox.submit(
          kind: OutboxKind.cell,
          method: 'PUT',
          path: '/items/i1/columns/c1',
          body: {'value': {'label': 'done'}, 'expectedVersion': 3},
          itemId: 'i1',
          label: label,
        );
      });

  testWidgets('offline banner shows the last sync time and pending count', (tester) async {
    link.resetForTest(online: true);
    await tester.pumpWidget(_host(OfflineBanner(outbox: outbox)));
    expect(find.byKey(const ValueKey('offline-banner')), findsNothing);

    await queueOne(tester);
    link.lastSyncedAt.value = DateTime.now().copyWith(hour: 14, minute: 5);
    await tester.pump();
    expect(find.byKey(const ValueKey('offline-banner')), findsOneWidget);
    expect(find.textContaining('Offline — showing saved data, last synced 14:05'), findsOneWidget);
    expect(find.textContaining('1 change waiting to sync'), findsOneWidget);
  });

  testWidgets('pending changes sheet lists writes; a conflict offers Keep mine and Discard', (tester) async {
    await queueOne(tester);
    await tester.runAsync(() async {
      transport.script.add(const ApiException('Someone else changed this item',
          statusCode: 409, data: {'code': 'stale_version', 'message': 'Someone else changed this item'}));
      link.online.value = true;
      await outbox.flush();
    });

    await tester.pumpWidget(_host(PendingChangesSheet(outbox: outbox)));
    expect(find.text('Pending changes'), findsOneWidget);
    expect(find.textContaining('Cell edit · Site A'), findsOneWidget);
    expect(find.textContaining('Not saved: Someone else changed this item'), findsOneWidget);
    expect(find.text('Keep mine'), findsOneWidget);
    final id = outbox.entries.single.id!;

    await tester.runAsync(() async {
      await tester.tap(find.byKey(ValueKey('outbox-discard-$id')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(outbox.isEmpty, isTrue);
    expect(find.text('Everything is synced.'), findsOneWidget);
  });

  testWidgets('pending rows carry a mark; failed rows a warning', (tester) async {
    await queueOne(tester);
    await tester.pumpWidget(_host(Row(children: [PendingSyncMark(itemId: 'i1', outbox: outbox), PendingSyncMark(itemId: 'other', outbox: outbox)])));
    expect(find.byKey(const ValueKey('sync-mark-pending')), findsOneWidget);
    expect(find.byKey(const ValueKey('sync-mark-failed')), findsNothing);
  });
}
