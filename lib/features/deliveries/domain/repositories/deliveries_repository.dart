import '../entities/courier_dashboard_snapshot.dart';
import '../entities/courier_offer.dart';
import '../entities/courier_location_sample.dart';
import '../entities/delivery_task.dart';
import '../entities/delivery_task_status.dart';
import '../entities/delivery_update.dart';
import '../entities/operational_message.dart';

abstract class DeliveriesRepository {
  Future<CourierDashboardSnapshot> loadDashboard({String? courierId});

  Stream<DeliveryUpdate> watchDeliveryUpdates({required String accessToken});

  Future<CurrentCourierOffer> loadCurrentCourierOffer();

  Future<DeliveryTask> acceptCourierOffer({required String offerId});

  Future<void> rejectCourierOffer({required String offerId});

  Future<DeliveryTask> updateDeliveryStatus({
    required String orderId,
    required DeliveryTaskStatus status,
    int? expectedVersion,
  });

  Future<DeliveryTask> updateEstimatedDelivery({
    required String orderId,
    required DateTime estimatedDeliveryAt,
    required int expectedVersion,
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

  Future<OperationalMessage> sendOperationalMessage({
    required String orderId,
    required OperationalMessageType type,
    String? text,
  });

  Future<void> setAvailability({required bool isOnline, String? courierId});
}

class DeliveriesException implements Exception {
  const DeliveriesException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CourierOfferException extends DeliveriesException {
  const CourierOfferException(super.message, {this.code});

  final String? code;

  bool get isTerminal {
    return const <String>{
      'OFFER_NOT_FOUND',
      'OFFER_NOT_OWNED',
      'OFFER_EXPIRED',
      'OFFER_NOT_PENDING',
      'ORDER_ALREADY_ASSIGNED',
      'ORDER_NOT_ASSIGNABLE',
      'OFFER_ACCEPT_CONFLICT',
    }.contains(code);
  }
}

enum OperationalMessageFailure {
  validation,
  unauthorized,
  forbidden,
  notFound,
  orderStateConflict,
  rateLimited,
  network,
  server,
  unknown,
}

class OperationalMessageException extends DeliveriesException {
  const OperationalMessageException(
    super.message, {
    required this.failure,
    this.statusCode,
    this.code,
  });

  final OperationalMessageFailure failure;
  final int? statusCode;
  final String? code;
}
