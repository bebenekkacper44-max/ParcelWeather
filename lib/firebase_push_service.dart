import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
const firebaseMessagingSenderId = String.fromEnvironment(
  'FIREBASE_MESSAGING_SENDER_ID',
);
const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

class FirebasePushService {
  FirebaseMessaging? _messaging;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenSubscription;
  Completer<String>? _tokenCompleter;
  String? _registeredToken;

  bool get isConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseMessagingSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  bool get isReady => _messaging != null;

  Future<void> initialize({
    required void Function(RemoteMessage message) onMessage,
    required void Function(String token) onToken,
  }) async {
    if (!Platform.isAndroid || !isConfigured || _messaging != null) return;
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: firebaseApiKey,
          appId: firebaseAppId,
          messagingSenderId: firebaseMessagingSenderId,
          projectId: firebaseProjectId,
        ),
      );
    }
    _messaging = FirebaseMessaging.instance;
    _messageSubscription = FirebaseMessaging.onMessage.listen(onMessage);
    _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      onMessage,
    );
    _tokenSubscription = _messaging!.onRegistered.listen((token) {
      _registeredToken = token;
      if (!(_tokenCompleter?.isCompleted ?? true)) {
        _tokenCompleter!.complete(token);
      }
      onToken(token);
    });
    await _messaging!.register();
  }

  Future<bool> requestPermission() async {
    final messaging = _messaging;
    if (messaging == null) return false;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<String?> token() async {
    if (_registeredToken != null) return _registeredToken;
    final messaging = _messaging;
    if (messaging == null) return null;
    final completer = Completer<String>();
    _tokenCompleter = completer;
    try {
      await messaging.register();
      return await completer.future.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      return null;
    } finally {
      _tokenCompleter = null;
    }
  }

  Future<String> timezoneIdentifier() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  Future<void> dispose() async {
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenSubscription?.cancel();
  }
}
