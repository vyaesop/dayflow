import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'app/router.dart';
import 'core/api/api_client.dart';
import 'core/offline/connectivity_monitor.dart';
import 'core/offline/outbox.dart';
import 'core/errors/error_reporting.dart';
import 'core/auth/auth_controller.dart';
import 'core/push/push_controller.dart';
import 'core/realtime/realtime_client.dart';
import 'core/settings/org_settings.dart';
import 'core/theme/theme.dart';
import 'features/board/board_repository.dart';
import 'features/board/cell_editors.dart' show peopleTeamsLoader;
import 'features/notifications/notifications_screen.dart' show notificationsProvider;
import 'features/workflows/workflow_models.dart';
import 'l10n/l10n.dart';
import 'l10n/locale_controller.dart';
import 'l10n/terminology.dart';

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

  // Bundled fonts that need attribution in the licences page.
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/NotoSansEthiopic-OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Noto Sans Ethiopic'], ofl);
  });

  // Status pickers offer only the moves a column's workflow allows.
  itemTransitionsLoader = WorkflowRepository(ApiClient.instance).transitions;
  peopleTeamsLoader = () async => [
    for (final t in await BoardRepository(ApiClient.instance).accountTeams()) (id: t.id, name: t.name, color: t.color),
  ];
  runApp(const ProviderScope(child: DayflowApp()));
}

class DayflowApp extends ConsumerStatefulWidget {
  const DayflowApp({super.key});

  @override
  ConsumerState<DayflowApp> createState() => _DayflowAppState();
}

class _DayflowAppState extends ConsumerState<DayflowApp> {
  late final AppLifecycleListener _lifecycle;
  late final List<StreamSubscription<void>> _push;

  @override
  void initState() {
    super.initState();
    // Backoff timers pause with the app; returning to the foreground should
    // re-establish live updates immediately, not after the backoff runs out.
    _lifecycle = AppLifecycleListener(onResume: () {
      RealtimeClient.instance.reconnectNow();
      // Sync on resume: queued writes go out as soon as the app is back in
      // front (no background worker; see docs/architecture/offline.md).
      ConnectivityMonitor.instance.checkNow();
      Outbox.instance.flush();
    });
    // Offline support: watch the link; when it comes back, replay the outbox
    // and resume realtime (which re-subscribes boards with sinceSeq).
    ApiClient.instance; // installs the outbox transport
    ConnectivityMonitor.instance
      ..addReconnectListener(() => Outbox.instance.flush())
      ..addReconnectListener(RealtimeClient.instance.reconnectNow);
    ConnectivityMonitor.instance.start(healthUrl: '${apiBaseUrl()}/healthz');

    final push = ref.read(pushControllerProvider);
    _push = [
      push.taps.listen(_openPush),
      push.arrivals.listen((_) => ref.invalidate(notificationsProvider)),
    ];
    // Someone new to this device is asked once signed in; a fresh sign-up is
    // asked by its own onboarding step instead.
    ref.listenManual(authControllerProvider, (previous, next) {
      if (next is SignedIn && previous is! SignedIn) push.start(ask: !next.isFirstRun);
    }, fireImmediately: true);
  }

  /// Opens what a tapped notification is about, in the account it belongs to.
  Future<void> _openPush(Map<String, dynamic> data) async {
    final auth = ref.read(authControllerProvider);
    if (auth is! SignedIn) return;
    final accountId = data['accountId'];
    try {
      if (accountId is String && accountId != auth.me.account.id) {
        await ref.read(authControllerProvider.notifier).switchAccount(accountId);
      }
      if (mounted) ref.read(routerProvider).push(pushRoute(data));
    } catch (_) {
      // No longer a member there, or offline: stay where we are.
    }
  }

  @override
  void dispose() {
    for (final s in _push) {
      s.cancel();
    }
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(appLocaleProvider);
    // Loaded at session start; branding, nouns and feature flags apply app-wide.
    final org = ref.watch(orgSettingsProvider).valueOrNull ?? OrgSettings.defaults;
    final primary = org.branding.primary;
    final accent = org.branding.accent;
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      theme: dayflowLightTheme(primary: primary, accent: accent),
      darkTheme: dayflowDarkTheme(primary: primary, accent: accent),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) {
        // `intl` formatters without an explicit locale follow the app's.
        Intl.defaultLocale = context.localeTag;
        // Context-less date formatters follow the effective calendar too.
        CalendarPrefs.current = CalendarPrefs.fromSettings(org);
        // …and so do context-less noun lookups (`l10n.term`).
        OrgScope.current = org;
        return OrgScope(settings: org, child: child ?? const SizedBox.shrink());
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
