import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_controller.dart';
import '../features/auth/account_picker_screen.dart';
import '../features/automations/automations_screen.dart';
import '../features/auth/create_account_screen.dart';
import '../features/auth/email_screen.dart';
import '../features/auth/otp_screen.dart';
import '../features/auth/password_login_screen.dart';
import '../features/auth/telegram_login.dart';
import '../features/account_security/login_steps.dart';
import '../features/account_security/my_security_screen.dart';
import '../features/activity/board_activity_screen.dart';
import '../features/admin/admin_console_screen.dart';
import '../features/agile/agile_screen.dart';
import '../features/agile/agile_setup_screen.dart';
import '../features/archive/archive_screen.dart' deferred as archive;
import '../features/dashboards/dashboards_screen.dart' deferred as dashboards;
import '../features/documents/documents_screen.dart' deferred as documents;
import '../features/legal/legal_screen.dart';
import '../features/board/board_discussion_screen.dart';
import '../features/board/board_screen.dart';
import '../features/board/calendar_screen.dart';
import '../features/board/create_board_screen.dart';
import '../features/board/dashboard_screen.dart';
import '../features/board/kanban_screen.dart';
import '../features/board/timeline_screen.dart';
import '../features/board/workload_screen.dart';
import '../features/feed/update_feed_screen.dart';
import '../features/forms/form_builder_screen.dart';
import '../features/home/home_screen.dart';
import '../features/invite/invite_accept_screen.dart';
import '../features/invite/invite_providers.dart';
import '../features/item/item_detail_screen.dart';
import '../features/maps/map_screen.dart';
import '../features/members/members_screen.dart';
import '../features/more/more_screen.dart';
import '../features/mywork/my_work_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/onboarding/done_screen.dart';
import '../features/onboarding/notifications_screen.dart';
import '../features/onboarding/onboarding_wizard_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/org_settings_screen.dart' deferred as org_settings;
import '../features/settings/solution_packs_screen.dart' deferred as packs;
import '../features/settings/settings_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/home_shell.dart';
import '../features/support/support_screen.dart' deferred as support;
import '../features/splash/splash_screen.dart';
import 'deferred_page.dart';
import '../features/welcome/welcome_screen.dart';

