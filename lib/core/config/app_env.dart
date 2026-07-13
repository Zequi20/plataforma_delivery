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

  static String get ordersSocketBaseUrl {
    final uri = Uri.tryParse(ordersBaseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return ordersBaseUrl;
    }

    final port = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$port';
  }
}
