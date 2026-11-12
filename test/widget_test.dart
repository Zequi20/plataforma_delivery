import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/app/y4pido_repartidor_app.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_update.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';
import 'package:y4pido_repartidor/features/notifications/domain/entities/app_notification.dart';
import 'package:y4pido_repartidor/features/notifications/presentation/viewmodels/notification_center_viewmodel.dart';
import 'helpers/logistics_overrides.dart';

class _FakeDeviceLocationService implements DeviceLocationService {
  const _FakeDeviceLocationService();

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    return DeviceLocationResult(
      latitude: -25.286460,
      longitude: -57.647000,
      accuracyMeters: 8,
      capturedAt: DateTime(2026, 1, 1, 10),
    );
  }
}

void main() {
  testWidgets('login shows dashboard and notifications bottom sheet', (
    WidgetTester tester,
  ) async {
    final deliveriesRepository = FakeDeliveriesRepository(
      artificialDelay: Duration.zero,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...noLogisticsRouteOverrides(),
          authRepositoryProvider.overrideWithValue(
            const FakeAuthRepository(artificialDelay: Duration.zero),
          ),
          deliveriesRepositoryProvider.overrideWithValue(deliveriesRepository),
          deviceLocationServiceProvider.overrideWithValue(
            const _FakeDeviceLocationService(),
          ),
        ],
        child: const Y4PidoRepartidorApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Múltiple El Ponce'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('login_email')),
      'courier@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login_password')),
      '12345678',
    );
    await tester.tap(find.byKey(const ValueKey('login_button')));
    await tester.pumpAndSettle();

    expect(find.text('El Ponce driver'), findsOneWidget);
    expect(find.textContaining('Hola, Courier'), findsOneWidget);
    expect(find.textContaining('Pizza Norte'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(
        find.byKey(const ValueKey('notifications_preview_button')),
      ),
    );

    deliveriesRepository.emitDeliveryUpdate(
      const DeliveryTask(
        id: 'o_5000',
        code: '#5000',
        status: DeliveryTaskStatus.assigned,
        merchantName: 'Comercio Stream',
        customerName: 'Cliente Stream',
        pickup: DeliveryLocation(address: 'Av. Streaming 123'),
        dropoff: DeliveryLocation(address: 'Destino 456'),
        itemsCount: 1,
        currency: 'PYG',
        version: 1,
      ),
      kind: DeliveryUpdateKind.assigned,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Comercio Stream'), findsOneWidget);
    expect(container.read(notificationCenterProvider), hasLength(1));
    expect(
      container.read(notificationCenterProvider).single.title,
      'Nueva entrega asignada',
    );
    expect(
      container.read(notificationCenterProvider).single.body,
      'Pedido #5000 de Comercio Stream. '
      'Tienes una nueva entrega. Revisa los detalles para comenzar.',
    );
    container.read(notificationCenterProvider.notifier).clear();

    final now = DateTime.now();
    for (var index = 0; index < 7; index++) {
      container
          .read(notificationCenterProvider.notifier)
          .add(
            AppNotification(
              id: 'n$index',
              title: 'Aviso de entrega ${index + 1}',
              body: 'Pedido #${5000 + index} asignado por FCM',
              receivedAt: now.subtract(Duration(minutes: index)),
              source: 'order.assigned',
            ),
          );
    }
    await tester.pump();

    expect(find.byIcon(Icons.refresh_outlined), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('notifications_preview_button')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Notificaciones'), findsOneWidget);
    expect(find.text('Aviso de entrega 1'), findsOneWidget);
    expect(find.text('Aviso de entrega 5'), findsOneWidget);
    expect(find.text('Aviso de entrega 6'), findsNothing);
    expect(
      find.byKey(const ValueKey('view_all_notifications_button')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('view_all_notifications_button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Disponibles'), findsNothing);
    expect(find.text('Notificaciones'), findsOneWidget);
    expect(find.text('Todas las notificaciones'), findsOneWidget);
    expect(find.text('Vista preliminar'), findsNothing);
    await tester.drag(
      find.byKey(const ValueKey('notifications_list')),
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification_item_n6')), findsOneWidget);
  });
}