final _rootKey = GlobalKey<NavigatorState>();
final _shellKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// Bridges Riverpod auth (and pending-invite) state into go_router's refresh
/// mechanism.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(this._ref) {
    _ref.listen<AuthState>(authControllerProvider, (previous, next) => notifyListeners());
    _ref.listen<String?>(pendingInviteProvider, (previous, next) => notifyListeners());
  }

  final Ref _ref;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthListenable(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final path = state.matchedLocation;
      // Terms and privacy are readable at any point, signed in or not.
      if (path.startsWith('/legal/')) return null;
      // A browser sign-in coming back; on the web and on a cold start this is the first route.
      final loginCallback = path == '/sso/callback' || path == '/callback' || path == '/telegram/callback';
      final inAuthFlow = path.startsWith('/auth') ||
          path == '/welcome' ||
          path.startsWith('/onboarding') ||
          loginCallback;

      // An invite deep link can land before a session exists: stash the token
      // (it also survives restarts) so the accept screen runs after sign-in.
      if (path.startsWith('/invite/')) {
        final token = state.pathParameters['token'] ?? '';
        if (token.isNotEmpty) ref.read(pendingInviteProvider.notifier).set(token);
      }
      final pendingInvite = ref.read(pendingInviteProvider);

      return switch (auth) {
        // Session restore in flight — hold on the splash, but keep a returning
        // sign-in's one-time code (the callback screens wait for the restore).
        AuthUnknown() when loginCallback => null,
        AuthUnknown() => path == '/splash' ? null : '/splash',
        // Signed out: allow the welcome + auth + onboarding screens only.
        SignedOut() => inAuthFlow ? null : '/welcome',
        // Fresh signup routes through the notification ask + confetti.
        SignedIn(isFirstRun: true) =>
          path.startsWith('/onboarding/') ? null : '/onboarding/notifications',
        // A stashed invite takes priority the moment a session exists.
        SignedIn() when pendingInvite != null && !path.startsWith('/invite/') => '/invite/$pendingInvite',
        // Established session: keep out of the auth flow.
        SignedIn() => inAuthFlow || path == '/splash' ? '/home' : null,
      };
    },
    routes: [
      GoRoute(
        path: '/legal/:document',
        builder: (context, state) => LegalScreen(document: state.pathParameters['document']!),
      ),
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(
        path: '/auth/email',
        builder: (context, state) => EmailScreen(isSignup: state.uri.queryParameters['mode'] != 'login'),
      ),
      GoRoute(path: '/auth/otp', builder: (context, state) => const OtpScreen()),
      GoRoute(path: '/auth/password', builder: (context, state) => const PasswordLoginScreen()),
      GoRoute(path: '/auth/create', builder: (context, state) => const CreateAccountScreen()),
      GoRoute(path: '/auth/accounts', builder: (context, state) => const AccountPickerScreen()),
      GoRoute(path: '/auth/2fa', builder: (context, state) => const TwoFactorLoginScreen()),
      GoRoute(path: '/auth/sso', builder: (context, state) => const SsoLoginScreen()),
      // SSO hand-off: the web return URL, and dayflow://sso/callback (host "sso", path "/callback").
      GoRoute(path: '/sso/callback', builder: (context, state) => SsoCallbackScreen(params: state.uri.queryParameters)),
      GoRoute(path: '/callback', builder: (context, state) => SsoCallbackScreen(params: state.uri.queryParameters)),
      GoRoute(path: '/auth/telegram-email', builder: (context, state) => const TelegramEmailScreen()),
      GoRoute(
        path: '/telegram/callback',
        builder: (context, state) => TelegramCallbackScreen(params: state.uri.queryParameters),
      ),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingWizardScreen()),
      GoRoute(
        path: '/onboarding/notifications',
        builder: (context, state) => const NotificationsAskScreen(),
      ),
      GoRoute(path: '/onboarding/done', builder: (context, state) => const OnboardingDoneScreen()),

      GoRoute(
        path: '/invite/:token',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => InviteAcceptScreen(token: state.pathParameters['token']!),
      ),

      // Every signed-in page sits in the adaptive shell: on phones it adds
      // nothing (tabs bring their own bottom bar), on tablets a navigation
      // rail, on desktop the sidebar + top bar. Paths are unchanged.
      ShellRoute(
        navigatorKey: _shellKey,
        builder: (context, state, child) => AdaptiveAppShell(location: state.uri.path, child: child),
        routes: [
          // Pushed above the tab shell: full-screen on phones, inside the
          // rail/sidebar chrome on wider windows.
          GoRoute(
            path: '/boards/:id/kanban',
            builder: (context, state) => KanbanScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/calendar',
            builder: (context, state) => CalendarScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/timeline',
            builder: (context, state) => TimelineScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/workload',
            builder: (context, state) => WorkloadScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/map',
            builder: (context, state) => MapScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/form',
            builder: (context, state) => FormBuilderScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'] ?? '',
            ),
          ),
          GoRoute(
            path: '/boards/:id/agile',
            builder: (context, state) => AgileScreen(
              boardId: state.pathParameters['id']!,
              initialTab: state.uri.queryParameters['tab'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/agile/setup',
            builder: (context, state) => AgileSetupScreen(boardId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/boards/:id/dashboard',
            builder: (context, state) => DashboardScreen(
              boardId: state.pathParameters['id']!,
              viewId: state.uri.queryParameters['viewId'],
            ),
          ),
          GoRoute(
            path: '/boards/:id/activity',
            builder: (context, state) => BoardActivityScreen(boardId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/boards/:id/automations',
            builder: (context, state) => AutomationsScreen(boardId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/boards/:id/discussion',
            builder: (context, state) => BoardDiscussionScreen(boardId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/archive',
            // Rarely used screens are deferred (smaller first load on the web).
            builder: (context, state) => DeferredPage(
              load: archive.loadLibrary,
              builder: () => archive.ArchiveScreen(
                boardId: state.uri.queryParameters['boardId'],
                initialTab: int.tryParse(state.uri.queryParameters['tab'] ?? '0') ?? 0,
              ),
            ),
          ),
          GoRoute(
            path: '/support',
            builder: (context, state) => DeferredPage(load: support.loadLibrary, builder: () => support.SupportScreen()),
          ),
          GoRoute(
            path: '/dashboards',
            builder: (context, state) =>
                DeferredPage(load: dashboards.loadLibrary, builder: () => dashboards.DashboardsScreen()),
          ),
          GoRoute(
            path: '/dashboards/:id',
            builder: (context, state) => DeferredPage(
              load: dashboards.loadLibrary,
              builder: () => dashboards.DashboardDetailScreen(dashboardId: state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/documents',
            builder: (context, state) =>
                DeferredPage(load: documents.loadLibrary, builder: () => documents.DocumentsScreen()),
          ),
          GoRoute(
            path: '/documents/:id',
            builder: (context, state) => DeferredPage(
              load: documents.loadLibrary,
              builder: () => documents.DocumentScreen(
                key: ValueKey(state.pathParameters['id']),
                documentId: state.pathParameters['id']!,
              ),
            ),
          ),
          GoRoute(
            path: '/feed',
            builder: (context, state) => const UpdateFeedScreen(),
          ),
          GoRoute(
            path: '/boards/:id',
            builder: (context, state) => BoardScreen(boardId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/items/:id',
            builder: (context, state) => ItemDetailScreen(itemId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/boards-new',
            builder: (context, state) => const CreateBoardScreen(),
          ),
          GoRoute(
            path: '/search',
            builder: (context, state) => const SearchScreen(),
          ),
          GoRoute(
            path: '/members',
            builder: (context, state) => const MembersScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/settings/organisation',
            builder: (context, state) =>
                DeferredPage(load: org_settings.loadLibrary, builder: () => org_settings.OrgSettingsScreen()),
          ),
          GoRoute(
            path: '/settings/security',
            builder: (context, state) => const MySecurityScreen(),
          ),
          GoRoute(
            path: '/admin',
            builder: (context, state) => const AdminConsoleScreen(),
          ),
          GoRoute(
            path: '/admin/:section',
            builder: (context, state) => AdminConsoleScreen(section: state.pathParameters['section']),
          ),
          GoRoute(
            path: '/settings/packs',
            builder: (context, state) => DeferredPage(load: packs.loadLibrary, builder: () => packs.SolutionPacksScreen()),
          ),

          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) => HomeShell(navigationShell: navigationShell),
            branches: [
              StatefulShellBranch(routes: [
                GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: '/my-work', builder: (context, state) => const MyWorkScreen()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(path: '/more', builder: (context, state) => const MoreScreen()),
              ]),
            ],
          ),
        ],
      ),
    ],
  );
});
