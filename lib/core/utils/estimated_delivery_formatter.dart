String formatEstimatedDeliveryAt(DateTime value, {DateTime? now}) {
  final localValue = value.toLocal();
  final localNow = (now ?? DateTime.now()).toLocal();
  final valueDay = DateTime(localValue.year, localValue.month, localValue.day);
  final today = DateTime(localNow.year, localNow.month, localNow.day);
  final dayDifference = valueDay.difference(today).inDays;
  final time =
      '${_twoDigits(localValue.hour)}:${_twoDigits(localValue.minute)}';

  if (dayDifference == 0) return 'Hoy, $time';
  if (dayDifference == 1) return 'Mañana, $time';
  return '${localValue.day} ${_monthAbbreviation(localValue.month)}, $time';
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
