import 'package:flutter/foundation.dart';

import 'delivery_task.dart';

enum DeliveryUpdateKind {
  assigned,
  updated,
  priceConfirmed,
  itemsUpdated,
  deleted,
  synchronized,
}

@immutable
class DeliveryUpdate {
  const DeliveryUpdate({
    required this.kind,
    this.delivery,
    this.removedDeliveryId,
    this.requiresRefresh = false,
  });

  const DeliveryUpdate.synchronized()
    : delivery = null,
      removedDeliveryId = null,
      kind = DeliveryUpdateKind.synchronized,
      requiresRefresh = true;

  const DeliveryUpdate.deleted(String deliveryId)
    : delivery = null,
      removedDeliveryId = deliveryId,
      kind = DeliveryUpdateKind.deleted,
      requiresRefresh = true;

  final DeliveryTask? delivery;
  final String? removedDeliveryId;
  final DeliveryUpdateKind kind;
  final bool requiresRefresh;
}
