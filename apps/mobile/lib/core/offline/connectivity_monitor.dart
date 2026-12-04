import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import 'offline_db.dart';

/// Whether the API is reachable, from two signals:
///
/// - **requests**: a request that fails without a response (DNS, refused,
///   timeout) flips the app offline; any response flips it back online;
/// - **the platform** (`connectivity_plus`): losing every interface flips it
///   offline at once; regaining one triggers an immediate health probe
///   rather than trusting it (captive portals, shutdowns that keep the radio
///   up).
///
/// While offline a cheap probe (`GET /healthz`) runs with backoff, 5 s → 60 s.
class ConnectivityMonitor {
  ConnectivityMonitor._();
  static final instance = ConnectivityMonitor._();

  /// True while the API is believed reachable.
  final ValueNotifier<bool> online = ValueNotifier(true);

  /// When a request last reached the API (persisted, shown in the offline banner).
  final ValueNotifier<DateTime?> lastSyncedAt = ValueNotifier(null);

  /// Called after the link comes back (outbox flush, realtime reconnect).
  final _onReconnect = <VoidCallback>[];

  StreamSubscription<List<ConnectivityResult>>? _platform;
  Timer? _probe;
  int _probeAttempt = 0;
  DateTime? _lastPersisted;
  String? _healthUrl;
  bool _started = false;

  void addReconnectListener(VoidCallback listener) => _onReconnect.add(listener);

  /// Starts platform monitoring; [healthUrl] is probed while offline.
  Future<void> start({required String healthUrl}) async {
    if (_started) return;
    _started = true;
    _healthUrl = healthUrl;
    await _restoreLastSynced();
    try {
      final connectivity = Connectivity();
      _platform = connectivity.onConnectivityChanged.listen(_onPlatform);
      _onPlatform(await connectivity.checkConnectivity());
    } catch (e) {
      // No plugin (tests, unsupported platform): requests alone decide.
      debugPrint('Connectivity signal unavailable: $e');
    }
  }

  void _onPlatform(List<ConnectivityResult> results) {
    final none = results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (none) {
      _setOnline(false);
    } else if (!online.value) {
      _probeAttempt = 0;
      _scheduleProbe(Duration.zero);
    }
  }

  /// A request got an answer from the API (any status).
  void reportReachable() {
    final now = DateTime.now();
    lastSyncedAt.value = now;
    _setOnline(true);
    final last = _lastPersisted;
    if (last == null || now.difference(last) > const Duration(seconds: 30)) {
      _lastPersisted = now;
      unawaited(_persistLastSynced(now));
    }
  }

  /// A request failed without reaching the API.
  void reportUnreachable() => _setOnline(false);

  void _setOnline(bool value) {
    if (online.value == value) {
      if (!value) _scheduleProbe(null);
      return;
    }
    online.value = value;
    if (value) {
      _probe?.cancel();
      _probe = null;
      _probeAttempt = 0;
      for (final listener in List.of(_onReconnect)) {
        try {
          listener();
        } catch (e) {
          debugPrint('Reconnect listener failed: $e');
        }
      }
    } else {
      _scheduleProbe(null);
    }
  }

  void _scheduleProbe(Duration? delay) {
    if (_healthUrl == null) return;
    if (_probe != null && delay == null) return;
    _probe?.cancel();
    final wait = delay ?? Duration(seconds: min(60, 5 * pow(2, _probeAttempt).toInt()));
    _probe = Timer(wait, _runProbe);
  }

  Future<void> _runProbe() async {
    _probe = null;
    final url = _healthUrl;
    if (url == null || online.value) return;
    _probeAttempt++;
    try {
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 8)))
          .get<dynamic>(url);
      reportReachable();
    } on DioException catch (e) {
      if (e.response != null) {
        reportReachable(); // the API answered (even 503 means the network works)
      } else {
        _scheduleProbe(null);
      }
    } catch (_) {
      _scheduleProbe(null);
    }
  }

  /// Asks for an immediate probe (pull-to-refresh, "Sync now").
  void checkNow() {
    if (!online.value) {
      _probeAttempt = 0;
      _scheduleProbe(Duration.zero);
    }
  }

  Future<void> _persistLastSynced(DateTime at) async {
    try {
      await OfflineDb.meta.record('lastSyncedAt').put(await OfflineDb.instance.db, {'at': at.millisecondsSinceEpoch});
    } catch (_) {}
  }

  Future<void> _restoreLastSynced() async {
    try {
      final value = await OfflineDb.meta.record('lastSyncedAt').get(await OfflineDb.instance.db);
      final at = value?['at'];
      if (at is int && lastSyncedAt.value == null) lastSyncedAt.value = DateTime.fromMillisecondsSinceEpoch(at);
    } catch (_) {}
  }

  /// Tests: back to a clean, online state.
  @visibleForTesting
  void resetForTest({bool online = true}) {
    _probe?.cancel();
    _probe = null;
    _probeAttempt = 0;
    _onReconnect.clear();
    this.online.value = online;
    lastSyncedAt.value = null;
  }

  @visibleForTesting
  void stop() {
    _platform?.cancel();
    _probe?.cancel();
    _started = false;
  }
}
