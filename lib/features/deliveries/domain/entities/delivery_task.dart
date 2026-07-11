import 'package:flutter/foundation.dart';

import 'delivery_location.dart';
import 'delivery_task_status.dart';

@immutable
class DeliveryTask {
  const DeliveryTask({
    required this.id,
    required this.code,
    required this.status,
    required this.merchantName,
    required this.customerName,
    required this.pickup,
    required this.dropoff,
    required this.itemsCount,
    required this.currency,
    this.distanceKm,
    this.earningsAmount,
    this.createdAt,
    this.estimatedPickupAt,
    this.estimatedDropoffAt,
    this.version,
    this.notes,
  });

  final String id;
  final String code;
  final DeliveryTaskStatus status;
  final String merchantName;
  final String customerName;
  final DeliveryLocation pickup;
  final DeliveryLocation dropoff;
  final int itemsCount;
  final String currency;
  final double? distanceKm;
  final double? earningsAmount;
  final DateTime? createdAt;
  final DateTime? estimatedPickupAt;
  final DateTime? estimatedDropoffAt;
  final int? version;
  final String? notes;

  bool get isAvailable => status == DeliveryTaskStatus.confirmed;
  bool get isActive => status.isActive;
  bool get isDone => status == DeliveryTaskStatus.delivered;

  DeliveryTask copyWith({
    String? id,
    String? code,
    DeliveryTaskStatus? status,
    String? merchantName,
    String? customerName,
    DeliveryLocation? pickup,
    DeliveryLocation? dropoff,
    int? itemsCount,
    String? currency,
    double? distanceKm,
    double? earningsAmount,
    DateTime? createdAt,
    DateTime? estimatedPickupAt,
    DateTime? estimatedDropoffAt,
    int? version,
    String? notes,
  }) {
    return DeliveryTask(
      id: id ?? this.id,
      code: code ?? this.code,
      status: status ?? this.status,
      merchantName: merchantName ?? this.merchantName,
      customerName: customerName ?? this.customerName,
      pickup: pickup ?? this.pickup,
      dropoff: dropoff ?? this.dropoff,
      itemsCount: itemsCount ?? this.itemsCount,
      currency: currency ?? this.currency,
      distanceKm: distanceKm ?? this.distanceKm,
      earningsAmount: earningsAmount ?? this.earningsAmount,
      createdAt: createdAt ?? this.createdAt,
      estimatedPickupAt: estimatedPickupAt ?? this.estimatedPickupAt,
      estimatedDropoffAt: estimatedDropoffAt ?? this.estimatedDropoffAt,
      version: version ?? this.version,
      notes: notes ?? this.notes,
    );
  }
}
