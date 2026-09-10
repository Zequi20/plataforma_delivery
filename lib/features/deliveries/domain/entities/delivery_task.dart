import 'package:flutter/foundation.dart';

import 'delivery_location.dart';
import 'delivery_item.dart';
import 'delivery_task_status.dart';

@immutable
class DeliveryTask {
  const DeliveryTask({
    required this.id,
    required this.code,
    required this.status,
    this.rawStatus,
    required this.merchantName,
    required this.customerName,
    required this.pickup,
    required this.dropoff,
    required this.itemsCount,
    required this.currency,
    this.items = const <DeliveryItem>[],
    this.distanceKm,
    this.earningsAmount,
    this.createdAt,
    this.estimatedPickupAt,
    this.estimatedDeliveryAt,
    this.version,
    this.notes,
    this.isCustom = false,
    this.productDescription,
    this.contactPhone,
    this.estimatedDeliveryCost,
    this.finalTotal,
    this.priceStatus = 'CONFIRMED',
  });

  final String id;
  final String code;
  final DeliveryTaskStatus status;
  final String? rawStatus;
  final String merchantName;
  final String customerName;
  final DeliveryLocation pickup;
  final DeliveryLocation dropoff;
  final int itemsCount;
  final String currency;
  final List<DeliveryItem> items;
  final double? distanceKm;
  final double? earningsAmount;
  final DateTime? createdAt;
  final DateTime? estimatedPickupAt;
  final DateTime? estimatedDeliveryAt;
  final int? version;
  final String? notes;
  final bool isCustom;
  final String? productDescription;
  final String? contactPhone;
  final double? estimatedDeliveryCost;
  final double? finalTotal;
  final String priceStatus;

  bool get isAvailable => status == DeliveryTaskStatus.confirmed;
  bool get isActive => status.isActive;
  bool get isDone => status == DeliveryTaskStatus.delivered;
  bool get isPriceConfirmed => priceStatus.toUpperCase() == 'CONFIRMED';

  DeliveryTask copyWith({
    String? id,
    String? code,
    DeliveryTaskStatus? status,
    String? rawStatus,
    String? merchantName,
    String? customerName,
    DeliveryLocation? pickup,
    DeliveryLocation? dropoff,
    int? itemsCount,
    String? currency,
    List<DeliveryItem>? items,
    double? distanceKm,
    double? earningsAmount,
    DateTime? createdAt,
    DateTime? estimatedPickupAt,
    DateTime? estimatedDeliveryAt,
    int? version,
    String? notes,
    bool? isCustom,
    String? productDescription,
    String? contactPhone,
    double? estimatedDeliveryCost,
    double? finalTotal,
    String? priceStatus,
  }) {
    return DeliveryTask(
      id: id ?? this.id,
      code: code ?? this.code,
      status: status ?? this.status,
      rawStatus: rawStatus ?? this.rawStatus,
      merchantName: merchantName ?? this.merchantName,
      customerName: customerName ?? this.customerName,
      pickup: pickup ?? this.pickup,
      dropoff: dropoff ?? this.dropoff,
      itemsCount: itemsCount ?? this.itemsCount,
      currency: currency ?? this.currency,
      items: items ?? this.items,
      distanceKm: distanceKm ?? this.distanceKm,
      earningsAmount: earningsAmount ?? this.earningsAmount,
      createdAt: createdAt ?? this.createdAt,
      estimatedPickupAt: estimatedPickupAt ?? this.estimatedPickupAt,
      estimatedDeliveryAt: estimatedDeliveryAt ?? this.estimatedDeliveryAt,
      version: version ?? this.version,
      notes: notes ?? this.notes,
      isCustom: isCustom ?? this.isCustom,
      productDescription: productDescription ?? this.productDescription,
      contactPhone: contactPhone ?? this.contactPhone,
      estimatedDeliveryCost:
          estimatedDeliveryCost ?? this.estimatedDeliveryCost,
      finalTotal: finalTotal ?? this.finalTotal,
      priceStatus: priceStatus ?? this.priceStatus,
    );
  }
}
