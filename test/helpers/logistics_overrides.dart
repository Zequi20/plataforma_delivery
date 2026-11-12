import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:y4pido_repartidor/features/logistics/data/fake_logistics_repository.dart';
import 'package:y4pido_repartidor/features/logistics/data/pending_attempt_store.dart';
import 'package:y4pido_repartidor/features/logistics/presentation/viewmodels/logistics_route_viewmodel.dart';

/// The courier shell watches the logistics route from any tab (badge and
/// automatic resend), so tests that render the shell with
/// `LOGISTICS_ENABLED=true` must not reach the real API or secure storage.
List<Override> noLogisticsRouteOverrides() => [
  logisticsRepositoryProvider.overrideWithValue(
    FakeLogisticsRepository.empty(),
  ),
  pendingAttemptStoreProvider.overrideWithValue(InMemoryPendingAttemptStore()),
];
