import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'error_reporting.dart';

/// Sends one envelope; injectable so tests never touch the network.
typedef EnvelopeTransport = Future<void> Function(Uri url, Map<String, String> headers, String body);

/// The parts of a Sentry DSN (`https://<publicKey>@<host>[:port]/<path/><projectId>`).
class SentryDsn {
  SentryDsn({required this.publicKey, required this.envelopeUrl, required this.raw});

  final String publicKey;
  final Uri envelopeUrl;
  final String raw;

  static SentryDsn? tryParse(String dsn) {
    final uri = Uri.tryParse(dsn.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty || uri.userInfo.isEmpty) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final projectId = segments.removeLast();
    final prefix = segments.isEmpty ? '' : '${segments.join('/')}/';
    return SentryDsn(
      publicKey: uri.userInfo.split(':').first,
      envelopeUrl: uri.replace(userInfo: '', path: '/${prefix}api/$projectId/envelope/', query: null),
      raw: dsn.trim(),
    );
  }
}

/// A dependency-free Sentry reporter: posts the documented envelope format
/// over Dio (already a dependency) instead of pulling in the Sentry SDK.
///
/// It sends the exception type, message and parsed stack frames plus
/// platform/environment tags — no breadcrumbs, no user, no device
/// identifiers, no request data. If richer reporting is wanted later
/// (native crashes, breadcrumbs, performance), swap in `sentry_flutter`
/// behind [ErrorReporter] without touching call sites.
class SentryEnvelopeReporter implements ErrorReporter {
  SentryEnvelopeReporter(this.dsn, {required this.environment, this.release, EnvelopeTransport? transport})
      : _transport = transport ?? _dioTransport;

  final SentryDsn dsn;
  final String environment;
  final String? release;
  final EnvelopeTransport _transport;

  static const sdkName = 'dayflow.flutter.envelope';
  static const sdkVersion = '1.0.0';

  /// Null when the DSN is malformed — a bad build flag must not crash the app.
  static SentryEnvelopeReporter? fromDsn(String raw, {required String environment}) {
    final dsn = SentryDsn.tryParse(raw);
    if (dsn == null) {
      debugPrint('SENTRY_DSN is not a valid DSN; error reporting is disabled.');
      return null;
    }
    const release = String.fromEnvironment('SENTRY_RELEASE');
    return SentryEnvelopeReporter(dsn, environment: environment, release: release.isEmpty ? null : release);
  }

  @override
  Future<void> report(Object error, StackTrace? stack, {required String context, required bool fatal}) async {
    final eventId = _eventId();
    final body = buildEnvelope(eventId, error, stack, context: context, fatal: fatal, now: DateTime.now().toUtc());
    await _transport(
      dsn.envelopeUrl,
      {
        'Content-Type': 'application/x-sentry-envelope',
        'X-Sentry-Auth': 'Sentry sentry_version=7, sentry_key=${dsn.publicKey}, sentry_client=$sdkName/$sdkVersion',
      },
      body,
    );
  }

  @visibleForTesting
  String buildEnvelope(
    String eventId,
    Object error,
    StackTrace? stack, {
    required String context,
    required bool fatal,
    required DateTime now,
  }) {
    final frames = stack == null ? const <Map<String, Object?>>[] : parseDartStack(stack.toString());
    final event = <String, Object?>{
      'event_id': eventId,
      'timestamp': now.millisecondsSinceEpoch / 1000,
      'platform': 'dart',
      'level': fatal ? 'fatal' : 'error',
      'environment': environment,
      if (release != null) 'release': release,
      'sdk': {'name': sdkName, 'version': sdkVersion},
      'tags': {'context': context, 'os': defaultTargetPlatform.name, 'web': kIsWeb.toString()},
      'exception': {
        'values': [
          {
            'type': error.runtimeType.toString(),
            'value': error.toString(),
            'mechanism': {'type': context, 'handled': !fatal},
            if (frames.isNotEmpty) 'stacktrace': {'frames': frames},
          },
        ],
      },
    };
    final header = {'event_id': eventId, 'sent_at': now.toIso8601String(), 'dsn': dsn.raw};
    final payload = jsonEncode(event);
    return '${jsonEncode(header)}\n${jsonEncode({'type': 'event', 'length': utf8.encode(payload).length})}\n$payload\n';
  }

  static String _eventId() {
    final random = Random.secure();
    return List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  static Future<void> _dioTransport(Uri url, Map<String, String> headers, String body) async {
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 5), receiveTimeout: const Duration(seconds: 5)));
    try {
      await dio.postUri<void>(url, data: body, options: Options(headers: headers));
    } finally {
      dio.close();
    }
  }
}

/// Dart VM stack lines look like `#3      Foo.bar (package:dayflow/x.dart:12:7)`.
final _frameLine = RegExp(r'^#\d+\s+(.+?) \((.+?)(?::(\d+))?(?::(\d+))?\)$');

/// Parses a Dart stack trace into Sentry frames, oldest call first (Sentry's
/// order). Lines it does not understand are skipped rather than guessed at.
@visibleForTesting
List<Map<String, Object?>> parseDartStack(String stack) {
  final frames = <Map<String, Object?>>[];
  for (final line in const LineSplitter().convert(stack)) {
    final m = _frameLine.firstMatch(line.trim());
    if (m == null) continue;
    final path = m.group(2)!;
    frames.add({
      'function': m.group(1),
      'abs_path': path,
      'filename': path.split('/').last,
      if (m.group(3) != null) 'lineno': int.parse(m.group(3)!),
      if (m.group(4) != null) 'colno': int.parse(m.group(4)!),
      'in_app': path.startsWith('package:dayflow/'),
    });
  }
  return frames.reversed.toList();
}
