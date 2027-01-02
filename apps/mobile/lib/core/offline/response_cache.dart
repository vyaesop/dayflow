import 'dart:async';
import 'dart:convert';

import 'package:sembast/sembast.dart';

import 'offline_db.dart';

/// A cached response and when it was fetched.
class CachedResponse {
  const CachedResponse(this.data, this.savedAt);

  /// Decoded JSON (a fresh, mutable copy on every read).
  final Object? data;
  final DateTime savedAt;
}

/// Which reads are kept for offline use: what a field worker opens — home,
/// My Work, boards (structure and loaded pages), items with their updates and
/// files, notifications, org settings, members. Searches, activity logs,
/// archives and admin screens are online-only.
final _cacheable = <RegExp>[
  RegExp(r'^/me$'),
  RegExp(r'^/account/settings$'),
  RegExp(r'^/home/overview$'),
  RegExp(r'^/workspaces$'),
  RegExp(r'^/my-work$'),
  RegExp(r'^/notifications$'),
  RegExp(r'^/members$'),
  RegExp(r'^/teams$'),
  RegExp(r'^/updates/feed$'),
  RegExp(r'^/boards/[^/]+$'),
  RegExp(r'^/boards/[^/]+/(views|members|updates|budget-summary)$'),
  RegExp(r'^/boards/[^/]+/items/query$'),
  RegExp(r'^/items/[^/]+$'),
  RegExp(r'^/items/[^/]+/files$'),
  RegExp(r'^/items/[^/]+/approvals/[^/]+$'),
];

bool isCacheablePath(String path) => _cacheable.any((r) => r.hasMatch(path));

/// The request part of a cache key: path, sorted query and (for the few
/// POST reads such as paged board queries) the body.
String cacheRequestKey(String path, {Map<String, dynamic>? query, Object? body}) {
  final buffer = StringBuffer(path);
  if (query != null && query.isNotEmpty) {
    final keys = query.keys.toList()..sort();
    buffer.write('?');
    buffer.writeAll([for (final k in keys) if (query[k] != null) '$k=${query[k]}'], '&');
  }
  if (body != null) buffer.write('#${jsonEncode(body)}');
  return buffer.toString();
}

/// Read-through cache of API responses in the on-device database, keyed by
/// tenant scope (`<accountId>:<userId>`) so one account's data is never
/// served to another. Bounded: least recently used entries are evicted once
/// the total passes [maxBytes].
class ResponseCache {
  ResponseCache({this.maxBytes = defaultMaxBytes, this.maxEntryBytes = defaultMaxEntryBytes});

  static final instance = ResponseCache();

  /// 20 MB of JSON holds hundreds of boards' first pages — far more than a
  /// field worker opens — while staying small on entry-level phones.
  static const defaultMaxBytes = 20 * 1024 * 1024;
  static const defaultMaxEntryBytes = 4 * 1024 * 1024;

  final int maxBytes;
  final int maxEntryBytes;

  int? _totalBytes;
  final _updates = StreamController<String>.broadcast();

  /// Request keys refreshed in the background (stale-while-revalidate):
  /// screens showing that data re-read it.
  Stream<String> get updates => _updates.stream;

  void announce(String requestKey) => _updates.add(requestKey);

  Future<Database> get _db => OfflineDb.instance.db;

  static String _key(String scope, String requestKey) => '$scope|$requestKey';

  Future<CachedResponse?> read(String scope, String requestKey) async {
    final db = await _db;
    final record = OfflineDb.cache.record(_key(scope, requestKey));
    final value = await record.get(db);
    if (value == null || value['scope'] != scope) return null;
    // Touch for LRU; cheap and not awaited by readers that only want data.
    unawaited(record.update(db, {'usedAt': DateTime.now().millisecondsSinceEpoch}));
    return CachedResponse(
      jsonDecode(value['body'] as String),
      DateTime.fromMillisecondsSinceEpoch(value['savedAt'] as int),
    );
  }

  Future<void> write(String scope, String requestKey, Object? data) async {
    final body = jsonEncode(data);
    final size = body.length;
    if (size > maxEntryBytes) return;
    final db = await _db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final record = OfflineDb.cache.record(_key(scope, requestKey));
    final previous = await record.get(db);
    await record.put(db, {'scope': scope, 'body': body, 'size': size, 'savedAt': now, 'usedAt': now});
    _totalBytes = (await _total()) + size - ((previous?['size'] as int?) ?? 0);
    if (_totalBytes! > maxBytes) await _evict(db);
  }

  /// Total bytes cached (all scopes).
  Future<int> totalBytes() => _total();

  Future<int> _total() async {
    final known = _totalBytes;
    if (known != null) return known;
    final db = await _db;
    var sum = 0;
    for (final r in await OfflineDb.cache.find(db)) {
      sum += (r.value['size'] as int?) ?? 0;
    }
    return _totalBytes = sum;
  }

  /// Drops least recently used entries until the cache is at 80% of its cap.
  Future<void> _evict(Database db) async {
    final records = await OfflineDb.cache.find(db, finder: Finder(sortOrders: [SortOrder('usedAt')]));
    var total = _totalBytes ?? 0;
    final target = (maxBytes * 0.8).floor();
    for (final r in records) {
      if (total <= target) break;
      await OfflineDb.cache.record(r.key).delete(db);
      total -= (r.value['size'] as int?) ?? 0;
    }
    _totalBytes = total;
  }

  /// Tenant isolation on the device: keeps only [scope]'s entries.
  Future<void> retainOnly(String scope) async {
    final db = await _db;
    await OfflineDb.cache.delete(db, finder: Finder(filter: Filter.notEquals('scope', scope)));
    _totalBytes = null;
  }

  Future<void> clear() async {
    final db = await _db;
    await OfflineDb.cache.delete(db);
    _totalBytes = 0;
  }

  /// Number of entries for [scope] (diagnostics, tests).
  Future<int> count(String scope) async =>
      OfflineDb.cache.count(await _db, filter: Filter.equals('scope', scope));

  /// Forget the in-memory size tally (tests swap databases underneath).
  void resetForTest() => _totalBytes = null;
}
