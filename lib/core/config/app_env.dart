class AppEnv {
  const AppEnv._();

  static const String authBaseUrl = String.fromEnvironment(
    'AUTH_BASE_URL',
    defaultValue: 'https://yapido-auth-svc.onrender.com/api/v1',
  );

  static const String productsBaseUrl = String.fromEnvironment(
    'PRODUCTS_BASE_URL',
    defaultValue: 'https://yapido-products-svc.onrender.com/api/v1',
  );

  static const String ordersBaseUrl = String.fromEnvironment(
    'ORDERS_BASE_URL',
    defaultValue: 'https://yapido-orders-svc.onrender.com/api/v1',
  );

  static const String notifyBaseUrl = String.fromEnvironment(
    'NOTIFY_BASE_URL',
    defaultValue: 'https://yapido-notify-svc.onrender.com/api/v1',
  );

  static const String ordersSocketPath = String.fromEnvironment(
    'SOCKET_PATH',
    defaultValue: '/ws',
  );

  /// Public URL of the privacy policy, linked from Cuenta. Hidden while empty.
  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
  );

  /// Web page where a courier asks for the account to be deleted. Courier
  /// accounts are removed by an administrator (`DELETE /auth/me` answers 409),
  /// so the app links here instead. Hidden while empty.
  static const String accountDeletionUrl = String.fromEnvironment(
    'ACCOUNT_DELETION_URL',
  );

  /// Shows the "Recorrido" section for carrier route sheets (Fixy). Requires
  /// LOGISTICS_ENABLED=true in orders-svc too. Off by default.
  static const bool logisticsEnabled =
      String.fromEnvironment('LOGISTICS_ENABLED') == 'true';

  static String get ordersSocketBaseUrl {
    final uri = Uri.tryParse(ordersBaseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return ordersBaseUrl;
    }

    final port = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$port';
  }
}
