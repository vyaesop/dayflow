import 'dart:async';

import 'package:dayflow/core/push/push_controller.dart';
import 'package:dayflow/core/push/push_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

class _Messaging implements PushMessaging {
  _Messaging({this.isSupported = true, this.allow = true});
  @override
  final bool isSupported;
  final bool allow;
  final ids = StreamController<String>.broadcast();
  final asked = <bool>[];
  int unregistered = 0;

  @override
  String get platform => 'android';
  @override
  Future<bool> permitted({required bool ask}) async {
    asked.add(ask);
    return allow;
  }

  @override
  Future<void> register() async => ids.add('fid-1');
  @override
  Stream<String> get registrations => ids.stream;
  @override
  Future<void> unregister() async => unregistered++;
  @override
  Stream<Map<String, dynamic>> get taps => const Stream.empty();
  @override
  Stream<void> get arrivals => const Stream.empty();
}

class _Api implements PushApi {
  _Api({this.on = true, this.fail = false});
  final bool on;
  final bool fail;
  final calls = <String>[];

  @override
  Future<bool> enabled() async => fail ? throw Exception('offline') : on;
  @override
  Future<void> register(String token, String platform) async => calls.add('+$token/$platform');
  @override
  Future<void> unregister(String token) async => calls.add('-$token');
}

void main() {
  test('registers after permission, once per id, and removes the device on sign-out', () async {
    final (messaging, api) = (_Messaging(), _Api());
    final push = PushController(messaging, api);
    await push.start(ask: true);
    await push.start(ask: false);
    await pumpEventQueue();
    expect(messaging.asked, [true, false]);
    expect(api.calls, ['+fid-1/android']);
    await push.stop();
    expect(api.calls.last, '-fid-1');
    expect(messaging.unregistered, 1);
    // A late registration must not tie the device to the signed-out person.
    messaging.ids.add('fid-2');
    await pumpEventQueue();
    expect(api.calls, hasLength(2));
  });

  test('stays silent when unsupported, switched off, refused or offline', () async {
    for (final (messaging, api) in [
      (_Messaging(isSupported: false), _Api()),
      (_Messaging(), _Api(on: false)),
      (_Messaging(allow: false), _Api()),
      (_Messaging(), _Api(fail: true)),
    ]) {
      final push = PushController(messaging, api);
      await push.start(ask: true);
      await pumpEventQueue();
      expect(api.calls, isEmpty);
      await push.stop();
    }
  });

  test('a tap opens the item, then the board, and never an arbitrary path', () {
    const id = '7b0b8a52-6c35-4c9e-9a34-0f6f3a3f1c11';
    expect(pushRoute({'itemId': id, 'boardId': id}), '/items/$id');
    expect(pushRoute({'boardId': id}), '/boards/$id');
    expect(pushRoute({'itemId': '../admin'}), '/notifications');
  });
}
