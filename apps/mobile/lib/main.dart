import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'app/router.dart';
import 'core/errors/error_reporting.dart';
import 'core/realtime/realtime_client.dart';
import 'core/theme/theme.dart';
import 'l10n/l10n.dart';
import 'l10n/locale_controller.dart';

// Every uncaught error (framework, platform, zone) is logged in debug and
// forwarded to the reporter configured by --dart-define=SENTRY_DSN.
void main() => runWithErrorReporting(_main);

void _main() {
  // A release build without an API origin would silently point at a dev
  // loopback address and appear dead on launch. Fail loudly and legibly.
  const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  if (kReleaseMode && apiBaseUrl.isEmpty) {
    runApp(const _MissingConfigApp());
    return;
  }

  runApp(const ProviderScope(child: DayflowApp()));
}

class DayflowApp extends ConsumerStatefulWidget {
  const DayflowApp({super.key});

  @override
  ConsumerState<DayflowApp> createState() => _DayflowAppState();
}

class _DayflowAppState extends ConsumerState<DayflowApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Backoff timers pause with the app; returning to the foreground should
    // re-establish live updates immediately, not after the backoff runs out.
    _lifecycle = AppLifecycleListener(onResume: RealtimeClient.instance.reconnectNow);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(appLocaleProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      theme: dayflowLightTheme(),
      darkTheme: dayflowDarkTheme(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) {
        // `intl` formatters without an explicit locale follow the app's.
        Intl.defaultLocale = context.localeTag;
        return child ?? const SizedBox.shrink();
      },
    );
  }
}

/// Shown instead of the app when a release build was produced without
/// `--dart-define=API_BASE_URL=...` — a build mistake that must be visible.
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.build_circle_outlined, size: 48),
                const SizedBox(height: 16),
                Text(context.l10n.appMisconfiguredTitle, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(context.l10n.appMisconfiguredBody, textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
