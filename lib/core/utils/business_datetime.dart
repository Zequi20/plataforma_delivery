import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

const businessTimeZoneId = 'America/Asuncion';

final timezone.Location _businessLocation = _initializeBusinessLocation();

timezone.Location _initializeBusinessLocation() {
  timezone_data.initializeTimeZones();
  return timezone.getLocation(businessTimeZoneId);
}

/// Converts an instant to the business timezone used by both apps.
DateTime toBusinessTime(DateTime value) {
  return timezone.TZDateTime.from(value.toUtc(), _businessLocation);
}

/// Builds a business-wall-clock value and returns its canonical UTC instant.
DateTime businessTimeToUtc(
  int year,
  int month,
  int day,
  int hour,
  int minute, [
  int second = 0,
  int millisecond = 0,
]) {
  return timezone.TZDateTime(
    _businessLocation,
    year,
    month,
    day,
    hour,
    minute,
    second,
    millisecond,
  ).toUtc();
}
