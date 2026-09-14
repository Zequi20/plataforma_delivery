import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/y4pido_repartidor_app.dart';
import 'features/notifications/data/firebase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebaseSafely();
  runApp(const ProviderScope(child: Y4PidoRepartidorApp()));
}
