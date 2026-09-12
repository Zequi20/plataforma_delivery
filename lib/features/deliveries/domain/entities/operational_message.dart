import 'package:flutter/foundation.dart';

enum OperationalMessageType {
  arriving,
  addressNotFound,
  trafficDelay,
  deliveryIssue,
  other,
}

extension OperationalMessageTypeX on OperationalMessageType {
  String get apiValue {
    switch (this) {
      case OperationalMessageType.arriving:
        return 'ARRIVING';
      case OperationalMessageType.addressNotFound:
        return 'ADDRESS_NOT_FOUND';
      case OperationalMessageType.trafficDelay:
        return 'TRAFFIC_DELAY';
      case OperationalMessageType.deliveryIssue:
        return 'DELIVERY_ISSUE';
      case OperationalMessageType.other:
        return 'OTHER';
    }
  }

  String get label {
    switch (this) {
      case OperationalMessageType.arriving:
        return 'Estoy llegando.';
      case OperationalMessageType.addressNotFound:
        return 'No encuentro la dirección.';
      case OperationalMessageType.trafficDelay:
        return 'Hay mucho tráfico, voy a demorarme.';
      case OperationalMessageType.deliveryIssue:
        return 'Tengo un inconveniente con la entrega.';
      case OperationalMessageType.other:
        return 'Otro mensaje';
    }
  }

  bool get requiresText => this == OperationalMessageType.other;

  String? get predefinedText => requiresText ? null : label;
}

OperationalMessageType? operationalMessageTypeFromApi(Object? raw) {
  switch (raw?.toString().trim().toUpperCase()) {
    case 'ARRIVING':
      return OperationalMessageType.arriving;
    case 'ADDRESS_NOT_FOUND':
      return OperationalMessageType.addressNotFound;
    case 'TRAFFIC_DELAY':
      return OperationalMessageType.trafficDelay;
    case 'DELIVERY_ISSUE':
      return OperationalMessageType.deliveryIssue;
    case 'OTHER':
      return OperationalMessageType.other;
    default:
      return null;
  }
}

@immutable
class OperationalMessage {
  const OperationalMessage({
    required this.id,
    required this.orderId,
    required this.senderId,
    required this.courierId,
    required this.type,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String orderId;
  final String senderId;
  final String courierId;
  final OperationalMessageType type;
  final String text;
  final DateTime createdAt;

  factory OperationalMessage.fromJson(Map<String, dynamic> json) {
    final id = _readRequiredText(json, const ['id', 'messageId', 'message_id']);
    final orderId = _readRequiredText(json, const ['orderId', 'order_id']);
    final senderId = _readRequiredText(json, const ['senderId', 'sender_id']);
    final courierId = _readRequiredText(json, const [
      'courierId',
      'courier_id',
    ]);
    final type = operationalMessageTypeFromApi(
      json['type'] ?? json['messageType'] ?? json['message_type'],
    );
    final text = _readRequiredText(json, const ['text', 'message', 'body']);
    final createdAt = DateTime.tryParse(
      _readRequiredText(json, const ['createdAt', 'created_at']) ?? '',
    );

    if (id == null ||
        orderId == null ||
        senderId == null ||
        courierId == null ||
        type == null ||
        text == null ||
        createdAt == null) {
      throw const FormatException('Invalid operational message payload.');
    }

    return OperationalMessage(
      id: id,
      orderId: orderId,
      senderId: senderId,
      courierId: courierId,
      type: type,
      text: text,
      createdAt: createdAt.toUtc(),
    );
  }
}

String? _readRequiredText(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key]?.toString().trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}
