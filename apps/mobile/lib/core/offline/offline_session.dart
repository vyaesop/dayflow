import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import 'offline_db.dart';
import 'offline_scope.dart';
import 'outbox.dart';
import 'response_cache.dart';

/// Ties on-device data to the signed-in session (tenant isolation on the
/// device, docs/architecture/offline.md):
///
/// - [begin] (sign-in, session restore, account switch) sets the scope,
///   **drops every cached response of any other scope**, and loads that
///   scope's queued writes. Queued writes of another account stay dormant
///   (never shown or sent) until the user switches back, so field work is not
///   lost by switching accounts.
/// - [wipe] (logout) deletes everything: cache, queued writes, the saved
///   session and the last-sync time.
/// - The session profile (`/me` shape, no tokens) is kept so the app can open
///   signed in without a connection ([lastSession]).
class OfflineSession {
  OfflineSession._();
  static final instance = OfflineSession._();

  Future<void> begin(Map<String, dynamic> sessionJson) async {
    final user = sessionJson['user'] as Map<String, dynamic>?;
    final account = sessionJson['account'] as Map<String, dynamic>?;
    final userId = user?['id'] as String?;
    final accountId = account?['id'] as String?;
    if (userId == null || accountId == null) return;
    final scope = OfflineScope.of(accountId, userId);
    OfflineScope.current = scope;
    try {
      await ResponseCache.instance.retainOnly(scope);
      final db = await OfflineDb.instance.db;
      await OfflineDb.meta.record('session').put(db, {
        'scope': scope,
        'me': jsonEncode({'user': user, 'account': account, 'accounts': sessionJson['accounts'] ?? const []}),
      });
    } catch (e) {
      debugPrint('Offline session not saved: $e');
    }
    await Outbox.instance.load(scope);
  }

  /// The last session's profile, for opening the app without a connection.
  Future<Map<String, dynamic>?> lastSession() async {
    try {
      final value = await OfflineDb.meta.record('session').get(await OfflineDb.instance.db);
      final me = value?['me'];
      return me is String ? jsonDecode(me) as Map<String, dynamic> : null;
    } catch (_) {
      return null;
    }
  }

  /// Resumes [sessionJson]'s scope without a server round trip.
  Future<void> resume(Map<String, dynamic> sessionJson) => begin(sessionJson);

  Future<void> wipe() async {
    OfflineScope.current = null;
    await Outbox.instance.clearAll();
    try {
      final db = await OfflineDb.instance.db;
      await ResponseCache.instance.clear();
      await OfflineDb.meta.delete(db);
    } catch (e) {
      debugPrint('Offline data not wiped: $e');
    }
  }
}
