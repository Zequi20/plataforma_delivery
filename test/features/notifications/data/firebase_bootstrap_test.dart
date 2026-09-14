import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/notifications/data/firebase_bootstrap.dart';

void main() {
  test('Firebase failure disables notifications without throwing', () async {
    final logs = <String>[];
    final result = await initializeFirebaseSafely(
      initialize: () async => throw StateError('invalid Firebase options'),
      log: logs.add,
    );

    expect(result, isFalse);
    expect(firebaseNotificationsAvailable, isFalse);
    expect(logs.single, contains('Firebase initialization failed'));
  });
}
