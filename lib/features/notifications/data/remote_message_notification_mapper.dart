import 'package:firebase_messaging/firebase_messaging.dart';

import '../domain/entities/app_notification.dart';

AppNotification? appNotificationFromRemoteMessage(RemoteMessage message) {
  final title =
      _readText(message.notification?.title) ??
      _readText(message.data['title']);
  final body =
      _readText(message.notification?.body) ?? _readText(message.data['body']);

  if (title == null && body == null) return null;

  final receivedAt = (message.sentTime ?? DateTime.now()).toLocal();
  final explicitId =
      _readText(message.messageId) ??
      _readText(message.data['notificationId']) ??
      _readText(message.data['notification_id']) ??
      _readText(message.data['id']);
  final resolvedTitle = title ?? 'Nueva notificación';
  final resolvedBody = body ?? '';

  return AppNotification(
    id:
        explicitId ??
        '${receivedAt.microsecondsSinceEpoch}_${resolvedTitle.hashCode}_${resolvedBody.hashCode}',
    title: resolvedTitle,
    body: resolvedBody,
    receivedAt: receivedAt,
    source:
        _readText(message.data['template']) ??
        _readText(message.data['source']) ??
        _readText(message.data['type']),
  );
}

String? _readText(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
