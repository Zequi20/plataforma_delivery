import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';

void main() {
  test('maps backend status aliases to courier delivery states', () {
    expect(
      deliveryTaskStatusFromRaw('READY_FOR_PICKUP'),
      DeliveryTaskStatus.available,
    );
    expect(
      deliveryTaskStatusFromRaw('OUT_FOR_DELIVERY'),
      DeliveryTaskStatus.headingToCustomer,
    );
    expect(
      deliveryTaskStatusFromRaw('COMPLETED'),
      DeliveryTaskStatus.delivered,
    );
  });
}
