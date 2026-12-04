import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';

import '../api/api_exception.dart';
import 'connectivity_monitor.dart';
import 'offline_db.dart';

/// What a queued write does — drives its label and how the UI reconciles it.
enum OutboxKind { cell, itemCreate, itemRename, itemMove, update, approval, upload, other }

enum OutboxStatus { pending, sending, failed }

/// Thrown by repository writes whose callers cannot represent "not sent yet"
/// in their return value: the write was queued and will sync later.
class QueuedOfflineException implements Exception {
  const QueuedOfflineException({this.tempId});

  /// The local id of what the queued write creates, if anything.
  final String? tempId;

  @override
  String toString() => 'Saved on this device; it will sync when the connection is back.';
}

/// The subject shown next to queued writes made inside [fn] (an item name, a
/// file name), without threading it through every repository signature.
Future<T> withOutboxLabel<T>(String label, Future<T> Function() fn) =>
    runZoned(fn, zoneValues: {#dayflowOutboxLabel: label});

String _zoneLabel() => Zone.current[#dayflowOutboxLabel] as String? ?? '';

/// A file queued with its bytes (uploads up to [Outbox.maxUploadBytes]).
class OutboxUpload {
  const OutboxUpload({required this.filename, required this.bytes, this.fields = const {}});

  final String filename;
  final List<int> bytes;
  final Map<String, String> fields;
}

/// One queued write. Persisted as JSON in the outbox store; [id] is the
/// store's auto-increment key, so ascending ids are the order the user made
/// the changes in.
class OutboxEntry {
  const OutboxEntry({
    this.id,
    required this.scope,
    required this.key,
    required this.kind,
    required this.method,
    required this.path,
    this.body,
    this.upload,
    this.boardId,
    this.itemId,
    this.tempId,
    this.label = '',
    required this.createdAt,
    this.attempts = 0,
    this.status = OutboxStatus.pending,
    this.error,
    this.errorCode,
    this.errorStatus,
    this.nextAttemptAt,
  });

  final int? id;

  /// Tenant scope (`<accountId>:<userId>`) the write belongs to.
  final String scope;

  /// The `Idempotency-Key`: the same for every attempt of the same request,
  /// so a write the server committed before the link dropped is not repeated.
  final String key;
  final OutboxKind kind;
  final String method;
  final String path;
  final Map<String, dynamic>? body;
  final OutboxUpload? upload;
  final String? boardId;
  final String? itemId;

  /// The local id this write creates (`tmp-…`), replaced everywhere by the
  /// server's id once it succeeds.
  final String? tempId;

  /// What the user did, for the Pending changes sheet.
  final String label;
  final DateTime createdAt;
  final int attempts;
  final OutboxStatus status;

  /// The server's reason when [status] is failed.
  final String? error;
  final String? errorCode;
  final int? errorStatus;
  final DateTime? nextAttemptAt;

  bool get isFailed => status == OutboxStatus.failed;

  /// The item version the write was based on (cell writes and renames).
  int? get expectedVersion => (body?['expectedVersion'] as num?)?.toInt();

  OutboxEntry copyWith({
    int? id,
    String? key,
    String? path,
    Map<String, dynamic>? Function()? body,
    OutboxUpload? upload,
    String? Function()? itemId,
    int? attempts,
    OutboxStatus? status,
    String? Function()? error,
    String? Function()? errorCode,
    int? Function()? errorStatus,
    DateTime? Function()? nextAttemptAt,
  }) =>
      OutboxEntry(
        id: id ?? this.id,
        scope: scope,
        key: key ?? this.key,
        kind: kind,
        method: method,
        path: path ?? this.path,
        body: body != null ? body() : this.body,
        upload: upload ?? this.upload,
        boardId: boardId,
        itemId: itemId != null ? itemId() : this.itemId,
        tempId: tempId,
        label: label,
        createdAt: createdAt,
        attempts: attempts ?? this.attempts,
        status: status ?? this.status,
        error: error != null ? error() : this.error,
        errorCode: errorCode != null ? errorCode() : this.errorCode,
        errorStatus: errorStatus != null ? errorStatus() : this.errorStatus,
        nextAttemptAt: nextAttemptAt != null ? nextAttemptAt() : this.nextAttemptAt,
      );

  Map<String, Object?> toJson() => {
        'scope': scope,
        'key': key,
        'kind': kind.name,
        'method': method,
        'path': path,
        'body': body == null ? null : jsonEncode(body),
        if (upload != null)
          'upload': {
            'filename': upload!.filename,
            'bytes': base64Encode(upload!.bytes),
            'fields': upload!.fields,
          },
        'boardId': boardId,
        'itemId': itemId,
        'tempId': tempId,
        'label': label,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'attempts': attempts,
        'status': status.name,
        'error': error,
        'errorCode': errorCode,
        'errorStatus': errorStatus,
        'nextAttemptAt': nextAttemptAt?.millisecondsSinceEpoch,
      };

  factory OutboxEntry.fromJson(int id, Map<String, Object?> json) {
    final upload = json['upload'] as Map<String, Object?>?;
    final body = json['body'] as String?;
    return OutboxEntry(
      id: id,
      scope: json['scope'] as String,
      key: json['key'] as String,
      kind: OutboxKind.values.asNameMap()[json['kind']] ?? OutboxKind.other,
      method: json['method'] as String,
      path: json['path'] as String,
      body: body == null ? null : jsonDecode(body) as Map<String, dynamic>,
      upload: upload == null
          ? null
          : OutboxUpload(
              filename: upload['filename'] as String,
              bytes: base64Decode(upload['bytes'] as String),
              fields: {for (final e in (upload['fields'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'},
            ),
      boardId: json['boardId'] as String?,
      itemId: json['itemId'] as String?,
      tempId: json['tempId'] as String?,
      label: json['label'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
      attempts: json['attempts'] as int? ?? 0,
      status: OutboxStatus.values.asNameMap()[json['status']] ?? OutboxStatus.pending,
      error: json['error'] as String?,
      errorCode: json['errorCode'] as String?,
      errorStatus: json['errorStatus'] as int?,
      nextAttemptAt: json['nextAttemptAt'] == null ? null : DateTime.fromMillisecondsSinceEpoch(json['nextAttemptAt'] as int),
    );
  }
}

/// Sends one queued write (with its `Idempotency-Key`). Throws
/// [ApiException]; `isNetworkError` means the server was not reached.
abstract class OutboxTransport {
  Future<Map<String, dynamic>> send(OutboxEntry entry);
}

enum OutboxEventType { synced, failed, discarded }

class OutboxEvent {
  const OutboxEvent(this.type, this.entry, {this.response, this.realId});

  final OutboxEventType type;
  final OutboxEntry entry;
  final Map<String, dynamic>? response;

  /// For a synced create: the server id that replaced `entry.tempId`.
  final String? realId;
}

/// The queue of writes made while offline (or while earlier writes are still
/// queued), replayed in order when the API is reachable again.
///
/// - **Write-ahead**: every write is persisted before it is sent, so a write
///   survives the app being killed mid-request; its idempotency key makes the
///   resend safe.
/// - **Order**: strictly first-in first-out. While anything is queued, new
///   writes queue behind it instead of overtaking.
/// - **Retries**: network failures and 5xx/408/429 back off exponentially
///   (2 s doubling to 5 min, ±20% jitter); a write that still fails after
///   [maxTransientAttempts] server errors is marked failed.
/// - **Rejections** (409 stale version, workflow, permission, approval lock,
///   validation): the write is marked failed with the server's reason and set
///   aside — later writes continue. The user retries (a stale-version retry
///   overwrites: it drops `expectedVersion`, with a new key) or discards.
/// - **Local ids**: a create carries a `tmp-…` id; when it syncs, later
///   writes that mention it are rewritten to the server's id. Writes that
///   depend on a failed create fail too.
/// - **Versions**: after a versioned write succeeds, later queued writes to
///   the same item move their `expectedVersion` to the version it returned,
///   so a burst of offline edits does not conflict with itself.
class Outbox extends ChangeNotifier {
  Outbox({OutboxTransport? transport, ConnectivityMonitor? connectivity, DateTime Function()? clock, Random? random})
      : transport = transport,
        _connectivity = connectivity ?? ConnectivityMonitor.instance,
        _clock = clock ?? DateTime.now,
        _random = random ?? Random();

  static final instance = Outbox();

  /// Largest file queued for later upload; bigger files need a connection.
  static const maxUploadBytes = 5 * 1024 * 1024;

  /// Server errors (5xx, 408, 429) tolerated before a write is marked failed.
  static const maxTransientAttempts = 8;

  OutboxTransport? transport;
  final ConnectivityMonitor _connectivity;
  final DateTime Function() _clock;
  final Random _random;

  String? _scope;
  List<OutboxEntry> _entries = const [];
  bool _flushing = false;
  Timer? _timer;
  final _idMap = <String, String>{};
  final _events = StreamController<OutboxEvent>.broadcast();

  /// The current scope's queued writes, oldest first.
  List<OutboxEntry> get entries => List.unmodifiable(_entries);
  int get pendingCount => _entries.where((e) => !e.isFailed).length;
  int get failedCount => _entries.where((e) => e.isFailed).length;
  bool get isEmpty => _entries.isEmpty;
  bool get isSyncing => _flushing;
  Stream<OutboxEvent> get events => _events.stream;

  /// Server id for a `tmp-…` id once its create has synced.
  String? resolveId(String id) => _idMap[id];

  Set<String> get pendingItemIds => {for (final e in _entries) if (!e.isFailed && e.itemId != null) e.itemId!};
  Set<String> get failedItemIds => {for (final e in _entries) if (e.isFailed && e.itemId != null) e.itemId!};

  Future<Database> get _db => OfflineDb.instance.db;

  /// Switches to [scope]'s queue (null when signed out) and starts replaying it.
  Future<void> load(String? scope) async {
    _scope = scope;
    _timer?.cancel();
    if (scope == null) {
      _entries = const [];
      notifyListeners();
      return;
    }
    final db = await _db;
    final records = await OfflineDb.outbox.find(
      db,
      finder: Finder(filter: Filter.equals('scope', scope), sortOrders: [SortOrder(Field.key)]),
    );
    _entries = [
      for (final r in records)
        // Killed mid-send: resend (the idempotency key makes that safe).
        OutboxEntry.fromJson(r.key, r.value).let((e) => e.status == OutboxStatus.sending ? e.copyWith(status: OutboxStatus.pending) : e),
    ];
    notifyListeners();
    unawaited(flush());
  }

  /// Logout: forgets every queued write of every scope.
  Future<void> clearAll() async {
    _timer?.cancel();
    _entries = const [];
    _scope = null;
    _idMap.clear();
    await OfflineDb.outbox.delete(await _db);
    notifyListeners();
  }

  /// Queues or sends a write. Returns the server's response when it was sent
  /// right away, or null when it was queued (the caller keeps its optimistic
  /// state). A rejection of a write sent right away is thrown, as before
  /// offline support, so the caller can roll back on the spot.
  Future<Map<String, dynamic>?> submit({
    required OutboxKind kind,
    required String method,
    required String path,
    Map<String, dynamic>? body,
    OutboxUpload? upload,
    String? boardId,
    String? itemId,
    String? tempId,
    String? label,
  }) async {
    final scope = _scope;
    label ??= _zoneLabel();
    final entry = OutboxEntry(
      scope: scope ?? '',
      key: newIdempotencyKey(),
      kind: kind,
      method: method,
      path: _rewrite(path),
      body: body == null ? null : _rewriteJson(body),
      upload: upload,
      boardId: boardId,
      itemId: itemId == null ? null : (_idMap[itemId] ?? itemId),
      tempId: tempId,
      label: label,
      createdAt: _clock(),
    );
    final transport = this.transport;
    if (transport == null) throw StateError('Outbox has no transport');
    final tooLarge = upload != null && upload.bytes.length > maxUploadBytes;
    // Signed out, or a file too large to keep: no queueing, just send.
    if (scope == null || tooLarge) {
      if (tooLarge && !_connectivity.online.value) {
        throw const ApiException('This file is too large to upload offline.', network: true, code: 'offline_upload_too_large');
      }
      return transport.send(entry);
    }

    final sendNow = _connectivity.online.value && !_flushing && !_entries.any((e) => !e.isFailed);
    final stored = await _insert(entry.copyWith(status: sendNow ? OutboxStatus.sending : OutboxStatus.pending));
    _entries = [..._entries, stored];
    notifyListeners();
    if (!sendNow) {
      unawaited(flush());
      return null;
    }

    try {
      final response = await transport.send(stored);
      await _succeeded(stored, response);
      return response;
    } on ApiException catch (e) {
      if (e.isNetworkError || _isTransient(e)) {
        await _backOff(stored, countAttempt: !e.isNetworkError);
        return null;
      }
      // Rejected while the user is looking: undo locally, as when online.
      await _remove(stored);
      rethrow;
    }
  }

  /// Replays queued writes in order until the queue is empty, the link drops
  /// or the head write has to wait for its backoff.
  Future<void> flush() async {
    if (_flushing || _scope == null || !_connectivity.online.value) return;
    final transport = this.transport;
    if (transport == null) return;
    _flushing = true;
    notifyListeners();
    try {
      while (_scope != null) {
        final head = _entries.where((e) => !e.isFailed).firstOrNull;
        if (head == null) break;
        final wait = head.nextAttemptAt?.difference(_clock());
        if (wait != null && wait > Duration.zero) {
          _schedule(wait);
          break;
        }
        final blocker = _failedDependency(head);
        if (blocker != null) {
          await _fail(head, 'Depends on a change that failed: ${blocker.label}', code: 'dependency_failed');
          continue;
        }
        final sending = await _update(head.copyWith(status: OutboxStatus.sending));
        try {
          final response = await transport.send(sending);
          await _succeeded(sending, response);
        } on ApiException catch (e) {
          if (e.isNetworkError) {
            await _backOff(sending, countAttempt: false);
            break;
          }
          if (_isTransient(e) || e.statusCode == 401) {
            await _backOff(sending, countAttempt: e.statusCode != 401);
            break;
          }
          await _fail(sending, e.message, code: e.code, status: e.statusCode);
        }
      }
    } finally {
      _flushing = false;
      notifyListeners();
    }
  }

  /// Sends a failed write again. A stale-version failure is retried as an
  /// overwrite: without `expectedVersion`, under a new key.
  Future<void> retry(int id) async {
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    final overwrite = entry.errorCode == 'stale_version';
    await _update(entry.copyWith(
      status: OutboxStatus.pending,
      attempts: 0,
      key: overwrite ? newIdempotencyKey() : null,
      body: overwrite ? () => Map<String, dynamic>.of(entry.body ?? const {})..remove('expectedVersion') : null,
      error: () => null,
      errorCode: () => null,
      errorStatus: () => null,
      nextAttemptAt: () => null,
    ));
    _connectivity.checkNow();
    await flush();
  }

  Future<void> retryAllFailed() async {
    for (final e in _entries.where((e) => e.isFailed).toList()) {
      if (e.id != null) await retry(e.id!);
    }
  }

  /// Drops a write (and the queued writes that depend on what it created);
  /// screens refetch to show the server's state again.
  Future<void> discard(int id) async {
    final entry = _entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    await _remove(entry);
    _events.add(OutboxEvent(OutboxEventType.discarded, entry));
    final temp = entry.tempId;
    if (temp != null) {
      for (final dependent in _entries.where((e) => _mentions(e, temp)).toList()) {
        if (dependent.id != null) await discard(dependent.id!);
      }
    }
  }

  // ------------------------------------------------------------------ internals

  Future<void> _succeeded(OutboxEntry entry, Map<String, dynamic> response) async {
    await _remove(entry);
    final temp = entry.tempId;
    final realId = response['id'];
    String? mapped;
    if (temp != null && realId is String) {
      mapped = realId;
      _idMap[temp] = realId;
      for (final e in _entries.where((e) => _mentions(e, temp)).toList()) {
        await _update(e.copyWith(
          path: e.path.replaceAll(temp, realId),
          body: () => e.body == null ? null : _replaceJson(e.body!, temp, realId),
          upload: e.upload == null
              ? null
              : OutboxUpload(
                  filename: e.upload!.filename,
                  bytes: e.upload!.bytes,
                  fields: e.upload!.fields.map((k, v) => MapEntry(k, v.replaceAll(temp, realId))),
                ),
          itemId: () => e.itemId == temp ? realId : e.itemId,
        ));
      }
    }
    final version = response['version'];
    final itemId = entry.itemId;
    if (version is num && itemId != null) {
      for (final e in _entries.where((e) => !e.isFailed && e.itemId == itemId && e.expectedVersion != null).toList()) {
        await _update(e.copyWith(body: () => {...e.body!, 'expectedVersion': version.toInt()}));
      }
    }
    _events.add(OutboxEvent(OutboxEventType.synced, entry, response: response, realId: mapped));
  }

  Future<void> _fail(OutboxEntry entry, String message, {String? code, int? status}) async {
    final failed = await _update(entry.copyWith(
      status: OutboxStatus.failed,
      error: () => message,
      errorCode: () => code,
      errorStatus: () => status,
      nextAttemptAt: () => null,
    ));
    _events.add(OutboxEvent(OutboxEventType.failed, failed));
  }

  Future<void> _backOff(OutboxEntry entry, {required bool countAttempt}) async {
    final attempts = entry.attempts + 1;
    if (countAttempt && attempts >= maxTransientAttempts) {
      await _fail(entry, 'The server kept failing; try again later.', code: 'server_unavailable');
      return;
    }
    final delay = backoffDelay(attempts, _random);
    await _update(entry.copyWith(status: OutboxStatus.pending, attempts: attempts, nextAttemptAt: () => _clock().add(delay)));
    // Network failures resume on reconnect; server errors on the timer.
    _schedule(delay);
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(flush()));
  }

  OutboxEntry? _failedDependency(OutboxEntry entry) {
    for (final e in _entries) {
      if (identical(e, entry) || e.id == entry.id) break;
      final temp = e.tempId;
      if (e.isFailed && temp != null && _mentions(entry, temp)) return e;
    }
    return null;
  }

  static bool _mentions(OutboxEntry e, String id) =>
      e.path.contains(id) ||
      e.itemId == id ||
      (e.body != null && jsonEncode(e.body).contains(id)) ||
      (e.upload?.fields.values.any((v) => v.contains(id)) ?? false);

  static bool _isTransient(ApiException e) {
    final s = e.statusCode;
    if (s == null) return false;
    return s >= 500 || s == 408 || s == 429 || (s == 409 && e.code == 'idempotency_in_progress');
  }

  String _rewrite(String value) {
    var out = value;
    _idMap.forEach((temp, real) => out = out.replaceAll(temp, real));
    return out;
  }

  Map<String, dynamic> _rewriteJson(Map<String, dynamic> body) {
    if (_idMap.isEmpty) return body;
    return jsonDecode(_rewrite(jsonEncode(body))) as Map<String, dynamic>;
  }

  static Map<String, dynamic> _replaceJson(Map<String, dynamic> body, String from, String to) =>
      jsonDecode(jsonEncode(body).replaceAll(from, to)) as Map<String, dynamic>;

  Future<OutboxEntry> _insert(OutboxEntry entry) async {
    final id = await OfflineDb.outbox.add(await _db, entry.toJson());
    return entry.copyWith(id: id);
  }

  Future<OutboxEntry> _update(OutboxEntry entry) async {
    if (entry.id != null) await OfflineDb.outbox.record(entry.id!).put(await _db, entry.toJson());
    _entries = [for (final e in _entries) if (e.id == entry.id) entry else e];
    notifyListeners();
    return entry;
  }

  Future<void> _remove(OutboxEntry entry) async {
    if (entry.id != null) await OfflineDb.outbox.record(entry.id!).delete(await _db);
    _entries = _entries.where((e) => e.id != entry.id).toList();
    notifyListeners();
  }

  /// 2 s doubling per attempt, capped at 5 minutes, ±20% jitter.
  static Duration backoffDelay(int attempt, Random random) {
    final base = min(300000, 2000 * pow(2, max(0, attempt - 1)).toInt());
    final jitter = 0.8 + random.nextDouble() * 0.4;
    return Duration(milliseconds: (base * jitter).round());
  }

  /// A fresh `Idempotency-Key` (128 random bits).
  static String newIdempotencyKey() {
    final random = Random.secure();
    final hex = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    return 'df-$hex';
  }

  /// A local id for something created offline.
  static String newTempId() => 'tmp-${newIdempotencyKey().substring(3)}';

  static bool isTempId(String id) => id.startsWith('tmp-');

  @visibleForTesting
  void resetForTest() {
    _timer?.cancel();
    _entries = const [];
    _scope = null;
    _flushing = false;
    _idMap.clear();
  }
}

extension<T> on T {
  R let<R>(R Function(T) fn) => fn(this);
}
