import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/courier_offer.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_item.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/widgets/courier_offer_overlay.dart';

void main() {
  testWidgets('shows the offer countdown, route and response actions', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    var accepted = false;
    var rejected = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CourierOfferOverlay(
            offer: CourierOffer(
              id: '91',
              orderId: '4501',
              courierId: '73',
              round: 1,
              sequence: 1,
              merchantFavorite: true,
              status: 'PENDING',
              offeredAt: now,
              expiresAt: now.add(const Duration(seconds: 20)),
              order: const DeliveryTask(
                id: '4501',
                code: '#4501',
                status: DeliveryTaskStatus.confirmed,
                merchantName: 'Pizza Norte',
                customerName: 'Lucía',
                pickup: DeliveryLocation(address: 'Av. España 1430'),
                dropoff: DeliveryLocation(address: 'Tte. Vera 826'),
                itemsCount: 3,
                currency: 'PYG',
                items: <DeliveryItem>[
                  DeliveryItem(
                    productId: 'pizza-1',
                    name: 'Pizza grande',
                    quantity: 2,
                    unitPrice: 22500,
                  ),
                  DeliveryItem(
                    productId: 'drink-1',
                    name: 'Bebida',
                    quantity: 1,
                    unitPrice: 15000,
                  ),
                ],
                finalTotal: 60000,
              ),
            ),
            remainingSeconds: 12,
            isResponding: false,
            onAccept: () => accepted = true,
            onReject: () => rejected = true,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('courier_offer_overlay')), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Av. España 1430'), findsOneWidget);
    expect(find.text('Tte. Vera 826'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('courier_offer_order_items_card')),
      findsOneWidget,
    );
    expect(find.text('Pizza grande'), findsOneWidget);
    expect(find.text('Bebida'), findsOneWidget);
    expect(find.text('Precio unitario'), findsNWidgets(2));
    expect(find.text('Subtotal'), findsNWidgets(2));
    expect(find.text('₲ 45.000'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('courier_offer_order_total')))
          .data,
      '₲ 60.000',
    );

    final acceptButton = find.byKey(
      const ValueKey('accept_courier_offer_button'),
    );
    await tester.ensureVisible(acceptButton);
    await tester.tap(acceptButton);
    expect(accepted, isTrue);

    final rejectButton = find.byKey(
      const ValueKey('reject_courier_offer_button'),
    );
    await tester.tap(rejectButton);
    expect(rejected, isTrue);
  });

  testWidgets('shows a pending total for a custom-order offer', (tester) async {
    final now = DateTime.now().toUtc();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CourierOfferOverlay(
            offer: CourierOffer(
              id: '92',
              orderId: '4502',
              courierId: '73',
              round: 1,
              sequence: 1,
              merchantFavorite: false,
              status: 'PENDING',
              offeredAt: now,
              expiresAt: now.add(const Duration(seconds: 20)),
              order: const DeliveryTask(
                id: '4502',
                code: '#4502',
                status: DeliveryTaskStatus.confirmed,
                merchantName: 'Pedido libre',
                customerName: 'Lucía',
                pickup: DeliveryLocation(address: 'Mercado 4'),
                dropoff: DeliveryLocation(address: 'Tte. Vera 826'),
                itemsCount: 1,
                currency: 'PYG',
                isCustom: true,
                productDescription: 'Comprar una cafetera italiana',
                priceStatus: 'PENDING',
              ),
            ),
            remainingSeconds: 12,
            isResponding: false,
            onAccept: () {},
            onReject: () {},
          ),
        ),
      ),
    );

    expect(find.text('Total del pedido'), findsOneWidget);
    expect(find.text('Pendiente de confirmación'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('courier_offer_order_items_card')),
      findsNothing,
    );
  });
}
