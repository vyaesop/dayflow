import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// The slice of Firebase Messaging the app uses, so tests can stand in for it.
abstract interface class PushMessaging {
  /// Whether this build and platform can receive push at all.
  bool get isSupported;

  /// `android` or `ios`.
  String get platform;

  /// Asks the system for permission, or just reports it with [ask] false.
  Future<bool> permitted({required bool ask});

  /// Asks for a registration; [registrations] delivers the installation id.
  Future<void> register();

  /// This device's Firebase installation id, on registering and whenever it changes.
  Stream<String> get registrations;

  /// Drops the registration, so nothing more arrives after sign-out.
  Future<void> unregister();

  /// Data of notifications the person tapped, including the one that launched the app.
  Stream<Map<String, dynamic>> get taps;

  /// Fires when a notification arrives while the app is in front.
  Stream<void> get arrivals;
}

/// Firebase configured from build values, so no google-services files are
/// needed and a build without them simply has push switched off:
/// `--dart-define=FIREBASE_API_KEY=… FIREBASE_APP_ID=… FIREBASE_SENDER_ID=… FIREBASE_PROJECT_ID=…`
/// (the app id differs per platform).
class FirebasePushMessaging implements PushMessaging {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  /// Phones only: browsers would need a separate service worker.
  @override
  bool get isSupported =>
      !kIsWeb &&
      (Platform.isAndroid || Platform.isIOS) &&
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _senderId.isNotEmpty &&
      _projectId.isNotEmpty;

  @override
  String get platform => Platform.isIOS ? 'ios' : 'android';

  Future<FirebaseMessaging>? _ready;

  Future<FirebaseMessaging> _messaging() => _ready ??= () async {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: _apiKey,
            appId: _appId,
            messagingSenderId: _senderId,
            projectId: _projectId,
          ),
        );
        return FirebaseMessaging.instance;
      }();

  @override
  Future<bool> permitted({required bool ask}) async {
    final messaging = await _messaging();
    final settings = ask ? await messaging.requestPermission() : await messaging.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  // Registration by installation id, which replaces the deprecated FCM tokens;
  // it is switched on in AndroidManifest.xml and Info.plist.
  @override
  Future<void> register() async => (await _messaging()).register();

  @override
  Future<void> unregister() async => (await _messaging()).unregister();

  @override
  Stream<String> get registrations async* {
    yield* (await _messaging()).onRegistered;
  }

  @override
  Stream<Map<String, dynamic>> get taps async* {
    final launch = await (await _messaging()).getInitialMessage();
    if (launch != null) yield launch.data;
    yield* FirebaseMessaging.onMessageOpenedApp.map((m) => m.data);
  }

  @override
  Stream<void> get arrivals async* {
    await _messaging();
    yield* FirebaseMessaging.onMessage.map((_) {});
  }
}
