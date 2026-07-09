import 'package:flutter/foundation.dart';

@immutable
class DeliveryLocation {
  const DeliveryLocation({
    required this.address,
    this.label,
    this.latitude,
    this.longitude,
    this.instructions,
  });

  final String address;
  final String? label;
  final double? latitude;
  final double? longitude;
  final String? instructions;
}
