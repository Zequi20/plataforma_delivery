import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/notifications/data/notification_device_service.dart';

void main() {
  test('synchronizes refresh and logout with the detected platform', () async {
    final refresh = StreamController<String>.broadcast();
    final requests = <RequestOptions>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(
              Response<Object?>(requestOptions: options, statusCode: 200),
            );
          },
        ),
      );
    final service = NotificationDeviceService(
      dio: dio,
      messaging: _FakeMessaging(refresh, 'token-1'),
      platform: notificationPlatformFor(defaultTargetPlatform) ?? 'ios',
    );

    await service.registerForSession('access-1');
    refresh.add('token-2');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await service.unregisterForSession('access-1');

    expect(
      requests.first.data,
      containsPair(
        'platform',
        notificationPlatformFor(defaultTargetPlatform) ?? 'ios',
      ),
    );
    expect(requests.where((request) => request.method == 'POST').length, 2);
    expect(requests.where((request) => request.method == 'DELETE').length, 2);
    await refresh.close();
  });

  test('maps Android and iOS to backend platform names', () {
    expect(notificationPlatformFor(TargetPlatform.android), 'android');
    expect(notificationPlatformFor(TargetPlatform.iOS), 'ios');
  });
}

class _FakeMessaging implements NotificationMessagingClient {
  _FakeMessaging(this._refresh, this._token);

  final StreamController<String> _refresh;
  final String _token;

  @override
  Future<AuthorizationStatus> requestPermission() async =>
      AuthorizationStatus.authorized;

  @override
  Future<String?> getToken() async => _token;

  @override
  Stream<String> get onTokenRefresh => _refresh.stream;
}
