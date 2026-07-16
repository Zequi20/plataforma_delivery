import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/notifications/data/remote_message_notification_mapper.dart';
import 'package:y4pido_repartidor/features/notifications/domain/entities/app_notification.dart';
import 'package:y4pido_repartidor/features/notifications/presentation/viewmodels/notification_center_viewmodel.dart';

void main() {
  test('maps an FCM payload into a courier notification', () {
    final sentAt = DateTime.utc(2026, 7, 15, 12, 30);
    final notification = appNotificationFromRemoteMessage(
      RemoteMessage(
        messageId: 'courier-notification-1',
        sentTime: sentAt,
        data: const <String, dynamic>{'template': 'order.assigned'},
        notification: const RemoteNotification(
          title: 'Nueva entrega',
          body: 'Se te asignó el pedido #4500.',
        ),
      ),
    );

    expect(notification, isNotNull);
    expect(notification!.id, 'courier-notification-1');
    expect(notification.title, 'Nueva entrega');
    expect(notification.body, 'Se te asignó el pedido #4500.');
    expect(notification.source, 'order.assigned');
    expect(notification.isRead, isFalse);
  });

  test('deduplicates courier assignment messages by order', () {
    final notification = appNotificationFromRemoteMessage(
      const RemoteMessage(
        messageId: 'fcm-message-id',
        data: <String, dynamic>{
          'template': 'order.assigned.courier',
          'orderId': '4500',
          'title': 'Nuevo pedido asignado',
          'body': 'Se te asignó un pedido.',
        },
      ),
    );

    expect(notification, isNotNull);
    expect(notification!.id, 'order.assigned.courier:4500');
  });

  test('keeps all notifications ordered and deduplicated', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(notificationCenterProvider.notifier);
    final now = DateTime(2026, 7, 15, 12);

    notifier.add(
      AppNotification(
        id: 'old',
        title: 'Anterior',
        body: 'Primera versión',
        receivedAt: now.subtract(const Duration(hours: 1)),
      ),
    );
    notifier.add(
      AppNotification(
        id: 'new',
        title: 'Reciente',
        body: 'La más reciente',
        receivedAt: now,
      ),
    );
    notifier.add(
      AppNotification(
        id: 'old',
        title: 'Anterior actualizada',
        body: 'No debe duplicarse',
        receivedAt: now.subtract(const Duration(minutes: 30)),
      ),
    );

    final notifications = container.read(notificationCenterProvider);
    expect(notifications, hasLength(2));
    expect(notifications.map((item) => item.id), <String>['new', 'old']);
    expect(notifications.last.title, 'Anterior actualizada');

    notifier.markAllAsRead();
    expect(
      container.read(notificationCenterProvider).every((item) => item.isRead),
      isTrue,
    );
  });
}
