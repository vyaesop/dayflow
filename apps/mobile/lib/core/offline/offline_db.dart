import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';
import 'package:sembast/sembast_memory.dart';

import 'db_factory.dart';

/// The on-device database behind the offline cache and the outbox
/// (docs/architecture/offline.md): sembast, a small pure-Dart document store —
/// a file on Android, IndexedDB on the web.
///
/// Opening is lazy and never fatal: when the platform store is unavailable
/// (private browsing without IndexedDB, a locked file) the app falls back to
/// an in-memory database for the session, which still gives the outbox and
/// the cache their semantics while the app runs.
class OfflineDb {
  OfflineDb._();
  static final instance = OfflineDb._();

  static const fileName = 'dayflow_offline.db';

  /// Cached GET responses: key `<scope>|<request>`.
  static final cache = stringMapStoreFactory.store('cache');

  /// Queued writes, in insertion order (int keys only grow).
  static final outbox = intMapStoreFactory.store('outbox');

  /// Small values: the last session (for offline cold starts), last sync time.
  static final meta = stringMapStoreFactory.store('meta');

  Future<Database>? _opening;
  Future<Database> Function()? _override;

  /// The database, opened on first use.
  Future<Database> get db => _opening ??= _open();

  Future<Database> _open() async {
    final override = _override;
    if (override != null) return override();
    try {
      return await openPlatformDatabase(fileName);
    } catch (e) {
      debugPrint('Offline store unavailable ($e); using memory for this session');
      return databaseFactoryMemory.openDatabase('$fileName.${DateTime.now().microsecondsSinceEpoch}');
    }
  }

  /// Tests: a fresh in-memory database.
  @visibleForTesting
  Future<void> useMemory() async {
    final previous = _opening;
    _opening = null;
    if (previous != null) await (await previous).close();
    final name = 'test-${DateTime.now().microsecondsSinceEpoch}';
    _override = () => databaseFactoryMemory.openDatabase(name);
  }
}
