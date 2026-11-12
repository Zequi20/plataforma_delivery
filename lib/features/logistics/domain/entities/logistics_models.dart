import 'package:flutter/foundation.dart';

/// Carrier shipment status (orders-svc logistics contract).
enum ShipmentStatus {
  // Same names as the merchant portal: one name per state, guides are
  // feminine ("Entregada").
  pendingReceipt('PENDING_RECEIPT', 'Esperando recepción'),
  received('RECEIVED', 'Pendiente'),
  missing('MISSING', 'No recibida'),
  delivered('DELIVERED', 'Entregada'),
  failed('FAILED', 'No entregada'),
  returnPending('RETURN_PENDING', 'Para devolver');

  const ShipmentStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ShipmentStatus fromApi(String? value) {
    return ShipmentStatus.values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => ShipmentStatus.pendingReceipt,
    );
  }

  /// The courier can still register an attempt.
  bool get isAttemptable =>
      this == ShipmentStatus.received || this == ShipmentStatus.failed;

  bool get isPending => this == ShipmentStatus.pendingReceipt || isAttemptable;
}

enum CollectionStatus {
  notRequired('NOT_REQUIRED', 'Nada para cobrar'),
  pending('PENDING', 'Por cobrar'),
  partial('PARTIAL', 'Cobro parcial'),
  collected('COLLECTED', 'Cobrado');

  const CollectionStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CollectionStatus fromApi(String? value) {
    return CollectionStatus.values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => CollectionStatus.notRequired,
    );
  }
}

enum RouteStatus {
  assigned('ASSIGNED', 'Esperando recepción'),
  inProgress('IN_PROGRESS', 'En curso'),
  closed('CLOSED', 'Cerrado');

  const RouteStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static RouteStatus fromApi(String? value) {
    return RouteStatus.values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => RouteStatus.assigned,
    );
  }
}

@immutable
class FailureReason {
  const FailureReason({
    required this.code,
    required this.label,
    this.requiresNote = false,
  });

  final String code;
  final String label;
  final bool requiresNote;

  /// Used until the contract is loaded; same codes as orders-svc.
  static const List<FailureReason> defaults = [
    FailureReason(code: 'RECIPIENT_ABSENT', label: 'Destinatario ausente'),
    FailureReason(code: 'REJECTED', label: 'Rechazó el paquete'),
    FailureReason(code: 'ADDRESS_NOT_FOUND', label: 'Dirección no encontrada'),
    FailureReason(code: 'NO_MONEY', label: 'No tenía el dinero'),
    FailureReason(code: 'RESCHEDULED', label: 'Pidió otra fecha'),
    FailureReason(code: 'OTHER', label: 'Otro motivo', requiresNote: true),
  ];
}

@immutable
class ShipmentAttempt {
  const ShipmentAttempt({
    required this.id,
    required this.delivered,
    required this.occurredAt,
    this.reason,
    this.note,
  });

  final int id;
  final bool delivered;
  final String? reason;
  final String? note;
  final DateTime occurredAt;
}

@immutable
class ShipmentCollection {
  const ShipmentCollection({
    required this.id,
    required this.amount,
    required this.voided,
    required this.occurredAt,
    this.note,
    this.voidReason,
  });

  final int id;
  final int amount;
  final bool voided;
  final DateTime occurredAt;
  final String? note;
  final String? voidReason;
}

@immutable
class LogisticsShipment {
  const LogisticsShipment({
    required this.id,
    required this.trackingNumber,
    required this.packages,
    required this.amountToCollect,
    required this.collectedAmount,
    required this.status,
    required this.collectionStatus,
    this.sourceOrder,
    this.senderName,
    this.remito,
    this.recipientName,
    this.recipientPhone,
    this.addressText,
    this.locality,
    this.plusCode,
    this.latitude,
    this.longitude,
    this.notes,
    this.lastAttempt,
    this.collections = const [],
    this.pendingSync = false,
  });

  final int id;
  final String trackingNumber;
  final String? sourceOrder;
  final String? senderName;
  final String? remito;
  final String? recipientName;
  final String? recipientPhone;
  final String? addressText;
  final String? locality;
  final String? plusCode;
  final double? latitude;
  final double? longitude;
  final String? notes;
  final int packages;
  final int amountToCollect;
  final int collectedAmount;
  final ShipmentStatus status;
  final CollectionStatus collectionStatus;
  final ShipmentAttempt? lastAttempt;
  final List<ShipmentCollection> collections;

  /// Changed on the device and still waiting to reach the server.
  final bool pendingSync;

  int get amountStillOwed =>
      (amountToCollect - collectedAmount).clamp(0, amountToCollect);

  LogisticsShipment copyWith({
    ShipmentStatus? status,
    CollectionStatus? collectionStatus,
    int? collectedAmount,
    ShipmentAttempt? lastAttempt,
    List<ShipmentCollection>? collections,
    bool? pendingSync,
  }) {
    return LogisticsShipment(
      id: id,
      trackingNumber: trackingNumber,
      sourceOrder: sourceOrder,
      senderName: senderName,
      remito: remito,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      addressText: addressText,
      locality: locality,
      plusCode: plusCode,
      latitude: latitude,
      longitude: longitude,
      notes: notes,
      packages: packages,
      amountToCollect: amountToCollect,
      collectedAmount: collectedAmount ?? this.collectedAmount,
      status: status ?? this.status,
      collectionStatus: collectionStatus ?? this.collectionStatus,
      lastAttempt: lastAttempt ?? this.lastAttempt,
      collections: collections ?? this.collections,
      pendingSync: pendingSync ?? this.pendingSync,
    );
  }
}

