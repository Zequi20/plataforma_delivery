import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/utils/business_datetime.dart';

void main() {
  test('converts an instant to the shared business timezone', () {
    final value = toBusinessTime(DateTime.utc(2026, 9, 10, 18));

    expect(value.year, 2026);
    expect(value.month, 9);
    expect(value.day, 10);
    expect(value.hour, 15);
    expect(value.minute, 0);
  });

  test('converts business wall-clock time back to UTC', () {
    expect(
      businessTimeToUtc(2026, 9, 10, 15, 0),
      DateTime.utc(2026, 9, 10, 18),
    );
  });
}
