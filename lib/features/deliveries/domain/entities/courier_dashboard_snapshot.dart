import 'package:flutter/foundation.dart';

import 'courier_shift.dart';
import 'delivery_task.dart';

@immutable
class CourierDashboardSnapshot {
  const CourierDashboardSnapshot({
    required this.shift,
    required this.availableDeliveries,
    required this.assignedDeliveries,
    required this.completedDeliveries,
    this.cancelledDeliveries = const <DeliveryTask>[],
  });

  final CourierShift shift;
  final List<DeliveryTask> availableDeliveries;
  final List<DeliveryTask> assignedDeliveries;
  final List<DeliveryTask> completedDeliveries;
  final List<DeliveryTask> cancelledDeliveries;

  DeliveryTask? get activeDelivery {
    for (final delivery in assignedDeliveries) {
      if (delivery.isActive) return delivery;
    }
    return null;
  }

  int get availableCount => availableDeliveries.length;
}
