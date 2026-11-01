import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/client_identity.dart';

/// Persists the session tokens in platform secure storage
/// (Keychain / Keystore / encrypted prefs / WebCrypto-backed storage on web).
class TokenStore {
  TokenStore._();
  static final instance = TokenStore._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _kAccess = 'dayflow.accessToken';
  static const _kRefresh = 'dayflow.refreshToken';
  static const _kPendingInvite = 'dayflow.pendingInvite';

  String? _accessToken;

  String? get accessToken => _accessToken;

  Future<String?> readRefreshToken() => _storage.read(key: _kRefresh);

  /// An invite token from a deep link that arrived before sign-in; it
  /// survives an app restart so the invitation is not lost mid-signup.
  Future<String?> readPendingInvite() => _storage.read(key: _kPendingInvite);

  Future<void> savePendingInvite(String token) => _storage.write(key: _kPendingInvite, value: token);

  Future<void> clearPendingInvite() => _storage.delete(key: _kPendingInvite);

  Future<void> save({required String accessToken, required String refreshToken}) async {
    _accessToken = accessToken;
    await _storage.write(key: _kAccess, value: accessToken);
    await _storage.write(key: _kRefresh, value: refreshToken);
  }

  Future<void> restore() async {
    // Startup is the one place every launch passes through before its first
    // authenticated request, so the client id is settled here too.
    await ClientIdentity.instance.load();
    _accessToken = await _storage.read(key: _kAccess);
  }

  Future<void> clear() async {
    _accessToken = null;
    await _storage.delete(key: _kAccess);
    await _storage.delete(key: _kRefresh);
  }
}
