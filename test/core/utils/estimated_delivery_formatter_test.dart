import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/utils/estimated_delivery_formatter.dart';

void main() {
  test('formatea la estimación usando la hora local', () {
    final now = DateTime(2026, 9, 6, 10);

    expect(
      formatEstimatedDeliveryAt(DateTime(2026, 9, 6, 14, 5), now: now),
      'Hoy, 14:05',
    );
    expect(
      formatEstimatedDeliveryAt(DateTime(2026, 9, 7, 8, 30), now: now),
      'Mañana, 08:30',
    );
  });
}
