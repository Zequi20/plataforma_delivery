import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/dio_provider.dart';

final notificationDeviceServiceProvider = Provider<NotificationDeviceService>((
  ref,
) {
  final service = NotificationDeviceService(
    dio: ref.read(dioProvider),
    messaging: FirebaseMessaging.instance,
  );
  ref.onDispose(service.dispose);
  return service;
});

final foregroundNotificationProvider = StreamProvider<RemoteMessage>((ref) {
  return FirebaseMessaging.onMessage;
});

class NotificationDeviceService {
  NotificationDeviceService({
    required Dio dio,
    required FirebaseMessaging messaging,
    this.baseUrl = AppEnv.notifyBaseUrl,
  }) : _dio = dio,
       _messaging = messaging;

  final Dio _dio;
  final FirebaseMessaging _messaging;
  final String baseUrl;

  StreamSubscription<String>? _tokenRefreshSubscription;
  String? _accessToken;
  String? _registeredToken;

  Future<void> registerForSession(String accessToken) async {
    final normalizedAccessToken = accessToken.trim();
    if (normalizedAccessToken.isEmpty) return;

    _accessToken = normalizedAccessToken;
    _listenForTokenRefresh();

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('FCM notification permission was denied.');
        return;
      }

      final token = await _messaging.getToken();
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

  Future<void> unregisterForSession(String accessToken) async {
    final normalizedAccessToken = accessToken.trim();
    _accessToken = null;

    try {
      final token = _registeredToken ?? await _messaging.getToken();
      if (token == null || token.isEmpty || normalizedAccessToken.isEmpty) {
        return;
      }

      await _deleteToken(token: token, accessToken: normalizedAccessToken);
      if (_registeredToken == token) {
        _registeredToken = null;
      }
    } catch (error) {
      debugPrint('Unable to unregister FCM device: $error');
    }
  }

  void clearLocalSession() {
    _accessToken = null;
    _registeredToken = null;
  }

  void dispose() {
    unawaited(_tokenRefreshSubscription?.cancel());
    _tokenRefreshSubscription = null;
    _accessToken = null;
  }

  void _listenForTokenRefresh() {
    if (_tokenRefreshSubscription != null) return;

    _tokenRefreshSubscription = _messaging.onTokenRefresh.listen(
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
        data: <String, String>{'fcmToken': token, 'platform': 'android'},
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
