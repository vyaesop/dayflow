import 'dart:math';

import 'package:dayflow/core/api/api_exception.dart';
import 'package:dayflow/core/theme/theme.dart';
import 'package:dayflow/features/account_security/login_steps.dart';
import 'package:dayflow/features/account_security/my_security_screen.dart';
import 'package:dayflow/features/account_security/security_api.dart';
import 'package:dayflow/features/admin/admin_api.dart';
import 'package:dayflow/features/admin/admin_common.dart';
import 'package:dayflow/features/auth/signup_flow_state.dart';
import 'package:dayflow/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

const desktop = Size(1280, 900);
const phone = Size(390, 844);

class FakeSecurityApi extends AccountSecurityApi {
  final calls = <String, Object?>{};
  bool enabled = false;
  bool ssoAvailable = true;

  @override
  Future<List<SessionInfo>> sessions() async => [
        SessionInfo.fromJson({'id': 's-1', 'current': true, 'authMethod': 'password', 'mfa': false, 'userAgent': 'Mozilla/5.0 (Windows NT 10.0) Chrome/130'}),
        SessionInfo.fromJson({'id': 's-2', 'current': false, 'authMethod': 'otp', 'mfa': false, 'userAgent': 'Dart/3.5 (dart:io)', 'ip': '10.0.0.9'}),
      ];

  @override
  Future<void> revokeSession(String id) async => calls['revokeSession'] = id;

  @override
  Future<int> revokeOthers() async {
    calls['revokeOthers'] = true;
    return 1;
  }

  @override
  Future<TwoFactorStatus> twoFactor() async => TwoFactorStatus(enabled: enabled, recoveryCodesRemaining: enabled ? 10 : 0);

  @override
  Future<TotpEnrollment> enroll() async => (secret: 'JBSWY3DPEHPK3PXP', otpauthUri: 'otpauth://totp/Dayflow:abebe@plan.gov.et?secret=JBSWY3DPEHPK3PXP&issuer=Dayflow');

  @override
  Future<List<String>> enable(String code) async {
    calls['enable'] = code;
    if (code == '000000') throw const ApiException('bad', statusCode: 400, data: {'code': 'invalid_code'});
    enabled = true;
    return ['aaaaa-bbbbb', 'ccccc-ddddd'];
  }

  @override
  Future<void> disable({String? password, String? code}) async => calls['disable'] = {'password': password, 'code': code};

  @override
  Future<TotpEnrollment> loginSetup(String challengeToken) async {
    calls['loginSetup'] = challengeToken;
    return enroll();
  }

  @override
  Future<TwoFactorLoginResult> loginVerify(String challengeToken, String code) async {
    calls['loginVerify'] = {'challengeToken': challengeToken, 'code': code};
    if (code == '111111') throw const ApiException('locked', statusCode: 429, data: {'code': '2fa_locked'});
    return TwoFactorLoginSession(const {'accessToken': 'a', 'refreshToken': 'r'}, challengeToken == 'setup-token' ? ['eeeee-fffff'] : const []);
  }

  @override
  Future<SsoStart> ssoStart(String email, {required String returnTo, required String clientChallenge}) async {
    calls['ssoStart'] = {'email': email, 'returnTo': returnTo, 'clientChallenge': clientChallenge};
    return ssoAvailable
        ? const SsoStart(sso: true, accountName: 'Planning Commission', redirectUrl: 'https://idp.plan.gov.et/authorize?x=1')
        : const SsoStart(sso: false);
  }
}

class MemoryVerifierStore extends SsoVerifierStore {
  String? saved;

  @override
  Future<void> save(String verifier) async => saved = verifier;

