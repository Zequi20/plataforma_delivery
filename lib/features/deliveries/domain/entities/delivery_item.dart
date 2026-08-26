import 'package:flutter/foundation.dart';

@immutable
class DeliveryItem {
  const DeliveryItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.sku,
  });

  final String productId;
  final String name;
  final int quantity;
  final double unitPrice;
  final String? sku;

  double get lineTotal => unitPrice * quantity;
}
