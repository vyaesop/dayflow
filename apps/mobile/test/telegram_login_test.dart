import 'package:dayflow/app/router.dart';
import 'package:dayflow/core/api/api_client.dart';
import 'package:dayflow/core/auth/auth_controller.dart';
import 'package:dayflow/core/auth/auth_repository.dart';
import 'package:dayflow/core/models/models.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/account_security/security_api.dart';
import 'package:dayflow/features/auth/create_account_screen.dart';
import 'package:dayflow/features/auth/otp_screen.dart';
import 'package:dayflow/features/auth/telegram_login.dart';
import 'package:dayflow/features/auth/signup_flow_state.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:dayflow/ui/widgets/df_otp_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(ApiClient.instance);

  final calls = <String, Object?>{};
  bool available = true;
  TelegramResult result = const TelegramNeedsEmail('link-1', 'Abebe Bikila');

  /// Slow on purpose: a login resuming from a deep link must wait for it.
  @override
  Future<Me?> restoreSession() => Future.delayed(const Duration(milliseconds: 300), () => null);

  @override
  Future<bool> telegramAvailable() async => available;

  @override
  Future<Uri> telegramStart({required String returnTo, required String clientChallenge}) async {
    calls['start'] = (returnTo, clientChallenge);
    return Uri.parse('https://oauth.telegram.org/auth?x=1');
  }

  @override
  Future<TelegramResult> telegramExchange(String code, String codeVerifier) async {
    calls['exchange'] = (code, codeVerifier);
    return result;
  }

  @override
  Future<({int resendAfterSec, String? devCode})> requestOtp(String email, {required bool signup}) async {
    calls['otp'] = email;
    return (resendAfterSec: 30, devCode: null);
  }

  @override
  Future<OtpVerifyResult> verifyOtp(String email, String code, {String? telegramToken}) async {
    calls['verify'] = (email, code, telegramToken);
    return const OtpNewUser('signup-1');
  }
}

class MemoryStore extends SsoVerifierStore {
  MemoryStore([this.saved]);
  String? saved;

  @override
  Future<void> save(String verifier) async => saved = verifier;

  @override
  Future<String?> take() async {
    final v = saved;
    saved = null;
    return v;
  }
}

void main() {
  late FakeAuthRepository repo;
  late MemoryStore store;
  Uri? opened;

  setUp(() {
    repo = FakeAuthRepository();
    store = MemoryStore('verifier-1');
    opened = null;
  });

  /// The real router, opened at [location] as a deep link or page reload would.
  Future<ProviderContainer> open(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = location;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      telegramVerifierStoreProvider.overrideWithValue(store),
      ssoLauncherProvider.overrideWithValue((url) async {
        opened = url;
        return true;
      }),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: dayflowLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: ref.watch(routerProvider),
        ),
      ),
    ));
    return container;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a cold start on the callback keeps the code, then links a proven email', (tester) async {
    final container = await open(tester, '/telegram/callback?code=abc');
    await tester.pump(const Duration(milliseconds: 100));
    expect(repo.calls, isEmpty, reason: 'waits for the session restore');
    await settle(tester);
    expect(repo.calls['exchange'], ('abc', 'verifier-1'));

    await tester.enterText(find.byKey(const ValueKey('telegram-email')), 'abebe@example.com');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('telegram-email-continue')));
    await settle(tester);
    expect(find.byType(OtpScreen), findsOneWidget);
    tester.widget<DfOtpInput>(find.byType(DfOtpInput)).onCompleted('123456');
    await settle(tester);
    expect(repo.calls['verify'], ('abebe@example.com', '123456', 'link-1'));
    expect(find.byType(CreateAccountScreen), findsOneWidget);
    expect(find.text('Abebe Bikila'), findsOneWidget);

    // Starting over with plain email must not link the Telegram account.
    container.read(signupFlowProvider.notifier).start(email: 'x@example.com', isSignup: true);
    expect(container.read(signupFlowProvider).telegramToken, isNull);
  });

  testWidgets('several accounts lead to the picker', (tester) async {
    AccountSummary account(String id) => AccountSummary.fromJson({'id': id, 'name': 'Team $id', 'slug': 'team-$id', 'role': 'member'});
    repo.result = TelegramKnownUser('select-1', [account('a'), account('b')]);
    final container = await open(tester, '/telegram/callback?code=abc');
    await settle(tester);
    expect(find.text('team-a'), findsOneWidget);
    expect(container.read(signupFlowProvider).selectToken, 'select-1');
  });

  testWidgets('a cancelled or foreign callback explains itself and exchanges nothing', (tester) async {
    store.saved = null;
    await open(tester, '/telegram/callback?code=abc');
    await settle(tester);
    expect(find.byKey(const ValueKey('telegram-callback-error')), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('the button opens Telegram with a PKCE challenge; Google and Apple are gone', (tester) async {
    final container = await open(tester, '/');
    await settle(tester);
    container.read(routerProvider).go('/auth/email?mode=login');
    await settle(tester);
    expect(find.textContaining('Google'), findsNothing);
    expect(find.textContaining('Apple'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('auth-telegram')));
    await settle(tester);
    expect(repo.calls['start'], ('dayflow:///telegram/callback', pkceChallenge(store.saved!)));
    expect(opened?.host, 'oauth.telegram.org');
    expect(find.byKey(const ValueKey('auth-telegram-note')), findsOneWidget);
  });

  testWidgets('without Telegram on the server only email is offered', (tester) async {
    repo.available = false;
    final container = await open(tester, '/');
    await settle(tester);
    container.read(routerProvider).go('/auth/email?mode=login');
    await settle(tester);
    expect(find.byKey(const ValueKey('auth-telegram')), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });
}
