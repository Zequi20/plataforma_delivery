import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/courier_offer.dart';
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
                itemsCount: 2,
                currency: 'PYG',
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
}
