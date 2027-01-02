import 'dart:async';
import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../auth/token_store.dart';
import '../offline/connectivity_monitor.dart';
import '../offline/offline_scope.dart';
import '../offline/outbox.dart';
import '../offline/response_cache.dart';
import 'api_exception.dart';
import 'client_identity.dart';

/// Resolves the API origin for the current platform.
/// Override with: flutter run --dart-define=API_BASE_URL=https://api.dayflow.app
String apiBaseUrl() {
  const fromEnv = String.fromEnvironment('API_BASE_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (kIsWeb) return 'http://localhost:4000';
  if (Platform.isAndroid) return 'http://10.0.2.2:4000'; // emulator loopback
  return 'http://localhost:4000';
}

typedef SessionExpiredHandler = void Function();

/// Thin typed wrapper over Dio with bearer injection, the per-instance
/// `X-Client-Id` (see [ClientIdentity]) and single-flight refresh-on-401.
/// All repositories go through this.
///
/// Offline support (docs/architecture/offline.md): every answer (or lack of
/// one) feeds [ConnectivityMonitor]; reads of the screens a field worker
/// opens are cached per tenant scope and served stale-while-revalidate
/// ([_read]); queued writes are sent through [ApiOutboxTransport].
class ApiClient {
  ApiClient._() {
    Outbox.instance.transport ??= ApiOutboxTransport(this);
    _dio = Dio(BaseOptions(
      baseUrl: '${apiBaseUrl()}/v1',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json'},
    ));
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = TokenStore.instance.accessToken;
        if (token != null && options.headers['Authorization'] == null && options.extra['noAuth'] != true) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        options.headers['X-Client-Id'] = ClientIdentity.instance.id;
        handler.next(options);
      },
      onResponse: (response, handler) {
        ConnectivityMonitor.instance.reportReachable();
        handler.next(response);
      },
      onError: (error, handler) async {
        final response = error.response;
        if (response != null) {
          ConnectivityMonitor.instance.reportReachable();
        } else if (error.type != DioExceptionType.cancel && error.type != DioExceptionType.badCertificate) {
          ConnectivityMonitor.instance.reportUnreachable();
        }
        final alreadyRetried = error.requestOptions.extra['retried'] == true;
        final isAuthCall = error.requestOptions.path.startsWith('/auth/');
        if (response?.statusCode == 401 && !alreadyRetried && !isAuthCall) {
          final refreshed = await _refreshSession();
          if (refreshed) {
            try {
              final opts = error.requestOptions..extra['retried'] = true;
              opts.headers['Authorization'] = 'Bearer ${TokenStore.instance.accessToken}';
              final retry = await _dio.fetch<dynamic>(opts);
              return handler.resolve(retry);
            } catch (e) {
              return handler.next(e is DioException ? e : error);
            }
          } else if (TokenStore.instance.accessToken == null) {
            // Refresh rejected (tokens cleared). Offline keeps the session.
            onSessionExpired?.call();
          }
        }
        handler.next(error);
      },
    ));
  }

  static final instance = ApiClient._();

  late final Dio _dio;
  Future<bool>? _refreshing;

  /// Set by the auth controller so an unrecoverable 401 signs the user out.
  SessionExpiredHandler? onSessionExpired;

  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) async {
    final data = await _read(path, query: query, fetch: () => _dio.get<dynamic>(path, queryParameters: query));
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<List<dynamic>> getList(String path, {Map<String, dynamic>? query}) async {
    final data = await _read(path, query: query, fetch: () => _dio.get<dynamic>(path, queryParameters: query));
    return (data as List<dynamic>?) ?? const [];
  }

  /// [cacheRead]: a read that happens to be a POST (paged board queries) and
  /// is cached like a GET, keyed by its body.
  Future<Map<String, dynamic>> post(String path, {Object? body, bool noAuth = false, bool cacheRead = false}) async {
    Future<Response<dynamic>> call() => _dio.post<dynamic>(path, data: body, options: Options(extra: {'noAuth': noAuth}));
    if (!cacheRead) return _run(call);
    final data = await _read(path, body: body, fetch: call);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> patch(String path, {Object? body}) => _run(() => _dio.patch<dynamic>(path, data: body));

  Future<Map<String, dynamic>> put(String path, {Object? body}) => _run(() => _dio.put<dynamic>(path, data: body));

  Future<Map<String, dynamic>> delete(String path) => _run(() => _dio.delete<dynamic>(path));

  /// Multipart upload. [fields] ride along as form fields.
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required List<int> bytes,
    required String filename,
    Map<String, String> fields = const {},
  }) =>
      _run(() async {
        final form = FormData.fromMap({
          ...fields,
          'file': MultipartFile.fromBytes(bytes, filename: filename),
        });
        return _dio.post<dynamic>(path, data: form);
      });

  /// Sends one queued write with its `Idempotency-Key` (see [Outbox]).
  Future<Map<String, dynamic>> sendQueued(OutboxEntry entry) => _run(() {
        final upload = entry.upload;
        final data = upload == null
            ? entry.body
            : FormData.fromMap({
                ...upload.fields,
                'file': MultipartFile.fromBytes(upload.bytes, filename: upload.filename),
              });
        return _dio.request<dynamic>(
          entry.path,
          data: data,
          options: Options(method: entry.method, headers: {'Idempotency-Key': entry.key}),
        );
      });

  /// Plain-text GET (CSV export and similar non-JSON payloads).
  Future<String> getText(String path) async {
    try {
      final response = await _dio.get<String>(path, options: Options(responseType: ResponseType.plain));
      return response.data ?? '';
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Binary GET (Excel exports and other downloads).
  Future<Uint8List> getBytes(String path) async {
    try {
      final response = await _dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(response.data ?? const []);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Map<String, dynamic>> _run(Future<Response<dynamic>> Function() call) async {
    // Every write (and uncached call) makes the next cached read go to the network.
    _fetchedAt.clear();
    try {
      final response = await call();
      final data = response.data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  // --------------------------------------------------- stale-while-revalidate

  /// How long a read waits for the network before showing saved data (the
  /// network answer still lands in the cache and refreshes the screen).
  static const swrWait = Duration(milliseconds: 1200);

  /// Fresh data from a background refresh, for the screen's re-read.
  final _handoff = <String, ({Object? data, DateTime at})>{};

  /// When each cached read last came from the network. A re-read within
  /// [_recentlyFetched] is answered from the cache without another request,
  /// which keeps "refreshed → re-read → refresh" from looping on a slow
  /// link. Any write clears it, so reads after a change always go out.
  final _fetchedAt = <String, DateTime>{};
  static const _recentlyFetched = Duration(seconds: 5);

  /// A cacheable read: from the network when it answers within [swrWait],
  /// otherwise (or at once when offline) from the device cache while the
  /// network request continues; its answer is stored and announced on
  /// [ResponseCache.updates] so the screen re-reads it.
  Future<Object?> _read(
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    required Future<Response<dynamic>> Function() fetch,
  }) async {
    final scope = OfflineScope.current;
    if (scope == null || !isCacheablePath(path)) {
      try {
        return (await fetch()).data;
      } catch (e) {
        throw ApiException.from(e);
      }
    }
    final cache = ResponseCache.instance;
    final key = cacheRequestKey(path, query: query, body: body);
    final handed = _handoff.remove(key);
    if (handed != null && DateTime.now().difference(handed.at) < const Duration(seconds: 30)) return handed.data;
    final fetchedAt = _fetchedAt[key];
    if (fetchedAt != null && DateTime.now().difference(fetchedAt) < _recentlyFetched) {
      final recent = await cache.read(scope, key).catchError((Object _) => null);
      if (recent != null) return recent.data;
    }

    final network = fetch().then((r) {
      // Only while the same session is active: never file one tenant's data under another.
      if (OfflineScope.current == scope) {
        _fetchedAt[key] = DateTime.now();
        unawaited(cache.write(scope, key, r.data).catchError((Object _) {}));
      }
      return r.data;
    });
    // Errors are handled below; keep an early failure from surfacing as unhandled.
    network.ignore();
    final cached = await cache.read(scope, key).catchError((Object _) => null);
    if (cached == null) {
      try {
        return await network;
      } catch (e) {
        throw ApiException.from(e);
      }
    }

    final result = Completer<Object?>();
    void settle(Object? data) {
      if (!result.isCompleted) result.complete(data);
    }

    unawaited(network.then((data) {
      if (result.isCompleted) {
        _handoff[key] = (data: data, at: DateTime.now());
        cache.announce(key);
      } else {
        settle(data);
      }
    }, onError: (Object e) {
      if (result.isCompleted) return;
      final error = ApiException.from(e);
      // Unreachable or failing server: the saved copy. A real answer (403, 404) wins.
      if (error.isNetworkError || (error.statusCode ?? 0) >= 500) {
        settle(cached.data);
      } else {
        result.completeError(error);
      }
    }));
    final wait = ConnectivityMonitor.instance.online.value ? swrWait : Duration.zero;
    Timer(wait, () => settle(cached.data));
    return result.future;
  }

  /// Single-flight token refresh — concurrent 401s share one attempt.
  Future<bool> _refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final refreshToken = await TokenStore.instance.readRefreshToken();
    if (refreshToken == null) return false;
    try {
      final response = await _dio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
        options: Options(extra: {'noAuth': true}),
      );
      final data = response.data as Map<String, dynamic>;
      await TokenStore.instance.save(
        accessToken: data['accessToken'] as String,
        refreshToken: data['refreshToken'] as String,
      );
      return true;
    } on DioException catch (e) {
      // Offline: keep the session (the next request retries); only a real
      // rejection ends it.
      if (e.response == null) return false;
      await TokenStore.instance.clear();
      return false;
    } catch (_) {
      await TokenStore.instance.clear();
      return false;
    }
  }
}

/// Sends the [Outbox]'s writes through the app's API client.
class ApiOutboxTransport implements OutboxTransport {
  ApiOutboxTransport(this._api);

  final ApiClient _api;

  @override
  Future<Map<String, dynamic>> send(OutboxEntry entry) => _api.sendQueued(entry);
}
