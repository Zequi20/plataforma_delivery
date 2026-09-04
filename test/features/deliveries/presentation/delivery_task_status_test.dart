import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/utils/delivery_status_presenter.dart';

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
    expect(
      deliveryTaskStatusFromRaw('ORDER_ACCEPTED'),
      DeliveryTaskStatus.assigned,
    );
    expect(
      deliveryTaskStatusFromRaw('IN_PROGRESS'),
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

  test('uses natural courier copy for every real backend status', () {
    const rawStatuses = <String>[
      'PLACED',
      'CONFIRMED',
      'ASSIGNED',
      'PICKED_UP',
      'DELIVERED',
      'CANCELED',
    ];

    for (final rawStatus in rawStatuses) {
      final presentation = DeliveryStatusPresenter.presentationFromRaw(
        rawStatus,
      );

      expect(presentation.label, isNotEmpty);
      expect(presentation.title, isNotEmpty);
      expect(presentation.message, isNotEmpty);
      expect(
        '${presentation.label} ${presentation.title} ${presentation.message}',
        isNot(contains(rawStatus)),
      );
    }
  });

  test('uses the agreed label for an assigned courier', () {
    expect(
      DeliveryStatusPresenter.presentationFromRaw('ASSIGNED').label,
      'Repartidor asignado',
    );
  });

  test('uses safe copy for an unknown status', () {
    final presentation = DeliveryStatusPresenter.presentationFromRaw(
      'WAITING_FOR_DRONE',
    );

    expect(presentation.label, 'Con novedades');
    expect(presentation.title, 'Hay novedades sobre una entrega');
    expect(
      '${presentation.title} ${presentation.message}',
      isNot(contains('WAITING_FOR_DRONE')),
    );
  });
}
