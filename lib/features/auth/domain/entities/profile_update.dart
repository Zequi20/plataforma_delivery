import 'package:flutter/foundation.dart';

/// Body of `PATCH /auth/me`.
///
/// Only the included fields are sent. An included field that is null or blank
/// is sent as `null`, which clears the stored value.
@immutable
class ProfileUpdate {
  const ProfileUpdate({
    this.nickname,
    this.phone,
    this.includesNickname = false,
    this.includesPhone = false,
  });

  final String? nickname;
  final String? phone;
  final bool includesNickname;
  final bool includesPhone;

  bool get isEmpty => !includesNickname && !includesPhone;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      if (includesNickname) 'nickname': _blankToNull(nickname),
      if (includesPhone) 'phone': _blankToNull(phone),
    };
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
