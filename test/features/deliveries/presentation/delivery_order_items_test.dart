import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/pages/courier_shell_page.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';

class _FixedLocationService implements DeviceLocationService {
  const _FixedLocationService();

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    return DeviceLocationResult(
      latitude: -25.28646,
      longitude: -57.647,
      capturedAt: DateTime.utc(2026, 8, 26),
    );
  }
}

void main() {
  testWidgets('shows products, quantities, unit prices and total in detail', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deliveriesRepositoryProvider.overrideWithValue(
            FakeDeliveriesRepository(artificialDelay: Duration.zero),
          ),
          deviceLocationServiceProvider.overrideWithValue(
            const _FixedLocationService(),
          ),
        ],
        child: const MaterialApp(home: CourierShellPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pizza Norte').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.byKey(const ValueKey('delivery_order_items_card')),
      findsOneWidget,
    );
    expect(find.text('Productos del pedido'), findsOneWidget);
    expect(find.text('Pizza grande muzzarella'), findsOneWidget);
    expect(find.text('Gaseosa 1,5 L'), findsOneWidget);
    expect(find.text('Cantidad'), findsNWidgets(2));
    expect(find.text('Precio unitario'), findsNWidgets(2));
    expect(find.text('Subtotal'), findsNWidgets(2));
    expect(find.text('₲ 45.000'), findsOneWidget);
    expect(find.text('₲ 90.000'), findsOneWidget);
    expect(find.text('Total del pedido'), findsOneWidget);
    final total = tester.widget<Text>(
      find.byKey(const ValueKey('delivery_order_total')),
    );
    expect(total.data, '₲ 105.000');
  });
}
