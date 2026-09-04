abstract final class UserFacingText {
  static String orFallback(String? text, {required String fallback}) {
    final normalized = text?.trim();
    if (normalized == null ||
        normalized.isEmpty ||
        containsTechnicalValue(normalized)) {
      return fallback;
    }
    return normalized;
  }

  static bool containsTechnicalValue(String text) {
    final normalized = text.trim();
    if (normalized.isEmpty) return false;

    if (RegExp(
      r'\b(status|state|enum|payload|id|pickup|pick-up|checkout|delivery|pending|placed|ready|available|confirmed|assigned|accepted|pickedup|picked-up|in-progress|delivered|completed|canceled|cancelled|rejected)\b',
      caseSensitive: false,
    ).hasMatch(normalized)) {
      return true;
    }

    if (RegExp(r'\b[A-Za-z0-9]+(?:_[A-Za-z0-9]+)+\b').hasMatch(normalized)) {
      return true;
    }

    return RegExp(r'^[A-Z][A-Z0-9]{2,}$').hasMatch(normalized);
  }
}
