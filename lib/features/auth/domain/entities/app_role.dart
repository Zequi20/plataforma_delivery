enum AppRole { customer, merchant, courier }

extension AppRolePresentation on AppRole {
  String get apiValue {
    switch (this) {
      case AppRole.customer:
        return 'customer';
      case AppRole.merchant:
        return 'merchant';
      case AppRole.courier:
        return 'courier';
    }
  }

  String get label {
    switch (this) {
      case AppRole.customer:
        return 'Cliente';
      case AppRole.merchant:
        return 'Comerciante';
      case AppRole.courier:
        return 'Repartidor';
    }
  }
}

AppRole? appRoleFromRaw(String? rawValue) {
  final raw = rawValue?.trim();
  if (raw == null || raw.isEmpty) return null;

  final normalized = raw.toLowerCase().replaceAll(RegExp(r'[\s\-]'), '_');

  switch (normalized) {
    case 'customer':
    case 'customers':
    case 'client':
    case 'clients':
    case 'cliente':
    case 'clientes':
    case 'buyer':
    case 'consumer':
    case 'user':
      return AppRole.customer;
    case 'merchant':
    case 'merchants':
    case 'merchant_admin':
    case 'seller':
    case 'vendor':
    case 'store':
    case 'shop':
    case 'business':
    case 'comerciante':
    case 'comerciantes':
    case 'commerce':
    case 'comercio':
      return AppRole.merchant;
    case 'courier':
    case 'couriers':
    case 'delivery':
    case 'delivery_driver':
    case 'driver':
    case 'rider':
    case 'repartidor':
    case 'repartidores':
      return AppRole.courier;
  }

  if (_containsAny(normalized, const [
    'merchant',
    'vendor',
    'seller',
    'store',
  ])) {
    return AppRole.merchant;
  }
  if (_containsAny(normalized, const [
    'courier',
    'delivery',
    'driver',
    'rider',
  ])) {
    return AppRole.courier;
  }
  if (_containsAny(normalized, const [
    'customer',
    'client',
    'cliente',
    'buyer',
  ])) {
    return AppRole.customer;
  }

  return null;
}

List<AppRole> appRolesFromRawValues(Iterable<Object?> values) {
  final roles = <AppRole>[];

  for (final value in values) {
    if (value == null) continue;
    final role = appRoleFromRaw(value.toString());
    if (role == null || roles.contains(role)) continue;
    roles.add(role);
  }

  return List<AppRole>.unmodifiable(roles);
}

bool _containsAny(String value, List<String> candidates) {
  for (final candidate in candidates) {
    if (value.contains(candidate)) return true;
  }
  return false;
}
