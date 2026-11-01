import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'sentry_envelope_reporter.dart';

/// Where uncaught errors go. Implement this to plug in Crashlytics, the
/// official Sentry SDK, or anything else — the app only ever talks to this
/// interface, so swapping vendors touches one line in [ErrorReporting.fromEnvironment].
abstract class ErrorReporter {
  /// Must never throw; a reporter that fails should drop the event.
  Future<void> report(Object error, StackTrace? stack, {required String context, required bool fatal});
}

/// The app-wide error funnel: framework errors, uncaught platform/async
/// errors and zone errors all arrive at [report], which prints them in debug
/// builds and forwards them to the configured [reporter].
///
/// Enable remote reporting with `--dart-define=SENTRY_DSN=https://<key>@<host>/<project>`
/// (optionally `--dart-define=SENTRY_ENVIRONMENT=staging`). With no DSN,
/// nothing leaves the device.
class ErrorReporting {
  ErrorReporting._();

  /// The active reporter; null means "log only".
  static ErrorReporter? reporter;

  /// Guards against a crash loop flooding the reporter (or the network).
  static const maxEventsPerSession = 30;
  static int _sent = 0;

  /// Builds the reporter from compile-time configuration.
  static ErrorReporter? fromEnvironment() {
    const dsn = String.fromEnvironment('SENTRY_DSN');
    if (dsn.isEmpty) return null;
    const environment = String.fromEnvironment('SENTRY_ENVIRONMENT', defaultValue: kReleaseMode ? 'production' : 'development');
    return SentryEnvelopeReporter.fromDsn(dsn, environment: environment);
  }

  static Future<void> report(Object error, StackTrace? stack, {required String context, bool fatal = false}) async {
    if (kDebugMode) {
      debugPrint('[$context${fatal ? ', fatal' : ''}] $error');
      if (stack != null) debugPrint(stack.toString());
    }
    final target = reporter;
    if (target == null || _sent >= maxEventsPerSession) return;
    _sent++;
    try {
      await target.report(error, stack, context: context, fatal: fatal);
    } catch (_) {
      // Reporting must never become a new source of crashes.
    }
  }

  /// Routes framework and platform errors into [report]. Returns a callback
  /// that restores the previous handlers (used by tests).
  static VoidCallback installHandlers() {
    final previousFlutter = FlutterError.onError;
    final previousPlatform = PlatformDispatcher.instance.onError;

    FlutterError.onError = (details) {
      // Keep Flutter's own console dump (and the red error widget in debug).
      FlutterError.presentError(details);
      unawaited(report(
        details.exception,
        details.stack,
        context: details.library ?? 'flutter',
        fatal: false,
      ));
    };
    // Errors that escape every zone and the framework (e.g. from platform
    // channels or isolate callbacks). Returning true marks them handled.
    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(report(error, stack, context: 'platform', fatal: true));
      return true;
    };

    return () {
      FlutterError.onError = previousFlutter;
      PlatformDispatcher.instance.onError = previousPlatform;
    };
  }

  @visibleForTesting
  static void resetForTest() {
    reporter = null;
    _sent = 0;
  }
}

/// Runs [body] (which calls `runApp`) with every error funnel installed. The
/// binding is initialised inside the guarded zone so runApp and the binding
/// share a zone (Flutter warns about a zone mismatch otherwise).
void runWithErrorReporting(void Function() body, {ErrorReporter? reporter}) {
  ErrorReporting.reporter = reporter ?? ErrorReporting.fromEnvironment();
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      ErrorReporting.installHandlers();
      body();
    },
    (error, stack) => unawaited(ErrorReporting.report(error, stack, context: 'zone', fatal: true)),
  );
}
