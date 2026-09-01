const String courierAssignmentNotificationSource = 'order.assigned.courier';
const String courierOfferNotificationSource = 'order.offer.courier';

String courierAssignmentNotificationId(String orderId) {
  return '$courierAssignmentNotificationSource:$orderId';
}

bool isCourierAssignmentNotification(String? source) {
  final normalized = source?.trim().toLowerCase();
  return normalized == courierAssignmentNotificationSource ||
      normalized == 'order.assigned' ||
      normalized == 'orders.order.assigned';
}

String courierOfferNotificationId(String offerId) {
  return '$courierOfferNotificationSource:$offerId';
}

bool isCourierOfferNotification(String? source) {
  final normalized = source?.trim().toLowerCase();
  return normalized == courierOfferNotificationSource ||
      normalized == 'order.offer.created' ||
      normalized == 'orders.order.offer_created';
}
