import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/ui/app_copy.dart';

void main() {
  test('uses the agreed order terminology', () {
    expect(AppCopy.pickup, 'Retiro en local');
    expect(AppCopy.homeDelivery, 'Entrega a domicilio');
    expect(AppCopy.articleCount(1), '1 artículo');
    expect(AppCopy.articleCount(3), '3 artículos');
  });
}
