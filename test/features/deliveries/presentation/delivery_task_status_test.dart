import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';

void main() {
  test(
    'maps every orders service status without inventing delivery states',
    () {
      expect(deliveryTaskStatusFromRaw('PLACED'), DeliveryTaskStatus.placed);
      expect(
        deliveryTaskStatusFromRaw('CONFIRMED'),
        DeliveryTaskStatus.confirmed,
      );
      expect(
        deliveryTaskStatusFromRaw('ASSIGNED'),
        DeliveryTaskStatus.assigned,
      );
      expect(
        deliveryTaskStatusFromRaw('PICKED_UP'),
        DeliveryTaskStatus.pickedUp,
      );
      expect(
        deliveryTaskStatusFromRaw('DELIVERED'),
        DeliveryTaskStatus.delivered,
      );
      expect(
        deliveryTaskStatusFromRaw('CANCELED'),
        DeliveryTaskStatus.canceled,
      );
    },
  );

  test('normalizes legacy aliases to real orders service states', () {
    expect(
      deliveryTaskStatusFromRaw('READY_FOR_PICKUP'),
      DeliveryTaskStatus.confirmed,
    );
    expect(
      deliveryTaskStatusFromRaw('OUT_FOR_DELIVERY'),
      DeliveryTaskStatus.pickedUp,
    );
  });

  test('serializes only status values accepted by orders service', () {
    expect(DeliveryTaskStatus.values.map((status) => status.apiValue), <String>[
      'PLACED',
      'CONFIRMED',
      'ASSIGNED',
      'PICKED_UP',
      'DELIVERED',
      'CANCELED',
    ]);
  });
}
