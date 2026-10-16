/// Profile phones are stored with one shape (`0981123456` or
/// `+595981123456`) so they can be compared and prefilled reliably.
String normalizePhoneNumber(String value) {
  final trimmed = value.trim();
  final digits = trimmed.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  return trimmed.startsWith('+') ? '+$digits' : digits;
}

/// Mirrors the backend rule for `PATCH /auth/me` (5 to 20 characters).
bool isValidProfilePhone(String value) {
  final normalized = normalizePhoneNumber(value);
  return normalized.length >= 5 && normalized.length <= 20;
}
