abstract final class AppCopy {
  static const String pickup = 'Retiro en local';
  static const String homeDelivery = 'Entrega a domicilio';

  static String articleCount(int count) {
    return count == 1 ? '1 artículo' : '$count artículos';
  }
}
