import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/app/y4pido_repartidor_app.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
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
  testWidgets('login shows courier dashboard and accepts delivery', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const FakeAuthRepository(artificialDelay: Duration.zero),
          ),
          deliveriesRepositoryProvider.overrideWithValue(
            FakeDeliveriesRepository(artificialDelay: Duration.zero),
          ),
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

    final availableDelivery = find.byKey(const ValueKey('delivery_o_4102'));
    await tester.scrollUntilVisible(
      availableDelivery,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(availableDelivery, findsOneWidget);
    await tester.tap(availableDelivery);
    await tester.pumpAndSettle();

    expect(find.text('Aceptar entrega'), findsWidgets);
    await tester.tap(
      find.byKey(const ValueKey('delivery_detail_primary_action')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Entrega #4102 aceptada.'), findsAtLeastNWidgets(1));
  });
}
