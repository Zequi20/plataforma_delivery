/// Parses an API timestamp as an instant.
///
/// API timestamps must carry an explicit UTC offset (`Z`, `+hh:mm` or
/// `-hh:mm`). A timestamp without an offset is ambiguous and is rejected
/// instead of being interpreted using the device's local timezone.
DateTime? parseApiInstant(Object? raw) {
  if (raw is DateTime) return raw.toUtc();

  final value = raw?.toString().trim();
  if (value == null || value.isEmpty || !_hasExplicitOffset(value)) {
    return null;
  }

  return DateTime.tryParse(value)?.toUtc();
}

bool _hasExplicitOffset(String value) {
  return RegExp(r'(?:[zZ]|[+-]\d{2}:?\d{2})$').hasMatch(value);
}
