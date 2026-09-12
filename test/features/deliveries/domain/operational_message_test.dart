import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/operational_message.dart';

void main() {
  test('maps every operational message type to the backend contract', () {
    expect(OperationalMessageType.arriving.apiValue, 'ARRIVING');
    expect(
      OperationalMessageType.addressNotFound.apiValue,
      'ADDRESS_NOT_FOUND',
    );
    expect(OperationalMessageType.trafficDelay.apiValue, 'TRAFFIC_DELAY');
    expect(OperationalMessageType.deliveryIssue.apiValue, 'DELIVERY_ISSUE');
    expect(OperationalMessageType.other.apiValue, 'OTHER');
    expect(OperationalMessageType.other.requiresText, isTrue);
  });

  test('parses the API response and normalizes the timestamp to UTC', () {
    final message = OperationalMessage.fromJson(<String, dynamic>{
      'id': 17,
      'orderId': 4201,
      'senderId': 91,
      'courierId': 7,
      'type': 'TRAFFIC_DELAY',
      'text': 'Hay mucho tráfico, voy a demorarme.',
      'createdAt': '2026-09-12T12:00:00-03:00',
    });

    expect(message.id, '17');
    expect(message.orderId, '4201');
    expect(message.createdAt, DateTime.utc(2026, 9, 12, 15));
    expect(message.type, OperationalMessageType.trafficDelay);
  });
}
