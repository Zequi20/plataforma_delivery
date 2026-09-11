import 'order_status_contract.dart';

enum DeliveryTaskStatus {
  placed,
  confirmed,
  assigned,
  pickedUp,
  delivered,
  canceled,
}

extension DeliveryTaskStatusX on DeliveryTaskStatus {
  String get apiValue {
    return orderStatusValues[index];
  }

  bool get isActive {
    return this == DeliveryTaskStatus.assigned ||
        this == DeliveryTaskStatus.pickedUp;
  }
}

DeliveryTaskStatus deliveryTaskStatusFromRaw(String? rawValue) {
  final raw = rawValue?.trim();
  if (raw == null || raw.isEmpty) return DeliveryTaskStatus.placed;

  final normalized = raw.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '_');
  // IN_PROGRESS is retained as a courier-only legacy alias. The canonical
  // contract intentionally leaves it out because customer-facing copies use
  // that value for preparation while courier payloads use it for transit.
  if (normalized == 'IN_PROGRESS') return DeliveryTaskStatus.pickedUp;

  switch (normalizeCanonicalOrderStatus(normalized)) {
    case 'PLACED':
      return DeliveryTaskStatus.placed;
    case 'CONFIRMED':
      return DeliveryTaskStatus.confirmed;
    case 'ASSIGNED':
      return DeliveryTaskStatus.assigned;
    case 'PICKED_UP':
      return DeliveryTaskStatus.pickedUp;
    case 'DELIVERED':
      return DeliveryTaskStatus.delivered;
    case 'CANCELED':
      return DeliveryTaskStatus.canceled;
    case null:
      return DeliveryTaskStatus.placed;
  }

  return DeliveryTaskStatus.placed;
}
