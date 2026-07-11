import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';

class _FixedLocationService implements DeviceLocationService {
  const _FixedLocationService(this.location);

  final DeviceLocationResult location;

  @override
  Future<DeviceLocationResult> getCurrentLocation() async => location;
}

void main() {
  test(
    'shares courier location when starting the trip to the customer',
    () async {
      final capturedAt = DateTime.utc(2026, 7, 11, 15, 30);
      final location = DeviceLocationResult(
        latitude: -25.28646,
        longitude: -57.647,
        accuracyMeters: 8.4,
        capturedAt: capturedAt,
      );
      final repository = FakeDeliveriesRepository(
        artificialDelay: Duration.zero,
      );
      final container = ProviderContainer(
        overrides: <Override>[
          deliveriesRepositoryProvider.overrideWithValue(repository),
          deviceLocationServiceProvider.overrideWithValue(
            _FixedLocationService(location),
          ),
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
      final delivery = initial.snapshot.assignedDeliveries.singleWhere(
        (item) => item.id == 'o_4102',
      );
      expect(delivery.status, DeliveryTaskStatus.assigned);

      await container
          .read(courierDashboardViewModelProvider.notifier)
          .advanceDelivery(delivery);

      final state = container
          .read(courierDashboardViewModelProvider)
          .requireValue;
      final updated = state.snapshot.assignedDeliveries.singleWhere(
        (item) => item.id == delivery.id,
      );
      expect(updated.status, DeliveryTaskStatus.pickedUp);
      expect(updated.version, (delivery.version ?? 0) + 1);
      expect(state.lastLocation, same(location));
      expect(repository.lastLocationOrderId, delivery.id);
      expect(repository.lastLocation?.latitude, location.latitude);
      expect(repository.lastLocation?.longitude, location.longitude);
      expect(repository.lastLocation?.accuracyMeters, location.accuracyMeters);
      expect(repository.lastLocation?.capturedAt, capturedAt);

      await container
          .read(courierDashboardViewModelProvider.notifier)
          .advanceDelivery(updated);

      final deliveredState = container
          .read(courierDashboardViewModelProvider)
          .requireValue;
      final delivered = deliveredState.snapshot.completedDeliveries.singleWhere(
        (item) => item.id == delivery.id,
      );
      expect(delivered.status, DeliveryTaskStatus.delivered);
      expect(delivered.version, (updated.version ?? 0) + 1);
    },
  );
}
