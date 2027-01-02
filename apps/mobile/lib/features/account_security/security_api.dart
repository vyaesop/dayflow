import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../admin/admin_api.dart';

/// Personal security (docs/api/security.md "Me") and the extra login steps:
/// SSO hand-off with PKCE and the 2FA challenge / setup-during-login.

class TwoFactorStatus {
  const TwoFactorStatus({required this.enabled, this.enabledAt, this.recoveryCodesRemaining = 0});

  final bool enabled;
  final DateTime? enabledAt;
  final int recoveryCodesRemaining;

  factory TwoFactorStatus.fromJson(Map<String, dynamic> json) => TwoFactorStatus(
        enabled: json['enabled'] as bool? ?? false,
        enabledAt: DateTime.tryParse(json['enabledAt'] as String? ?? '')?.toLocal(),
        recoveryCodesRemaining: (json['recoveryCodesRemaining'] as num?)?.toInt() ?? 0,
      );
}

typedef TotpEnrollment = ({String secret, String otpauthUri});

/// What `/auth/sso/start` answered.
class SsoStart {
  const SsoStart({required this.sso, this.accountName, this.enforced = false, this.redirectUrl});

  final bool sso;
  final String? accountName;
  final bool enforced;
  final String? redirectUrl;
}

/// A finished second-factor login: a session payload, or an account choice.
sealed class TwoFactorLoginResult {
  const TwoFactorLoginResult();
}

class TwoFactorLoginSession extends TwoFactorLoginResult {
  const TwoFactorLoginSession(this.session, this.recoveryCodes);
  final Map<String, dynamic> session;

  /// Only after setup-during-login: shown once.
  final List<String> recoveryCodes;
}

class TwoFactorLoginChoose extends TwoFactorLoginResult {
  const TwoFactorLoginChoose(this.selectToken, this.accounts);
  final String selectToken;
  final List<Map<String, dynamic>> accounts;
}

List<String> _codes(Object? v) => (v as List<dynamic>? ?? const []).map((e) => '$e').toList();

class AccountSecurityApi {
  const AccountSecurityApi();

  ApiClient get _api => ApiClient.instance;

  Future<List<SessionInfo>> sessions() async =>
      (await _api.getList('/me/sessions')).map((s) => SessionInfo.fromJson(s as Map<String, dynamic>)).toList();
  Future<void> revokeSession(String id) => _api.delete('/me/sessions/$id');
  Future<int> revokeOthers() async => ((await _api.post('/me/sessions/revoke-others'))['revoked'] as num?)?.toInt() ?? 0;

  Future<TwoFactorStatus> twoFactor() async => TwoFactorStatus.fromJson(await _api.get('/me/2fa'));
  Future<TotpEnrollment> enroll() async {
    final json = await _api.post('/me/2fa/enroll');
    return (secret: json['secret'] as String? ?? '', otpauthUri: json['otpauthUri'] as String? ?? '');
  }

  Future<List<String>> enable(String code) async => _codes((await _api.post('/me/2fa/enable', body: {'code': code}))['recoveryCodes']);
  Future<void> disable({String? password, String? code}) => _api.post('/me/2fa/disable', body: {'password': ?password, 'code': ?code});
  Future<List<String>> regenerateCodes(String code) async =>
      _codes((await _api.post('/me/2fa/recovery-codes', body: {'code': code}))['recoveryCodes']);

  // Login steps (no session yet).
  Future<TotpEnrollment> loginSetup(String challengeToken) async {
    final json = await _api.post('/auth/login/2fa/setup', body: {'challengeToken': challengeToken}, noAuth: true);
    return (secret: json['secret'] as String? ?? '', otpauthUri: json['otpauthUri'] as String? ?? '');
  }

  Future<TwoFactorLoginResult> loginVerify(String challengeToken, String code) async {
    final json = await _api.post('/auth/login/2fa', body: {'challengeToken': challengeToken, 'code': code}, noAuth: true);
    if (json['status'] == 'choose') {
      return TwoFactorLoginChoose(
        json['selectToken'] as String,
        (json['accounts'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>(),
      );
    }
    return TwoFactorLoginSession((json['session'] as Map<String, dynamic>?) ?? json, _codes(json['recoveryCodes']));
  }

  Future<SsoStart> ssoStart(String email, {required String returnTo, required String clientChallenge}) async {
    final json = await _api.post('/auth/sso/start',
        body: {'email': email, 'returnTo': returnTo, 'clientChallenge': clientChallenge}, noAuth: true);
    return SsoStart(
      sso: json['sso'] == true,
      accountName: json['accountName'] as String?,
      enforced: json['enforced'] == true,
      redirectUrl: json['redirectUrl'] as String?,
    );
  }

  Future<Map<String, dynamic>> ssoExchange(String code, String? codeVerifier) =>
      _api.post('/auth/sso/exchange', body: {'code': code, 'codeVerifier': ?codeVerifier}, noAuth: true);
}

final accountSecurityApiProvider = Provider<AccountSecurityApi>((ref) => const AccountSecurityApi());

// ------------------------------------------------------------------------ SSO

/// Where the IdP sends the browser back: the app's scheme on devices, this
/// web app's `/#/sso/callback` on the web, since it uses hash URLs (the
/// server's SSO_RETURN_URLS must hold `<origin>/#/sso/`).
String ssoReturnUrl() => kIsWeb ? '${Uri.base.origin}/#/sso/callback' : 'dayflow://sso/callback';

/// PKCE pair: a random verifier the app keeps and `base64url(SHA-256(verifier))`.
({String verifier, String challenge}) newPkce([Random? random]) {
  final rnd = random ?? Random.secure();
  final verifier = base64Url.encode(List<int>.generate(32, (_) => rnd.nextInt(256))).replaceAll('=', '');
  return (verifier: verifier, challenge: pkceChallenge(verifier));
}

String pkceChallenge(String verifier) => base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');

/// Keeps the PKCE verifier across the browser round trip (the web app reloads).
class SsoVerifierStore {
  const SsoVerifierStore([this._key = 'sso_code_verifier']);

  final String _key;

  Future<void> save(String verifier) async {
    try {
      await const FlutterSecureStorage().write(key: _key, value: verifier);
    } catch (_) {}
  }

  /// Reads and forgets the verifier (it is good for one exchange).
  Future<String?> take() async {
    try {
      final v = await const FlutterSecureStorage().read(key: _key);
      await const FlutterSecureStorage().delete(key: _key);
      return v;
    } catch (_) {
      return null;
    }
  }
}

final ssoVerifierStoreProvider = Provider<SsoVerifierStore>((ref) => const SsoVerifierStore());

/// Opens the IdP: the system browser on devices, the same tab on the web.
final ssoLauncherProvider = Provider<Future<bool> Function(Uri url)>(
  (ref) => (url) => launchUrl(url, mode: LaunchMode.externalApplication, webOnlyWindowName: '_self'),
);