@immutable
class RouteStop {
  const RouteStop({
    required this.id,
    required this.sequence,
    required this.shipments,
    this.addressText,
    this.locality,
    this.plusCode,
    this.latitude,
    this.longitude,
  });

  final int id;
  final int sequence;
  final String? addressText;
  final String? locality;
  final String? plusCode;
  final double? latitude;
  final double? longitude;
  final List<LogisticsShipment> shipments;

  bool get isPending => shipments.any((shipment) => shipment.status.isPending);

  bool get hasCoordinates => latitude != null && longitude != null;

  int get amountToCollect => shipments.fold(
    0,
    (sum, shipment) =>
        sum +
        (shipment.status == ShipmentStatus.missing
            ? 0
            : shipment.amountToCollect),
  );

  /// What Maps should look for when there are no coordinates.
  String get searchQuery {
    final place = plusCode ?? addressText ?? '';
    final parts = [
      place,
      if (locality != null && !place.contains(locality!)) locality!,
      'Paraguay',
    ].where((part) => part.trim().isNotEmpty);
    return parts.join(', ');
  }

  RouteStop withShipment(LogisticsShipment updated) {
    return RouteStop(
      id: id,
      sequence: sequence,
      addressText: addressText,
      locality: locality,
      plusCode: plusCode,
      latitude: latitude,
      longitude: longitude,
      shipments: [
        for (final shipment in shipments)
          shipment.id == updated.id ? updated : shipment,
      ],
    );
  }
}

@immutable
class LogisticsRoute {
  const LogisticsRoute({
    required this.id,
    required this.status,
    required this.version,
    required this.businessDate,
    required this.carrierName,
    required this.sheetNumber,
    required this.stops,
    this.receivedAt,
    this.closedAt,
  });

  final int id;
  final RouteStatus status;
  final int version;
  final String businessDate;
  final String carrierName;
  final String sheetNumber;
  final List<RouteStop> stops;
  final DateTime? receivedAt;
  final DateTime? closedAt;

  Iterable<LogisticsShipment> get shipments =>
      stops.expand((stop) => stop.shipments);

  int countWhere(bool Function(LogisticsShipment shipment) test) =>
      shipments.where(test).length;

  int get pendingCount => countWhere((shipment) => shipment.status.isPending);

  int get deliveredCount =>
      countWhere((shipment) => shipment.status == ShipmentStatus.delivered);

  int get failedCount => countWhere(
    (shipment) =>
        shipment.status == ShipmentStatus.failed ||
        shipment.status == ShipmentStatus.returnPending,
  );

  int get missingCount =>
      countWhere((shipment) => shipment.status == ShipmentStatus.missing);

  int get packagesCount =>
      shipments.fold(0, (sum, shipment) => sum + shipment.packages);

  /// Amount of the shipments delivered so far: what should be in cash.
  int get deliveredExpectedAmount => shipments
      .where((shipment) => shipment.status == ShipmentStatus.delivered)
      .fold(0, (sum, shipment) => sum + shipment.amountToCollect);

  int get collectedAmount =>
      shipments.fold(0, (sum, shipment) => sum + shipment.collectedAmount);

  LogisticsShipment? shipmentById(int id) {
    for (final shipment in shipments) {
      if (shipment.id == id) return shipment;
    }
    return null;
  }

  LogisticsRoute withShipment(LogisticsShipment updated) {
    return LogisticsRoute(
      id: id,
      status: status,
      version: version,
      businessDate: businessDate,
      carrierName: carrierName,
      sheetNumber: sheetNumber,
      receivedAt: receivedAt,
      closedAt: closedAt,
      stops: [
        for (final stop in stops)
          stop.shipments.any((shipment) => shipment.id == updated.id)
              ? stop.withShipment(updated)
              : stop,
      ],
    );
  }
}

@immutable
class SettlementReturnLine {
  const SettlementReturnLine({
    required this.shipmentId,
    required this.trackingNumber,
    required this.packages,
    this.senderName,
    this.reason,
  });

  final int shipmentId;
  final String trackingNumber;
  final String? senderName;
  final int packages;
  final String? reason;
}

@immutable
class RouteSettlement {
  const RouteSettlement({
    required this.expectedAmount,
    required this.collectedAmount,
    required this.differenceAmount,
    required this.deliveredCount,
    required this.returnPendingCount,
    required this.missingCount,
    required this.toReturn,
    required this.missing,
    this.generatedAt,
  });

  final int expectedAmount;
  final int collectedAmount;
  final int differenceAmount;
  final int deliveredCount;
  final int returnPendingCount;
  final int missingCount;
  final List<SettlementReturnLine> toReturn;
  final List<SettlementReturnLine> missing;

  /// Null while the route is open (live preview).
  final DateTime? generatedAt;
}

@immutable
class CurrentRoute {
  const CurrentRoute({this.route, this.openRouteIds = const []});

  final LogisticsRoute? route;
  final List<int> openRouteIds;
}
