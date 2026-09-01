import '../../deliveries/presentation/utils/delivery_status_presenter.dart';
import '../domain/notification_identity.dart';

class NotificationCopy {
  const NotificationCopy({required this.title, required this.body});

  final String title;
  final String body;
}

NotificationCopy resolveFriendlyCourierNotificationCopy({
  required String? source,
  required Map<String, dynamic> data,
  required String fallbackTitle,
  required String fallbackBody,
}) {
  final normalizedSource = source?.trim().toLowerCase() ?? '';
  if (isCourierOfferNotification(normalizedSource)) {
    return const NotificationCopy(
      title: 'Nuevo pedido disponible',
      body: 'Tienes unos segundos para aceptar o rechazar esta entrega.',
    );
  }
  final rawStatus =
      _readStatus(data) ?? _inferStatusFromSource(normalizedSource);

  if (rawStatus != null || _isDeliveryStatusSource(normalizedSource)) {
    return _copyForStatus(rawStatus);
  }

  return _safeFallbackCopy(fallbackTitle, fallbackBody);
}

NotificationCopy _copyForStatus(String? rawStatus) {
  final presentation = DeliveryStatusPresenter.presentationFromRaw(rawStatus);
  return NotificationCopy(
    title: presentation.title,
    body: presentation.message,
  );
}

NotificationCopy _safeFallbackCopy(String fallbackTitle, String fallbackBody) {
  final title = fallbackTitle.trim();
  final body = fallbackBody.trim();
  if (title.isNotEmpty &&
      !_containsTechnicalText(title) &&
      !_containsTechnicalText(body)) {
    return NotificationCopy(
      title: title,
      body: body.isEmpty
          ? DeliveryStatusPresenter.unknownPresentation.message
          : body,
    );
  }

  return NotificationCopy(
    title: DeliveryStatusPresenter.unknownPresentation.title,
    body: DeliveryStatusPresenter.unknownPresentation.message,
  );
}

String? _readStatus(Map<String, dynamic> data) {
  return _readText(data['status']) ??
      _readText(data['toStatus']) ??
      _readText(data['to_status']) ??
      _readText(data['orderStatus']) ??
      _readText(data['order_status']) ??
      _readText(data['deliveryStatus']) ??
      _readText(data['delivery_status']);
}

String? _inferStatusFromSource(String source) {
  if (source.contains('ready_for_pickup') || source.endsWith('.ready')) {
    return 'READY_FOR_PICKUP';
  }
  if (source.contains('picked_up') ||
      source.contains('in_transit') ||
      source.contains('out_for_delivery')) {
    return 'IN_TRANSIT';
  }
  if (source.contains('delivered') || source.contains('completed')) {
    return 'DELIVERED';
  }
  if (source.contains('cancel') || source.contains('rejected')) {
    return 'CANCELLED';
  }
  if (source.contains('assigned') || source.contains('accepted')) {
    return 'ASSIGNED';
  }
  if (source.contains('confirmed')) return 'CONFIRMED';
  if (source.contains('created') || source.contains('placed')) {
    return 'PLACED';
  }
  return null;
}

bool _isDeliveryStatusSource(String source) {
  return source == 'order.status_changed' ||
      source == 'orders.order.status_changed' ||
      source == 'order_status_changed' ||
      source == 'order.updated' ||
      source == 'orders.order.updated' ||
      source == 'orders.updated';
}

bool _containsTechnicalText(String text) {
  final normalized = text.trim();
  if (normalized.isEmpty) return false;
  if (RegExp(
    r'\b(status|state|enum|payload|id)\b',
    caseSensitive: false,
  ).hasMatch(normalized)) {
    return true;
  }
  if (RegExp(r'\b[A-Za-z0-9]+(?:_[A-Za-z0-9]+)+\b').hasMatch(normalized)) {
    return true;
  }
  if (RegExp(
    r'\b(PENDING|PLACED|READY|AVAILABLE|CONFIRMED|ASSIGNED|ACCEPTED|PICKEDUP|DELIVERED|COMPLETED|CANCELED|CANCELLED|REJECTED)\b',
    caseSensitive: false,
  ).hasMatch(normalized)) {
    return true;
  }
  return RegExp(r'^[A-Z][A-Z0-9]{2,}$').hasMatch(normalized);
}

String? _readText(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
