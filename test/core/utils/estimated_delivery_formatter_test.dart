import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/utils/business_datetime.dart';
import 'package:y4pido_repartidor/core/utils/estimated_delivery_formatter.dart';

void main() {
  test('formatea la estimación usando la zona de negocio', () {
    final now = businessTimeToUtc(2026, 9, 6, 10, 0);

    expect(
      formatEstimatedDeliveryAt(businessTimeToUtc(2026, 9, 6, 14, 5), now: now),
      'Hoy, 14:05',
    );
    expect(
      formatEstimatedDeliveryAt(businessTimeToUtc(2026, 9, 7, 8, 30), now: now),
      'Mañana, 08:30',
    );
  });
}
