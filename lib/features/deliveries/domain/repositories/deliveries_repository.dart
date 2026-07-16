import '../entities/courier_dashboard_snapshot.dart';
import '../entities/courier_location_sample.dart';
import '../entities/delivery_task.dart';
import '../entities/delivery_task_status.dart';
import '../entities/delivery_update.dart';

abstract class DeliveriesRepository {
  Future<CourierDashboardSnapshot> loadDashboard({String? courierId});

  Stream<DeliveryUpdate> watchDeliveryUpdates({required String accessToken});

  Future<DeliveryTask> updateDeliveryStatus({
    required String orderId,
    required DeliveryTaskStatus status,
    int? expectedVersion,
  });

  Future<DeliveryTask> confirmCustomPrice({
    required String orderId,
    required double total,
    required int expectedVersion,
  });

  Future<void> updateCourierLocation({
    required String orderId,
    required CourierLocationSample location,
  });

  Future<void> setAvailability({required bool isOnline, String? courierId});
}

class DeliveriesException implements Exception {
  const DeliveriesException(this.message);

  final String message;

  @override
  String toString() => message;
}
