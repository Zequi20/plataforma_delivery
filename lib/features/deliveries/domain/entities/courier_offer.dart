import 'package:flutter/foundation.dart';

import 'delivery_task.dart';

@immutable
class CourierOffer {
  const CourierOffer({
    required this.id,
    required this.orderId,
    required this.courierId,
    required this.round,
    required this.sequence,
    required this.merchantFavorite,
    required this.status,
    required this.offeredAt,
    required this.expiresAt,
    required this.order,
    this.respondedAt,
  });

  final String id;
  final String orderId;
  final String courierId;
  final int round;
  final int sequence;
  final bool merchantFavorite;
  final String status;
  final DateTime offeredAt;
  final DateTime expiresAt;
  final DateTime? respondedAt;
  final DeliveryTask order;

  Duration get responseWindow => expiresAt.difference(offeredAt);
}

@immutable
class CurrentCourierOffer {
  const CurrentCourierOffer({required this.serverNow, this.offer});

  final DateTime serverNow;
  final CourierOffer? offer;
}
