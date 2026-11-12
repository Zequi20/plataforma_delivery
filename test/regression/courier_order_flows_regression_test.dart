import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/courier_offer.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_item.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/pages/courier_shell_page.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';
import '../helpers/logistics_overrides.dart';

class _FixedLocationService implements DeviceLocationService {
  const _FixedLocationService();

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    return DeviceLocationResult(
      latitude: -25.28646,
      longitude: -57.647,
      accuracyMeters: 6,
      capturedAt: DateTime.utc(2026, 9, 1, 12),
    );
  }
}

void main() {
  group('regression de modalidades de pedido', () {
    testWidgets('pedido de catalogo: acepta la oferta y completa la entrega', (
      tester,
    ) async {
      final repository = FakeDeliveriesRepository(
        artificialDelay: Duration.zero,
        currentOffer: _catalogOffer(),
      );
      final container = await _pumpCourierApp(tester, repository);

      expect(
        find.byKey(const ValueKey('courier_offer_overlay')),
        findsOneWidget,
      );
      expect(find.text('#REG-100 · Panaderia Central'), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(
        find.byKey(const ValueKey('courier_offer_order_items_card')),
        findsOneWidget,
      );
      expect(find.text('Pan de campo'), findsOneWidget);
      expect(find.text('Cafe molido'), findsOneWidget);
      expect(find.text('Subtotal'), findsNWidgets(2));
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('courier_offer_order_total')),
            )
            .data,
        '₲ 37.000',
      );

      final acceptButton = find.byKey(
        const ValueKey('accept_courier_offer_button'),
      );
      await _ensureVisible(tester, acceptButton);
      await tester.tap(acceptButton);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('courier_offer_overlay')), findsNothing);
      expect(
        find.byKey(const ValueKey('delivery_reg_catalog')),
        findsOneWidget,
      );
      expect(
        _deliveryFrom(container, 'reg_catalog').status,
        DeliveryTaskStatus.assigned,
      );

      await tester.tap(find.byKey(const ValueKey('delivery_reg_catalog')));
      await tester.pumpAndSettle();

      expect(find.text('Pedido #REG-100'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('delivery_order_items_card')),
        findsOneWidget,
      );
      expect(find.text('Pan de campo'), findsOneWidget);
      expect(find.text('Cafe molido'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('delivery_order_total')))
            .data,
        '₲ 37.000',
      );

      await _tapPrimaryDeliveryAction(tester);

      final pickedUp = _deliveryFrom(container, 'reg_catalog');
      expect(pickedUp.status, DeliveryTaskStatus.pickedUp);
      expect(repository.lastLocationOrderId, 'reg_catalog');
      expect(find.text('Confirmar entrega'), findsOneWidget);

      await _tapPrimaryDeliveryAction(tester);

      expect(
        _deliveryFrom(container, 'reg_catalog').status,
        DeliveryTaskStatus.delivered,
      );
      final finalAction = tester.widget<FilledButton>(
        find.byKey(const ValueKey('delivery_detail_primary_action')),
      );
      expect(finalAction.onPressed, isNull);
      expect(find.text('Entregada'), findsWidgets);
    });

    testWidgets(
      'pedido libre: confirma el precio antes del retiro y completa la entrega',
      (tester) async {
        final repository = FakeDeliveriesRepository(
          artificialDelay: Duration.zero,
          currentOffer: _customOffer(),
        );
        final container = await _pumpCourierApp(tester, repository);

        expect(
          find.byKey(const ValueKey('courier_offer_overlay')),
          findsOneWidget,
        );
        expect(find.text('Encargo'), findsOneWidget);
        expect(find.text('Comprar una cafetera italiana'), findsOneWidget);
        expect(find.text('Total del pedido'), findsOneWidget);
        expect(find.text('Pendiente de confirmación'), findsOneWidget);

        final acceptButton = find.byKey(
          const ValueKey('accept_courier_offer_button'),
        );
        await _ensureVisible(tester, acceptButton);
        await tester.tap(acceptButton);
        await tester.pumpAndSettle();
        final acceptedDelivery = find.byKey(
          const ValueKey('delivery_reg_custom'),
        );
        await _ensureVisible(tester, acceptedDelivery);
        await tester.tap(acceptedDelivery);
        await tester.pumpAndSettle();

        expect(find.text('Pedido libre'), findsWidgets);
        expect(
          find.byKey(const ValueKey('delivery_order_items_card')),
          findsNothing,
        );
        await tester.scrollUntilVisible(
          find.text('Precio final pendiente de confirmación'),
          180,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('delivery_details_list')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pump();
        expect(
          find.text('Precio final pendiente de confirmación'),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('delivery_detail_primary_action')),
              )
              .onPressed,
          isNull,
        );

        final priceButton = find.byKey(
          const ValueKey('open_custom_delivery_price_dialog'),
        );
        await _ensureVisible(tester, priceButton);
        await tester.tap(priceButton);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('confirm_custom_delivery_price')),
        );
        await tester.pump();
        expect(find.text('Ingresa un importe válido.'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('custom_delivery_final_price')),
          '285000',
        );
        await tester.tap(
          find.byKey(const ValueKey('confirm_custom_delivery_price')),
        );
        await tester.pumpAndSettle();

        final confirmed = _deliveryFrom(container, 'reg_custom');
        expect(confirmed.isPriceConfirmed, isTrue);
        expect(confirmed.finalTotal, 285000);
        expect(find.text('Precio confirmado: ₲ 285.000'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('delivery_detail_primary_action')),
              )
              .onPressed,
          isNotNull,
        );

        await _tapPrimaryDeliveryAction(tester);

        expect(
          _deliveryFrom(container, 'reg_custom').status,
          DeliveryTaskStatus.pickedUp,
        );
        expect(repository.lastLocationOrderId, 'reg_custom');

        await _tapPrimaryDeliveryAction(tester);

        expect(
          _deliveryFrom(container, 'reg_custom').status,
          DeliveryTaskStatus.delivered,
        );
        expect(find.text('Entregada'), findsWidgets);
      },
    );

    testWidgets('rechaza una oferta sin crear una entrega asignada', (
      tester,
    ) async {
      final repository = FakeDeliveriesRepository(
        artificialDelay: Duration.zero,
        currentOffer: _catalogOffer(),
      );
      final container = await _pumpCourierApp(tester, repository);

      final rejectButton = find.byKey(
        const ValueKey('reject_courier_offer_button'),
      );
      await _ensureVisible(tester, rejectButton);
      await tester.tap(rejectButton);
      await tester.pumpAndSettle();

      final state = container
          .read(courierDashboardViewModelProvider)
          .requireValue;
      expect(state.currentOffer, isNull);
      expect(
        state.snapshot.assignedDeliveries.any(
          (delivery) => delivery.id == 'reg_catalog',
        ),
        isFalse,
      );
      expect(find.byKey(const ValueKey('courier_offer_overlay')), findsNothing);
      expect(find.byKey(const ValueKey('delivery_reg_catalog')), findsNothing);
    });
  });
}

