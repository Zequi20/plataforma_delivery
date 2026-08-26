import 'package:flutter/foundation.dart';

@immutable
class DeliveryTaskItem {
  const DeliveryTaskItem({
    required this.productId,
    required this.name,
    required this.quantity,
    this.sku,
    this.unitPrice,
    this.lineTotal,
  });

  final String productId;
  final String name;
  final int quantity;
  final String? sku;
  final double? unitPrice;
  final double? lineTotal;

  double? get resolvedLineTotal =>
      lineTotal ?? (unitPrice == null ? null : unitPrice! * quantity);
}
