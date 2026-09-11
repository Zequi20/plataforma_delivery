import 'business_datetime.dart';

String formatEstimatedDeliveryAt(DateTime value, {DateTime? now}) {
  final businessValue = toBusinessTime(value);
  final businessNow = toBusinessTime(now ?? DateTime.now());
  final valueDay = DateTime(
    businessValue.year,
    businessValue.month,
    businessValue.day,
  );
  final today = DateTime(businessNow.year, businessNow.month, businessNow.day);
  final dayDifference = valueDay.difference(today).inDays;
  final time =
      '${_twoDigits(businessValue.hour)}:${_twoDigits(businessValue.minute)}';

  if (dayDifference == 0) return 'Hoy, $time';
  if (dayDifference == 1) return 'Mañana, $time';
  return '${businessValue.day} ${_monthAbbreviation(businessValue.month)}, $time';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

String _monthAbbreviation(int month) {
  const months = <String>[
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  return months[month - 1];
}
