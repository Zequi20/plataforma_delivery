import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

bool firebaseNotificationsAvailable = false;

Future<bool> initializeFirebaseSafely({
  Future<void> Function()? initialize,
  void Function(String message)? log,
}) async {
  try {
    await (initialize ?? () async => Firebase.initializeApp())();
    firebaseNotificationsAvailable = true;
    return true;
  } catch (error, stackTrace) {
    firebaseNotificationsAvailable = false;
    (log ?? debugPrint)(
      'Firebase initialization failed; notifications are disabled: $error\n$stackTrace',
    );
    return false;
  }
}
