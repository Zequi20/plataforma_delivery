import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_item.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/pages/courier_shell_page.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/widgets/delivery_order_items_card.dart';
import '../../../helpers/logistics_overrides.dart';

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
          ...noLogisticsRouteOverrides(),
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
    expect(find.text('SKU: PIZ-GRA'), findsOneWidget);
    expect(find.text('SKU: BEB-15'), findsOneWidget);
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

  testWidgets(
    'calculates subtotals and handles long product data without a SKU',
    (tester) async {
      const longName =
          'Combo familiar de hamburguesa clásica con acompañamiento especial';
      const delivery = DeliveryTask(
        id: 'order-1',
        code: '#1',
        status: DeliveryTaskStatus.assigned,
        merchantName: 'Comercio',
        customerName: 'Cliente',
        pickup: DeliveryLocation(address: 'Origen'),
        dropoff: DeliveryLocation(address: 'Destino'),
        itemsCount: 2,
        currency: 'PYG',
        items: <DeliveryItem>[
          DeliveryItem(
            productId: 'product-1',
            name: longName,
            quantity: 12,
            unitPrice: 1250000,
          ),
          DeliveryItem(
            productId: 'product-2',
            name: 'Agua mineral',
            sku: 'CODIGO-DE-PRODUCTO-MUY-LARGO-1234567890',
            quantity: 1,
            unitPrice: 5000,
          ),
        ],
        finalTotal: 15005000,
      );

      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DeliveryOrderItemsCard(delivery: delivery),
            ),
          ),
        ),
      );

      expect(find.text(longName), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('₲ 1.250.000'), findsOneWidget);
      expect(find.text('₲ 15.000.000'), findsOneWidget);
      expect(find.text('₲ 5.000'), findsNWidgets(2));
      expect(
        find.text('SKU: CODIGO-DE-PRODUCTO-MUY-LARGO-1234567890'),
        findsOneWidget,
      );
      expect(find.textContaining('product-1'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
