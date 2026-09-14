import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/dio_provider.dart';
import 'firebase_bootstrap.dart';

abstract interface class NotificationDeviceRegistrar {
  Future<void> registerForSession(String accessToken);
  Future<void> unregisterForSession(String accessToken);
  void clearLocalSession();
}

abstract interface class NotificationMessagingClient {
  Future<AuthorizationStatus> requestPermission();
  Future<String?> getToken();
  Stream<String> get onTokenRefresh;
}

class FirebaseNotificationMessagingClient
    implements NotificationMessagingClient {
  FirebaseNotificationMessagingClient(this._messaging);

  final FirebaseMessaging _messaging;

  @override
  Future<AuthorizationStatus> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return settings.authorizationStatus;
  }

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;
}

String? notificationPlatformFor(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android => 'android',
  TargetPlatform.iOS => 'ios',
  _ => null,
};

String? get currentNotificationPlatform =>
    kIsWeb ? null : notificationPlatformFor(defaultTargetPlatform);

final notificationDeviceServiceProvider = Provider<NotificationDeviceRegistrar>(
  (ref) {
    NotificationMessagingClient? messaging;
    if (firebaseNotificationsAvailable) {
      try {
        messaging = FirebaseNotificationMessagingClient(
          FirebaseMessaging.instance,
        );
      } catch (error) {
        debugPrint('Firebase Messaging is unavailable: $error');
      }
    }
    final service = NotificationDeviceService(
      dio: ref.read(dioProvider),
      messaging: messaging,
      platform: currentNotificationPlatform,
    );
    ref.onDispose(service.dispose);
    return service;
  },
);

final foregroundNotificationProvider = StreamProvider<RemoteMessage>((ref) {
  if (!firebaseNotificationsAvailable) return const Stream.empty();
  try {
    return FirebaseMessaging.onMessage;
  } catch (error) {
    debugPrint('Unable to listen for foreground FCM messages: $error');
    return const Stream.empty();
  }
});

class NotificationDeviceService implements NotificationDeviceRegistrar {
  NotificationDeviceService({
    required Dio dio,
    required NotificationMessagingClient? messaging,
    required String? platform,
    this.baseUrl = AppEnv.notifyBaseUrl,
  }) : _dio = dio,
       _messaging = messaging,
       _platform = platform;

  final Dio _dio;
  final NotificationMessagingClient? _messaging;
  final String? _platform;
  final String baseUrl;

  StreamSubscription<String>? _tokenRefreshSubscription;
  String? _accessToken;
  String? _registeredToken;

  @override
  Future<void> registerForSession(String accessToken) async {
    final normalizedAccessToken = accessToken.trim();
    if (normalizedAccessToken.isEmpty) return;

    _accessToken = normalizedAccessToken;
    final messaging = _messaging;
    final platform = _platform;
    if (messaging == null || platform == null) {
      debugPrint('FCM device registration is disabled on this platform.');
      return;
    }
    _listenForTokenRefresh();

    try {
      final authorizationStatus = await messaging.requestPermission();
      if (authorizationStatus == AuthorizationStatus.denied) {
        debugPrint(
          'FCM notification permission is not granted; synchronizing token anyway.',
        );
      }

      final token = await messaging.getToken();
      if (token == null || token.isEmpty) {
        debugPrint('FCM did not return a registration token.');
        return;
      }

      await _registerTokenSafely(
        token: token,
        accessToken: normalizedAccessToken,
      );
    } catch (error) {
      debugPrint('Unable to initialize FCM device registration: $error');
    }
  }

  @override
  Future<void> unregisterForSession(String accessToken) async {
    final normalizedAccessToken = accessToken.trim();
    _accessToken = null;

    try {
      final token = _registeredToken ?? await _messaging?.getToken();
      if (token == null || token.isEmpty || normalizedAccessToken.isEmpty) {
        return;
      }

      await _deleteToken(token: token, accessToken: normalizedAccessToken);
      if (_registeredToken == token) {
        _registeredToken = null;
      }
    } catch (error) {
      debugPrint('Unable to unregister FCM device: $error');
    } finally {
      await _cancelTokenRefreshListener();
    }
  }

  @override
  void clearLocalSession() {
    _accessToken = null;
    _registeredToken = null;
    unawaited(_cancelTokenRefreshListener());
  }

  void dispose() {
    unawaited(_cancelTokenRefreshListener());
    _accessToken = null;
  }

  void _listenForTokenRefresh() {
    final messaging = _messaging;
    if (_tokenRefreshSubscription != null || messaging == null) return;

    _tokenRefreshSubscription = messaging.onTokenRefresh.listen(
      (token) {
        final accessToken = _accessToken;
        if (accessToken == null || accessToken.isEmpty || token.isEmpty) {
          return;
        }
        unawaited(_registerTokenSafely(token: token, accessToken: accessToken));
      },
      onError: (Object error) {
        debugPrint('Unable to refresh FCM token: $error');
      },
    );
  }

  Future<void> _registerTokenSafely({
    required String token,
    required String accessToken,
  }) async {
    try {
      final previousToken = _registeredToken;
      await _dio.post<Object?>(
        '$baseUrl/devices/register',
        data: <String, String>{'fcmToken': token, 'platform': _platform!},
        options: _authorizedOptions(accessToken),
      );

      if (_accessToken != accessToken) {
        await _deleteToken(token: token, accessToken: accessToken);
        return;
      }

      _registeredToken = token;

      if (previousToken != null && previousToken != token) {
        await _deleteToken(token: previousToken, accessToken: accessToken);
      }
    } catch (error) {
      debugPrint('Unable to synchronize FCM token with notify-svc: $error');
    }
  }

  Future<void> _cancelTokenRefreshListener() async {
    final subscription = _tokenRefreshSubscription;
    _tokenRefreshSubscription = null;
    await subscription?.cancel();
  }

  Future<void> _deleteToken({
    required String token,
    required String accessToken,
  }) {
    final encodedToken = Uri.encodeComponent(token);
    return _dio.delete<Object?>(
      '$baseUrl/devices/$encodedToken',
      options: _authorizedOptions(accessToken),
    );
  }

  Options _authorizedOptions(String accessToken) {
    return Options(
      headers: <String, String>{
        'Accept': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      sendTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
    );
  }
}
