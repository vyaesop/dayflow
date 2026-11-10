import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Identifies this running copy of the app to the API.
///
/// Sent as `X-Client-Id` on every request and as `clientId` in the realtime
/// auth frame, so the server can skip exactly the connection that made a
/// change when it fans the change out — while the same user's other devices
/// and tabs still receive it.
///
/// The id is `<install>.<launch>`: a per-install part kept in secure storage
/// (stable across restarts, handy when reading server logs) plus a per-launch
/// part, because browser tabs share storage and two tabs must never look like
/// the same connection.
class ClientIdentity {
  ClientIdentity._();
  static final instance = ClientIdentity._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _kInstall = 'dayflow.installId';

  final String _launch = randomToken(6);
  String _install = randomToken(8);
  bool _loaded = false;

  /// The id to send. Stable for the lifetime of this process once [load]ed.
  String get id => '$_install.$_launch';

  /// Reads (or creates) the per-install part. Call once at startup, before
  /// the first authenticated request; failures keep the in-memory id.
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final stored = await _storage.read(key: _kInstall);
      if (stored != null && RegExp(r'^[a-z0-9]{4,32}$').hasMatch(stored)) {
        _install = stored;
      } else {
        await _storage.write(key: _kInstall, value: _install);
      }
    } catch (_) {
      // No secure storage (tests, unsupported platform): a per-launch id still works.
    }
  }

  /// Lowercase alphanumeric token of [length] characters from a secure RNG.
  static String randomToken(int length) {
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return List.generate(length, (_) => alphabet[random.nextInt(alphabet.length)]).join();
  }
}
