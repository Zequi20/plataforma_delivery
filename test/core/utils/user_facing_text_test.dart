import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/utils/user_facing_text.dart';

void main() {
  test('detects internal values and untranslated technical terms', () {
    const technicalTexts = <String>[
      'PICK_UP',
      'Status: ASSIGNED',
      'Order ready for pickup',
      'Go to checkout',
      'Delivery completed',
    ];

    for (final text in technicalTexts) {
      expect(UserFacingText.containsTechnicalValue(text), isTrue);
    }
  });

  test('allows natural Spanish copy', () {
    const friendlyTexts = <String>[
      'Retiro en local',
      'Entrega a domicilio',
      'Repartidor asignado',
      'El pedido está en camino',
    ];

    for (final text in friendlyTexts) {
      expect(UserFacingText.containsTechnicalValue(text), isFalse);
    }
  });

  test('replaces an internal backend label with a safe fallback', () {
    expect(
      UserFacingText.orFallback('ZONE_CENTER', fallback: 'Sin zona asignada'),
      'Sin zona asignada',
    );
    expect(
      UserFacingText.orFallback('Centro', fallback: 'Sin zona asignada'),
      'Centro',
    );
  });
}
