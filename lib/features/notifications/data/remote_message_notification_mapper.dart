import 'package:firebase_messaging/firebase_messaging.dart';

import '../domain/entities/app_notification.dart';
import '../domain/notification_identity.dart';
import 'notification_copy_resolver.dart';

AppNotification? appNotificationFromRemoteMessage(RemoteMessage message) {
  final title =
      _readText(message.notification?.title) ??
      _readText(message.data['title']);
  final body =
      _readText(message.notification?.body) ?? _readText(message.data['body']);

  final source =
      _readText(message.data['template']) ??
      _readText(message.data['source']) ??
      _readText(message.data['type']);
  final hasStatus = <String>[
    'status',
    'toStatus',
    'to_status',
    'orderStatus',
    'order_status',
    'deliveryStatus',
    'delivery_status',
  ].any((key) => _readText(message.data[key]) != null);
  if (title == null && body == null && source == null && !hasStatus) {
    return null;
  }

  final receivedAt = (message.sentTime ?? DateTime.now()).toLocal();
  final orderId =
      _readText(message.data['orderId']) ?? _readText(message.data['order_id']);
  final assignmentId =
      isCourierAssignmentNotification(source) && orderId != null
      ? courierAssignmentNotificationId(orderId)
      : null;
  final offerId =
      _readText(message.data['offerId']) ?? _readText(message.data['offer_id']);
  final courierOfferId = isCourierOfferNotification(source) && offerId != null
      ? courierOfferNotificationId(offerId)
      : null;
  final explicitId =
      _readText(message.data['notificationId']) ??
      _readText(message.data['notification_id']) ??
      _readText(message.data['id']) ??
      courierOfferId ??
      assignmentId ??
      _readText(message.messageId);
  final copy = resolveFriendlyCourierNotificationCopy(
    source: source,
    data: message.data,
    fallbackTitle: title ?? 'Tienes una novedad',
    fallbackBody: body ?? '',
  );

  return AppNotification(
    id:
        explicitId ??
        '${receivedAt.microsecondsSinceEpoch}_${copy.title.hashCode}_${copy.body.hashCode}',
    title: copy.title,
    body: copy.body,
    receivedAt: receivedAt,
    source: source,
  );
}

String? _readText(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
