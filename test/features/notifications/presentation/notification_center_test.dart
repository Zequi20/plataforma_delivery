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
    expect(notification.title, 'Nueva entrega asignada');
    expect(
      notification.body,
      'Tienes una nueva entrega. Revisa los detalles para comenzar.',
    );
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

  test('maps courier offers without treating PENDING as an order status', () {
    final notification = appNotificationFromRemoteMessage(
      const RemoteMessage(
        messageId: 'offer-push',
        data: <String, dynamic>{
          'template': 'order.offer.courier',
          'offerId': '91',
          'orderId': '4501',
          'status': 'PENDING',
        },
        notification: RemoteNotification(
          title: 'Nuevo pedido disponible',
          body: 'Tienes 20 segundos para responder.',
        ),
      ),
    );

    expect(notification, isNotNull);
    expect(notification!.id, 'order.offer.courier:91');
    expect(notification.title, 'Nuevo pedido disponible');
    expect(
      notification.body,
      'Tienes unos segundos para aceptar o rechazar esta entrega.',
    );
  });

  test('replaces technical delivery states with courier instructions', () {
    const expectedCopies = <String, (String, String)>{
      'ASSIGNED': (
        'Nueva entrega asignada',
        'Tienes una nueva entrega. Revisa los detalles para comenzar.',
      ),
      'PICKED_UP': (
        'Entrega en curso',
        'El pedido ya fue retirado. Continúa hacia la dirección de entrega.',
      ),
      'DELIVERED': (
        'Entrega completada',
        'El pedido fue entregado correctamente.',
      ),
      'CANCELED': (
        'Entrega cancelada',
        'Este pedido ya no debe entregarse. Revisa el detalle para más información.',
      ),
    };

    for (final entry in expectedCopies.entries) {
      final notification = appNotificationFromRemoteMessage(
        RemoteMessage(
          data: <String, dynamic>{
            'template': 'order.status_changed',
            'status': entry.key,
          },
          notification: RemoteNotification(
            title: 'Status: ${entry.key}',
            body: 'Order status changed to ${entry.key}',
          ),
        ),
      );

      expect(notification, isNotNull);
      expect(notification!.title, entry.value.$1);
      expect(notification.body, entry.value.$2);
    }
  });

  test('never exposes an unknown backend status to the courier', () {
    final notification = appNotificationFromRemoteMessage(
      const RemoteMessage(
        data: <String, dynamic>{
          'template': 'order.status_changed',
          'delivery_status': 'WAITING_FOR_DRONE',
        },
        notification: RemoteNotification(
          title: 'Status: WAITING_FOR_DRONE',
          body: 'Order status changed to WAITING_FOR_DRONE',
        ),
      ),
    );

    expect(notification, isNotNull);
    expect(notification!.title, 'Hay novedades sobre una entrega');
    expect(
      notification.body,
      'Una entrega recibió una actualización. Revisa los detalles para obtener más información.',
    );
    expect(
      '${notification.title} ${notification.body}',
      isNot(contains('WAITING_FOR_DRONE')),
    );
  });

  test('filters technical copy without a structured status field', () {
    final notification = appNotificationFromRemoteMessage(
      const RemoteMessage(
        data: <String, dynamic>{'template': 'manual.test'},
        notification: RemoteNotification(
          title: 'ORDER_ACCEPTED',
          body: 'Status: ORDER_ACCEPTED',
        ),
      ),
    );

    expect(notification, isNotNull);
    expect(notification!.title, 'Hay novedades sobre una entrega');
    expect(
      notification.body,
      'Una entrega recibió una actualización. Revisa los detalles para obtener más información.',
    );
  });

  test('filters untranslated pickup and checkout copy', () {
    for (final copy in const <(String, String)>[
      ('Pickup ready', 'The order is ready for pickup'),
      ('Checkout', 'Continue to checkout'),
    ]) {
      final notification = appNotificationFromRemoteMessage(
        RemoteMessage(
          data: const <String, dynamic>{'template': 'manual.test'},
          notification: RemoteNotification(title: copy.$1, body: copy.$2),
        ),
      );

      expect(notification, isNotNull);
      expect(notification!.title, 'Hay novedades sobre una entrega');
      expect(
        notification.body,
        'Una entrega recibió una actualización. Revisa los detalles para obtener más información.',
      );
    }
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
