import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/widgets/delivery_task_card.dart';

void main() {
  const responsiveSizes = <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(430, 932),
  ];

  for (final size in responsiveSizes) {
    testWidgets(
      'compact delivery card has no overflow at ${size.width.toInt()} px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: DeliveryTaskCard(
                  key: const ValueKey('responsive_delivery_card'),
                  delivery: DeliveryTask(
                    id: 'responsive-delivery',
                    code: '#RESPONSIVE-2026',
                    status: DeliveryTaskStatus.assigned,
                    rawStatus: 'ASSIGNED',
                    merchantName: 'Supermercado con un nombre muy extenso',
                    customerName: 'Cliente con nombre y apellido extensos',
                    pickup: const DeliveryLocation(
                      address: 'Avenida principal 1234',
                    ),
                    dropoff: const DeliveryLocation(
                      address:
                          'Avenida Mariscal López esquina una calle muy larga',
                    ),
                    itemsCount: 125,
                    currency: 'PYG',
                    distanceKm: 12.8,
                    earningsAmount: 99999999,
                    estimatedDeliveryAt: DateTime.now().add(
                      const Duration(days: 2, hours: 3),
                    ),
                  ),
                  compact: true,
                  onOpenDetails: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        final cardBounds = tester.getRect(
          find.byKey(const ValueKey('responsive_delivery_card')),
        );
        expect(cardBounds.left, greaterThanOrEqualTo(0));
        expect(cardBounds.right, lessThanOrEqualTo(size.width));
        expect(find.text('125 artículos'), findsOneWidget);
        expect(find.byIcon(Icons.schedule_outlined), findsOneWidget);
        expect(find.byIcon(Icons.payments_outlined), findsOneWidget);
      },
    );
  }
}
