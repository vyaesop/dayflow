import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'push_messaging.dart';

/// The server side of push (`/notifications/push`, `/notifications/devices`).
class PushApi {
  const PushApi();

  ApiClient get _api => ApiClient.instance;

  Future<bool> enabled() async => (await _api.get('/notifications/push'))['enabled'] as bool? ?? false;
  Future<void> register(String token, String platform) =>
      _api.post('/notifications/devices', body: {'token': token, 'platform': platform});
  Future<void> unregister(String token) => _api.post('/notifications/devices/remove', body: {'token': token});
}

final pushMessagingProvider = Provider<PushMessaging>((ref) => FirebasePushMessaging());
final pushApiProvider = Provider<PushApi>((ref) => const PushApi());

final pushControllerProvider = Provider<PushController>((ref) {
  final controller = PushController(ref.watch(pushMessagingProvider), ref.watch(pushApiProvider));
  ref.onDispose(controller.dispose);
  return controller;
});

/// Keeps this device registered for push while someone is signed in.
///
/// Every step is best effort: push failing must never get in the way of
/// signing in, working or signing out.
class PushController {
  PushController(this._messaging, this._api);

  final PushMessaging _messaging;
  final PushApi _api;

  final _taps = StreamController<Map<String, dynamic>>.broadcast();
  final _arrivals = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<void>>[];
  String? _registered;
  bool _active = false;

  /// Data of tapped notifications.
  Stream<Map<String, dynamic>> get taps => _taps.stream;

  /// A notification arrived while the app was in front.
  Stream<void> get arrivals => _arrivals.stream;

  /// Registers the device. With [ask] the system prompt may appear; without
  /// it, only a permission granted earlier is used.
  Future<void> start({required bool ask}) async {
    if (!_messaging.isSupported) return;
    _active = true;
    await _quietly(() async {
      if (!await _api.enabled()) return;
      if (!_active) return;
      if (_subscriptions.isEmpty) {
        _subscriptions
          ..add(_messaging.taps.listen(_taps.add, onError: _ignore))
          ..add(_messaging.arrivals.listen(_arrivals.add, onError: _ignore))
          ..add(_messaging.registrations.listen((id) => unawaited(_quietly(() => _register(id))), onError: _ignore));
      }
      if (await _messaging.permitted(ask: ask) && _active) await _messaging.register();
    });
  }

  Future<void> _register(String id) async {
    // Signed out while the registration was on its way.
    if (!_active || id == _registered) return;
    await _api.register(id, _messaging.platform);
    _registered = id;
  }

  /// Call before the session ends: removing the device needs it.
  Future<void> stop() async {
    if (!_active) return;
    _active = false;
    final id = _registered;
    _registered = null;
    if (id != null) await _quietly(() => _api.unregister(id).timeout(const Duration(seconds: 5)));
    // Offline, the server still knows this device; dropping the registration
    // here stops deliveries to whoever uses the device next.
    await _quietly(() => _messaging.unregister().timeout(const Duration(seconds: 5)));
  }

  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _taps.close();
    _arrivals.close();
  }

  static void _ignore(Object error) => debugPrint('Push: $error');

  static Future<void> _quietly(Future<void> Function() step) async {
    try {
      await step();
    } catch (e) {
      _ignore(e);
    }
  }
}

/// Where a tapped notification leads.
String pushRoute(Map<String, dynamic> data) {
  bool id(Object? v) => v is String && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(v);
  if (id(data['itemId'])) return '/items/${data['itemId']}';
  if (id(data['boardId'])) return '/boards/${data['boardId']}';
  return '/notifications';
}
