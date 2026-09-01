import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/courier_offer.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';

void main() {
  test(
    'accepting the current offer closes it and adds the assigned delivery',
    () async {
      final now = DateTime.now().toUtc();
      final repository = FakeDeliveriesRepository(
        artificialDelay: Duration.zero,
        currentOffer: CourierOffer(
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
            rawStatus: 'CONFIRMED',
            merchantName: 'Pizza Norte',
            customerName: 'Lucía',
            pickup: DeliveryLocation(address: 'Av. España 1430'),
            dropoff: DeliveryLocation(address: 'Tte. Vera 826'),
            itemsCount: 1,
            currency: 'PYG',
            version: 1,
          ),
        ),
      );
      final container = ProviderContainer(
        overrides: <Override>[
          deliveriesRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        courierDashboardViewModelProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      final initial = await container.read(
        courierDashboardViewModelProvider.future,
      );
      expect(initial.currentOffer?.id, '91');
      expect(initial.offerRemainingSeconds, inInclusiveRange(19, 20));

      await container
          .read(courierDashboardViewModelProvider.notifier)
          .acceptCurrentOffer();

      final updated = container
          .read(courierDashboardViewModelProvider)
          .requireValue;
      expect(updated.currentOffer, isNull);
      expect(
        updated.snapshot.assignedDeliveries.any((item) => item.id == '4501'),
        isTrue,
      );
      expect(updated.noticeMessage, contains('Aceptaste'));
    },
  );
}
