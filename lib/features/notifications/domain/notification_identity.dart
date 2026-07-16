const String courierAssignmentNotificationSource = 'order.assigned.courier';

String courierAssignmentNotificationId(String orderId) {
  return '$courierAssignmentNotificationSource:$orderId';
}

bool isCourierAssignmentNotification(String? source) {
  final normalized = source?.trim().toLowerCase();
  return normalized == courierAssignmentNotificationSource ||
      normalized == 'order.assigned' ||
      normalized == 'orders.order.assigned';
}
