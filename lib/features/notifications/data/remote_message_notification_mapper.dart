import 'package:firebase_messaging/firebase_messaging.dart';

import '../domain/entities/app_notification.dart';
import '../domain/notification_identity.dart';

AppNotification? appNotificationFromRemoteMessage(RemoteMessage message) {
  final title =
      _readText(message.notification?.title) ??
      _readText(message.data['title']);
  final body =
      _readText(message.notification?.body) ?? _readText(message.data['body']);

  if (title == null && body == null) return null;

  final receivedAt = (message.sentTime ?? DateTime.now()).toLocal();
  final source =
      _readText(message.data['template']) ??
      _readText(message.data['source']) ??
      _readText(message.data['type']);
  final orderId =
      _readText(message.data['orderId']) ?? _readText(message.data['order_id']);
  final assignmentId =
      isCourierAssignmentNotification(source) && orderId != null
      ? courierAssignmentNotificationId(orderId)
      : null;
  final explicitId =
      _readText(message.data['notificationId']) ??
      _readText(message.data['notification_id']) ??
      _readText(message.data['id']) ??
      assignmentId ??
      _readText(message.messageId);
  final resolvedTitle = title ?? 'Nueva notificación';
  final resolvedBody = body ?? '';

  return AppNotification(
    id:
        explicitId ??
        '${receivedAt.microsecondsSinceEpoch}_${resolvedTitle.hashCode}_${resolvedBody.hashCode}',
    title: resolvedTitle,
    body: resolvedBody,
    receivedAt: receivedAt,
    source: source,
  );
}

String? _readText(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
