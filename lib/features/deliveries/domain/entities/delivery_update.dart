import 'package:flutter/foundation.dart';

import 'delivery_task.dart';

enum DeliveryUpdateKind { assigned, updated, priceConfirmed }

@immutable
class DeliveryUpdate {
  const DeliveryUpdate({required this.delivery, required this.kind});

  final DeliveryTask delivery;
  final DeliveryUpdateKind kind;
}
