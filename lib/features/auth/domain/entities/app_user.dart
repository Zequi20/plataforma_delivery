import 'package:flutter/foundation.dart';

import 'app_role.dart';

@immutable
class AppUser {
  const AppUser({
    required this.email,
    required this.role,
    this.id,
    this.nickname,
    this.phone,
    this.availableRoles = const <AppRole>[],
    this.permissions = const <String>[],
    this.customerId,
    this.merchantId,
    this.courierId,
  });

  final String email;
  final AppRole role;
  final String? id;
  final String? nickname;
  final String? phone;
  final List<AppRole> availableRoles;
  final List<String> permissions;
  final String? customerId;
  final String? merchantId;
  final String? courierId;

  List<AppRole> get roles {
    final resolvedRoles = <AppRole>[...availableRoles];
    if (!resolvedRoles.contains(role)) {
      resolvedRoles.insert(0, role);
    }
    return List<AppRole>.unmodifiable(resolvedRoles);
  }

  /// First word of [nickname], used for greetings. Null when there is no name.
  String? get firstName {
    final name = nickname?.trim();
    if (name == null || name.isEmpty) return null;
    return name.split(RegExp(r'\s+')).first;
  }

  bool supportsRole(AppRole value) => roles.contains(value);

  AppUser copyWith({
    String? email,
    AppRole? role,
    String? id,
    String? nickname,
    String? phone,
    List<AppRole>? availableRoles,
    List<String>? permissions,
    String? customerId,
    String? merchantId,
    String? courierId,
  }) {
    return AppUser(
      email: email ?? this.email,
      role: role ?? this.role,
      id: id ?? this.id,
      nickname: nickname ?? this.nickname,
      phone: phone ?? this.phone,
      availableRoles: availableRoles ?? this.availableRoles,
      permissions: permissions ?? this.permissions,
      customerId: customerId ?? this.customerId,
      merchantId: merchantId ?? this.merchantId,
      courierId: courierId ?? this.courierId,
    );
  }
}