  @override
  Future<String?> take() async => saved;
}

Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  required FakeSecurityApi api,
  Size size = desktop,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      accountSecurityApiProvider.overrideWithValue(api),
      adminFileSaverProvider.overrideWithValue((name, bytes, {bool isText = false}) async => FileSaveOutcome.saved),
      ...overrides,
    ],
    child: MaterialApp(
      theme: dayflowLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: screen,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, size) in [('desktop', desktop), ('phone', phone)]) {
    group('my security ($name)', () {
      testWidgets('2FA enrolment: QR and manual key, wrong code, then recovery codes once', (tester) async {
        final api = FakeSecurityApi();
        await pumpScreen(tester, const MySecurityScreen(), api: api, size: size);
        await tapKey(tester, '2fa-enroll');
        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('totp-code')), '000000');
        await tapKey(tester, 'totp-confirm');
        expect(find.text('That code is not right. Try again.'), findsOneWidget);

        await tester.enterText(find.byKey(const ValueKey('totp-code')), '123456');
        await tapKey(tester, 'totp-confirm');
        expect(api.calls['enable'], '123456');
        expect(find.byKey(const ValueKey('recovery-codes')), findsOneWidget);
        expect(find.text('aaaaa-bbbbb'), findsOneWidget);
        await tapKey(tester, 'recovery-done');
        expect(find.byKey(const ValueKey('2fa-enroll-dialog')), findsNothing);
        expect(find.text('10 recovery codes left'), findsOneWidget);
      });

      testWidgets('sessions: this device stays, others can be signed out', (tester) async {
        final api = FakeSecurityApi();
        await pumpScreen(tester, const MySecurityScreen(), api: api, size: size);
        expect(find.text('This device'), findsOneWidget);
        expect(find.byKey(const ValueKey('revoke-s-1')), findsNothing);
        await tapKey(tester, 'revoke-s-2');
        expect(api.calls['revokeSession'], 's-2');
        await tapKey(tester, 'revoke-others');
        await tester.tap(find.byKey(const ValueKey('confirm-action')));
        await tester.pumpAndSettle();
        expect(api.calls['revokeOthers'], isTrue);
      });
    });

    group('login steps ($name)', () {
      testWidgets('SSO: email → IdP opened with a PKCE challenge; the verifier is kept', (tester) async {
        final api = FakeSecurityApi();
        final store = MemoryVerifierStore();
        Uri? opened;
        await pumpScreen(tester, const SsoLoginScreen(), api: api, size: size, overrides: [
          ssoVerifierStoreProvider.overrideWithValue(store),
          ssoLauncherProvider.overrideWithValue((url) async {
            opened = url;
            return true;
          }),
        ]);
        await tester.enterText(find.byKey(const ValueKey('login-sso-email')), 'abebe@plan.gov.et');
        await tapKey(tester, 'login-sso-continue');
        final start = api.calls['ssoStart'] as Map<String, String>;
        expect(start['email'], 'abebe@plan.gov.et');
        expect(start['returnTo'], 'dayflow://sso/callback');
        expect(start['clientChallenge'], pkceChallenge(store.saved!));
        expect(opened.toString(), 'https://idp.plan.gov.et/authorize?x=1');
        expect(find.byKey(const ValueKey('login-sso-opened')), findsOneWidget);
      });

      testWidgets('SSO: an organisation without SSO points to the password login', (tester) async {
        final api = FakeSecurityApi()..ssoAvailable = false;
        await pumpScreen(tester, const SsoLoginScreen(), api: api, size: size, overrides: [
          ssoVerifierStoreProvider.overrideWithValue(MemoryVerifierStore()),
          ssoLauncherProvider.overrideWithValue((url) async => true),
        ]);
        await tester.enterText(find.byKey(const ValueKey('login-sso-email')), 'someone@example.com');
        await tapKey(tester, 'login-sso-continue');
        expect(find.byKey(const ValueKey('login-sso-none')), findsOneWidget);
      });

      testWidgets('SSO callback explains an IdP error', (tester) async {
        await pumpScreen(tester, const SsoCallbackScreen(params: {'error': 'not_provisioned'}), api: FakeSecurityApi(), size: size);
        expect(find.byKey(const ValueKey('sso-callback-error')), findsOneWidget);
        expect(find.textContaining('Ask an admin to add you'), findsOneWidget);
      });

      testWidgets('2FA challenge: code, lockout message, recovery code toggle', (tester) async {
        final api = FakeSecurityApi();
        await pumpScreen(tester, const TwoFactorLoginScreen(), api: api, size: size, overrides: [
          twoFactorChallengeProvider.overrideWith((ref) => const TwoFactorChallenge(challengeToken: 'chal-1', setup: false)),
        ]);
        await tester.enterText(find.byKey(const ValueKey('login-2fa-code')), '111111');
        await tapKey(tester, 'login-2fa-verify');
        expect(api.calls['loginVerify'], {'challengeToken': 'chal-1', 'code': '111111'});
        expect(find.textContaining('Too many wrong codes'), findsOneWidget);
        await tapKey(tester, 'login-2fa-toggle');
        expect(find.text('Recovery code'), findsOneWidget);
      });

      testWidgets('2FA required by the organisation: set up during login, then recovery codes', (tester) async {
        final api = FakeSecurityApi();
        await pumpScreen(tester, const TwoFactorLoginScreen(), api: api, size: size, overrides: [
          twoFactorChallengeProvider.overrideWith((ref) => const TwoFactorChallenge(challengeToken: 'setup-token', setup: true)),
        ]);
        expect(api.calls['loginSetup'], 'setup-token');
        expect(find.byType(QrImageView), findsOneWidget);
        await tester.enterText(find.byKey(const ValueKey('totp-code')), '654321');
        await tapKey(tester, 'totp-confirm');
        expect(find.byKey(const ValueKey('recovery-codes')), findsOneWidget);
        expect(find.text('eeeee-fffff'), findsOneWidget);
      });
    });
  }

  test('PKCE challenge is base64url(SHA-256(verifier)) without padding', () {
    // RFC 7636 appendix B.
    expect(pkceChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'), 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    final pair = newPkce(Random(1));
    expect(pair.verifier, isNot(contains('=')));
    expect(pair.challenge, pkceChallenge(pair.verifier));
  });

  test('the sign-up flow keeps the email for the SSO screen', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(signupFlowProvider.notifier).start(email: 'a@b.gov', isSignup: false);
    expect(container.read(signupFlowProvider).email, 'a@b.gov');
  });
}
