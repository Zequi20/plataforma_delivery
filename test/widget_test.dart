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
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';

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
  testWidgets('login shows dashboard and notifications preview', (
    WidgetTester tester,
  ) async {
    final deliveriesRepository = FakeDeliveriesRepository(
      artificialDelay: Duration.zero,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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

    expect(find.text('Y4Pido Repartidor'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('login_email')),
      'courier@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login_password')),
      '1234',
    );
    await tester.tap(find.byKey(const ValueKey('login_button')));
    await tester.pumpAndSettle();

    expect(find.text('Portal repartidor'), findsOneWidget);
    expect(find.textContaining('Hola, Courier'), findsOneWidget);
    expect(find.textContaining('Pizza Norte'), findsOneWidget);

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
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Comercio Stream'), findsOneWidget);

    expect(find.byIcon(Icons.refresh_outlined), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('notifications_preview_button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Últimas notificaciones'), findsOneWidget);
    expect(find.text('Nueva entrega asignada'), findsWidgets);
    expect(find.text('#5000 · Comercio Stream'), findsOneWidget);
    expect(find.text('Ver todas'), findsOneWidget);

    await tester.tap(find.text('Ver todas'));
    await tester.pumpAndSettle();

    expect(find.text('Disponibles'), findsNothing);
    expect(find.text('Notificaciones'), findsOneWidget);
    expect(find.text('Vista preliminar'), findsOneWidget);
    expect(find.textContaining('integración con FCM'), findsOneWidget);
    expect(find.text('Nueva entrega asignada'), findsWidgets);
  });
}
