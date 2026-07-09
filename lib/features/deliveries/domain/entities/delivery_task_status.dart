enum DeliveryTaskStatus {
  available,
  assigned,
  headingToMerchant,
  pickedUp,
  headingToCustomer,
  delivered,
  cancelled,
}

extension DeliveryTaskStatusPresentation on DeliveryTaskStatus {
  String get apiValue {
    switch (this) {
      case DeliveryTaskStatus.available:
        return 'AVAILABLE';
      case DeliveryTaskStatus.assigned:
        return 'ASSIGNED';
      case DeliveryTaskStatus.headingToMerchant:
        return 'HEADING_TO_MERCHANT';
      case DeliveryTaskStatus.pickedUp:
        return 'PICKED_UP';
      case DeliveryTaskStatus.headingToCustomer:
        return 'HEADING_TO_CUSTOMER';
      case DeliveryTaskStatus.delivered:
        return 'DELIVERED';
      case DeliveryTaskStatus.cancelled:
        return 'CANCELLED';
    }
  }

  String get label {
    switch (this) {
      case DeliveryTaskStatus.available:
        return 'Disponible';
      case DeliveryTaskStatus.assigned:
        return 'Asignado';
      case DeliveryTaskStatus.headingToMerchant:
        return 'Al comercio';
      case DeliveryTaskStatus.pickedUp:
        return 'Retirado';
      case DeliveryTaskStatus.headingToCustomer:
        return 'Al cliente';
      case DeliveryTaskStatus.delivered:
        return 'Entregado';
      case DeliveryTaskStatus.cancelled:
        return 'Cancelado';
    }
  }

  bool get isActive {
    return this == DeliveryTaskStatus.assigned ||
        this == DeliveryTaskStatus.headingToMerchant ||
        this == DeliveryTaskStatus.pickedUp ||
        this == DeliveryTaskStatus.headingToCustomer;
  }
}

DeliveryTaskStatus deliveryTaskStatusFromRaw(String? rawValue) {
  final raw = rawValue?.trim();
  if (raw == null || raw.isEmpty) return DeliveryTaskStatus.available;

  final normalized = raw.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '_');
  switch (normalized) {
    case 'PENDING':
    case 'READY':
    case 'READY_FOR_PICKUP':
    case 'AVAILABLE':
      return DeliveryTaskStatus.available;
    case 'ASSIGNED':
    case 'ACCEPTED':
      return DeliveryTaskStatus.assigned;
    case 'HEADING_TO_MERCHANT':
    case 'GOING_TO_MERCHANT':
    case 'ARRIVING_TO_MERCHANT':
      return DeliveryTaskStatus.headingToMerchant;
    case 'PICKED_UP':
    case 'PICKEDUP':
    case 'IN_TRANSIT':
      return DeliveryTaskStatus.pickedUp;
    case 'HEADING_TO_CUSTOMER':
    case 'ON_THE_WAY':
    case 'OUT_FOR_DELIVERY':
      return DeliveryTaskStatus.headingToCustomer;
    case 'DELIVERED':
    case 'COMPLETED':
      return DeliveryTaskStatus.delivered;
    case 'CANCELLED':
    case 'CANCELED':
    case 'REJECTED':
      return DeliveryTaskStatus.cancelled;
  }

  return DeliveryTaskStatus.available;
}
