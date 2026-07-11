enum DeliveryTaskStatus {
  placed,
  confirmed,
  assigned,
  pickedUp,
  delivered,
  canceled,
}

extension DeliveryTaskStatusPresentation on DeliveryTaskStatus {
  String get apiValue {
    switch (this) {
      case DeliveryTaskStatus.placed:
        return 'PLACED';
      case DeliveryTaskStatus.confirmed:
        return 'CONFIRMED';
      case DeliveryTaskStatus.assigned:
        return 'ASSIGNED';
      case DeliveryTaskStatus.pickedUp:
        return 'PICKED_UP';
      case DeliveryTaskStatus.delivered:
        return 'DELIVERED';
      case DeliveryTaskStatus.canceled:
        return 'CANCELED';
    }
  }

  String get label {
    switch (this) {
      case DeliveryTaskStatus.placed:
        return 'Realizado';
      case DeliveryTaskStatus.confirmed:
        return 'Confirmado';
      case DeliveryTaskStatus.assigned:
        return 'Asignado';
      case DeliveryTaskStatus.pickedUp:
        return 'En camino';
      case DeliveryTaskStatus.delivered:
        return 'Entregado';
      case DeliveryTaskStatus.canceled:
        return 'Cancelado';
    }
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
  switch (normalized) {
    case 'PENDING':
    case 'PLACED':
      return DeliveryTaskStatus.placed;
    case 'READY':
    case 'READY_FOR_PICKUP':
    case 'AVAILABLE':
    case 'CONFIRMED':
      return DeliveryTaskStatus.confirmed;
    case 'ASSIGNED':
    case 'ACCEPTED':
    case 'HEADING_TO_MERCHANT':
    case 'GOING_TO_MERCHANT':
    case 'ARRIVING_TO_MERCHANT':
      return DeliveryTaskStatus.assigned;
    case 'PICKED_UP':
    case 'PICKEDUP':
    case 'IN_TRANSIT':
    case 'HEADING_TO_CUSTOMER':
    case 'ON_THE_WAY':
    case 'OUT_FOR_DELIVERY':
      return DeliveryTaskStatus.pickedUp;
    case 'DELIVERED':
    case 'COMPLETED':
      return DeliveryTaskStatus.delivered;
    case 'CANCELLED':
    case 'CANCELED':
    case 'REJECTED':
      return DeliveryTaskStatus.canceled;
  }

  return DeliveryTaskStatus.placed;
}
