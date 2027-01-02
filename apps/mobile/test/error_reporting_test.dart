import 'dart:async';
import 'dart:convert';

import 'package:dayflow/core/errors/error_reporting.dart';
import 'package:dayflow/core/errors/sentry_envelope_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Recorded {
  _Recorded(this.error, this.context, this.fatal);
  final Object error;
  final String context;
  final bool fatal;
}

class _FakeReporter implements ErrorReporter {
  final events = <_Recorded>[];
  bool throwOnReport = false;

  @override
  Future<void> report(Object error, StackTrace? stack, {required String context, required bool fatal}) async {
    if (throwOnReport) throw StateError('reporter down');
    events.add(_Recorded(error, context, fatal));
  }
}

void main() {
  late _FakeReporter fake;

  setUp(() {
    ErrorReporting.resetForTest();
    fake = _FakeReporter();
    ErrorReporting.reporter = fake;
  });
  tearDown(ErrorReporting.resetForTest);

  group('ErrorReporting', () {
    test('forwards reports to the pluggable reporter', () async {
      await ErrorReporting.report(StateError('boom'), StackTrace.current, context: 'test', fatal: true);
      expect(fake.events.single.error, isA<StateError>());
      expect(fake.events.single.context, 'test');
      expect(fake.events.single.fatal, isTrue);
    });

    test('never lets a failing reporter throw', () async {
      fake.throwOnReport = true;
      await ErrorReporting.report(Exception('x'), null, context: 'test');
    });

    test('caps events per session so a crash loop cannot flood the network', () async {
      for (var i = 0; i < ErrorReporting.maxEventsPerSession + 10; i++) {
        await ErrorReporting.report(Exception('loop $i'), null, context: 'test');
      }
      expect(fake.events, hasLength(ErrorReporting.maxEventsPerSession));
    });

    test('routes FlutterError.onError and PlatformDispatcher.onError, then restores them', () async {
      final restore = ErrorReporting.installHandlers();
      try {
        // presentError would print the dump; silence it for the test.
        final present = FlutterError.presentError;
        FlutterError.presentError = (_) {};
        try {
          FlutterError.onError!(FlutterErrorDetails(exception: Exception('layout'), library: 'rendering library'));
        } finally {
          FlutterError.presentError = present;
        }
        final handled = PlatformDispatcher.instance.onError!(StateError('channel'), StackTrace.empty);
        await Future<void>.delayed(Duration.zero);

        expect(handled, isTrue);
        expect(fake.events.map((e) => e.context), ['rendering library', 'platform']);
        expect(fake.events.first.fatal, isFalse);
        expect(fake.events.last.fatal, isTrue);
      } finally {
        restore();
      }
    });

    test('runWithErrorReporting catches errors thrown inside the guarded zone', () async {
      final previousFlutter = FlutterError.onError;
      final previousPlatform = PlatformDispatcher.instance.onError;
      try {
        final reported = Completer<void>();
        final reporter = _FakeReporter();
        runWithErrorReporting(() {
          scheduleMicrotask(() => throw StateError('async failure'));
        }, reporter: _CompletingReporter(reporter, reported));
        await reported.future.timeout(const Duration(seconds: 2));
        expect(reporter.events.single.context, 'zone');
        expect(reporter.events.single.fatal, isTrue);
      } finally {
        FlutterError.onError = previousFlutter;
        PlatformDispatcher.instance.onError = previousPlatform;
      }
    });
  });

  group('SentryDsn', () {
    test('derives the envelope endpoint and public key', () {
      final dsn = SentryDsn.tryParse('https://abc123@o42.ingest.sentry.io/4501')!;
      expect(dsn.publicKey, 'abc123');
      expect(dsn.envelopeUrl.toString(), 'https://o42.ingest.sentry.io/api/4501/envelope/');
    });

    test('keeps a self-hosted path prefix and port', () {
      final dsn = SentryDsn.tryParse('http://key@sentry.local:9000/sub/7')!;
      expect(dsn.envelopeUrl.toString(), 'http://sentry.local:9000/sub/api/7/envelope/');
    });

    test('rejects malformed DSNs instead of crashing', () {
      expect(SentryDsn.tryParse(''), isNull);
      expect(SentryDsn.tryParse('https://o42.ingest.sentry.io/4501'), isNull); // no key
      expect(SentryDsn.tryParse('https://key@host/'), isNull); // no project
      expect(SentryEnvelopeReporter.fromDsn('nonsense', environment: 'test'), isNull);
    });
  });

  group('SentryEnvelopeReporter', () {
    test('posts an envelope with the exception, frames and auth header', () async {
      Uri? sentTo;
      Map<String, String>? sentHeaders;
      String? sentBody;
      final reporter = SentryEnvelopeReporter(
        SentryDsn.tryParse('https://pub@o1.ingest.sentry.io/99')!,
        environment: 'staging',
        release: 'dayflow@0.1.0+1',
        transport: (url, headers, body) async {
          sentTo = url;
          sentHeaders = headers;
          sentBody = body;
        },
      );
      final stack = StackTrace.fromString('#0      Board.load (package:dayflow/features/board.dart:12:7)\n'
          '#1      main (package:flutter/src/widgets/binding.dart:3:1)');

      await reporter.report(StateError('bad state'), stack, context: 'zone', fatal: true);

      expect(sentTo.toString(), 'https://o1.ingest.sentry.io/api/99/envelope/');
      expect(sentHeaders!['X-Sentry-Auth'], contains('sentry_key=pub'));
      final lines = const LineSplitter().convert(sentBody!);
      expect(lines, hasLength(3));
      final header = jsonDecode(lines[0]) as Map<String, dynamic>;
      final item = jsonDecode(lines[1]) as Map<String, dynamic>;
      final event = jsonDecode(lines[2]) as Map<String, dynamic>;
      expect(header['event_id'], matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(item, {'type': 'event', 'length': utf8.encode(lines[2]).length});
      expect(event['level'], 'fatal');
      expect(event['environment'], 'staging');
      expect(event['release'], 'dayflow@0.1.0+1');
      expect(event.containsKey('user'), isFalse);
      final exception = (event['exception']['values'] as List).single as Map<String, dynamic>;
      expect(exception['type'], 'StateError');
      final frames = exception['stacktrace']['frames'] as List;
      // Oldest call first, as Sentry expects; in_app marks our own package.
      expect(frames.first['function'], 'main');
      expect(frames.last, containsPair('lineno', 12));
      expect(frames.last, containsPair('in_app', true));
    });
  });

  test('parseDartStack skips lines it does not understand', () {
    expect(parseDartStack('garbage\n<asynchronous suspension>\n'), isEmpty);
  });
}

class _CompletingReporter implements ErrorReporter {
  _CompletingReporter(this.inner, this.done);
  final _FakeReporter inner;
  final Completer<void> done;

  @override
  Future<void> report(Object error, StackTrace? stack, {required String context, required bool fatal}) async {
    await inner.report(error, stack, context: context, fatal: fatal);
    if (!done.isCompleted) done.complete();
  }
}
