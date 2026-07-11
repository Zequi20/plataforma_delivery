import '../entities/courier_dashboard_snapshot.dart';
import '../entities/delivery_task.dart';
import '../entities/delivery_task_status.dart';

abstract class DeliveriesRepository {
  Future<CourierDashboardSnapshot> loadDashboard({String? courierId});

  Stream<DeliveryTask> watchDeliveryUpdates({required String accessToken});

  Future<DeliveryTask> updateDeliveryStatus({
    required String orderId,
    required DeliveryTaskStatus status,
    int? expectedVersion,
  });

  Future<void> setAvailability({required bool isOnline, String? courierId});
}

class DeliveriesException implements Exception {
  const DeliveriesException(this.message);

  final String message;

  @override
  String toString() => message;
}