Future<ProviderContainer> _pumpCourierApp(
  WidgetTester tester,
  FakeDeliveriesRepository repository,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(430, 932);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...noLogisticsRouteOverrides(),
        authRepositoryProvider.overrideWithValue(
          const FakeAuthRepository(artificialDelay: Duration.zero),
        ),
        deliveriesRepositoryProvider.overrideWithValue(repository),
        deviceLocationServiceProvider.overrideWithValue(
          const _FixedLocationService(),
        ),
      ],
      child: const MaterialApp(home: CourierShellPage()),
    ),
  );
  await tester.pumpAndSettle();

  return ProviderScope.containerOf(
    tester.element(find.byType(CourierShellPage)),
  );
}

Future<void> _tapPrimaryDeliveryAction(WidgetTester tester) async {
  final action = find.byKey(const ValueKey('delivery_detail_primary_action'));
  await tester.tap(action);
  await tester.pumpAndSettle();
}

Future<void> _ensureVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.5,
    duration: Duration.zero,
  );
  await tester.pump();
}

DeliveryTask _deliveryFrom(ProviderContainer container, String id) {
  final snapshot = container
      .read(courierDashboardViewModelProvider)
      .requireValue
      .snapshot;
  return <DeliveryTask>[
    ...snapshot.assignedDeliveries,
    ...snapshot.completedDeliveries,
    ...snapshot.cancelledDeliveries,
  ].singleWhere((delivery) => delivery.id == id);
}

CourierOffer _catalogOffer() {
  final now = DateTime.now().toUtc();
  return CourierOffer(
    id: 'offer_catalog',
    orderId: 'reg_catalog',
    courierId: 'courier_regression',
    round: 1,
    sequence: 1,
    merchantFavorite: true,
    status: 'PENDING',
    offeredAt: now,
    expiresAt: now.add(const Duration(minutes: 2)),
    order: DeliveryTask(
      id: 'reg_catalog',
      code: '#REG-100',
      status: DeliveryTaskStatus.confirmed,
      rawStatus: 'CONFIRMED',
      merchantName: 'Panaderia Central',
      customerName: 'Maria Catalogo',
      pickup: const DeliveryLocation(
        address: 'Av. Mariscal Lopez 1000',
        latitude: -25.2901,
        longitude: -57.601,
      ),
      dropoff: const DeliveryLocation(
        address: 'San Martin 500',
        latitude: -25.2802,
        longitude: -57.5802,
      ),
      itemsCount: 2,
      currency: 'PYG',
      items: const <DeliveryItem>[
        DeliveryItem(
          productId: 'bread-1',
          name: 'Pan de campo',
          quantity: 2,
          unitPrice: 6000,
        ),
        DeliveryItem(
          productId: 'coffee-1',
          name: 'Cafe molido',
          quantity: 1,
          unitPrice: 25000,
        ),
      ],
      distanceKm: 3.1,
      earningsAmount: 10000,
      version: 1,
      finalTotal: 37000,
    ),
  );
}

CourierOffer _customOffer() {
  final now = DateTime.now().toUtc();
  return CourierOffer(
    id: 'offer_custom',
    orderId: 'reg_custom',
    courierId: 'courier_regression',
    round: 1,
    sequence: 1,
    merchantFavorite: false,
    status: 'PENDING',
    offeredAt: now,
    expiresAt: now.add(const Duration(minutes: 2)),
    order: const DeliveryTask(
      id: 'reg_custom',
      code: '#REG-200',
      status: DeliveryTaskStatus.confirmed,
      rawStatus: 'CONFIRMED',
      merchantName: 'Mercado 4',
      customerName: 'Carlos Pedido Libre',
      pickup: DeliveryLocation(
        label: 'Lugar A',
        address: 'Mercado 4, local 15',
        latitude: -25.3001,
        longitude: -57.6201,
      ),
      dropoff: DeliveryLocation(
        label: 'Lugar B',
        address: 'Eusebio Ayala 4200',
        latitude: -25.3102,
        longitude: -57.5902,
      ),
      itemsCount: 1,
      currency: 'PYG',
      distanceKm: 5.4,
      earningsAmount: 15000,
      version: 4,
      isCustom: true,
      productDescription: 'Comprar una cafetera italiana',
      contactPhone: '+595981000000',
      estimatedDeliveryCost: 15000,
      priceStatus: 'PENDING',
      notes: 'Llamar si no hay de seis tazas.',
    ),
  );
}
