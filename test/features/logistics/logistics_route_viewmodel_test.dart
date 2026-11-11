import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/logistics/data/fake_logistics_repository.dart';
import 'package:y4pido_repartidor/features/logistics/data/pending_attempt_store.dart';
import 'package:y4pido_repartidor/features/logistics/domain/entities/logistics_models.dart';
import 'package:y4pido_repartidor/features/logistics/presentation/viewmodels/logistics_route_viewmodel.dart';

class _Harness {
  _Harness({FakeLogisticsRepository? repository, PendingAttemptStore? store})
    : repository = repository ?? FakeLogisticsRepository(),
      store = store ?? InMemoryPendingAttemptStore() {
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          const FakeAuthRepository(artificialDelay: Duration.zero),
        ),
        logisticsRepositoryProvider.overrideWithValue(this.repository),
        pendingAttemptStoreProvider.overrideWithValue(this.store),
        operationIdFactoryProvider.overrideWithValue(() => 'op-${_next++}'),
        logisticsClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 10, 29, 15),
        ),
      ],
    );
    // Keep the auto-dispose view model alive for the whole test.
    container.listen(logisticsRouteViewModelProvider, (_, _) {});
  }

  final FakeLogisticsRepository repository;
  final PendingAttemptStore store;
  late final ProviderContainer container;
  int _next = 1;

  LogisticsRouteViewModel get viewModel =>
      container.read(logisticsRouteViewModelProvider.notifier);

  Future<RouteState> load() =>
      container.read(logisticsRouteViewModelProvider.future);

  RouteState get state =>
      container.read(logisticsRouteViewModelProvider).requireValue;

  LogisticsShipment shipment(int id) => state.route!.shipmentById(id)!;

  Future<void> receiveAll({List<int> missing = const []}) async {
    await load();
    await viewModel.confirmReceipt(missing);
  }
}

void main() {
  test('confirms the receipt with missing packages', () async {
    final harness = _Harness();
    await harness.receiveAll(missing: [4]);

    expect(harness.state.route!.status, RouteStatus.inProgress);
    expect(harness.shipment(1).status, ShipmentStatus.received);
    expect(harness.shipment(4).status, ShipmentStatus.missing);
    harness.container.dispose();
  });

  test(
    'keeps an attempt made without signal and sends it once later',
    () async {
      final harness = _Harness();
      await harness.receiveAll();

      harness.repository.offline = true;
      await harness.viewModel.deliver(
        harness.shipment(1),
        collectedAmount: 180000,
      );

      // Applied on screen and saved on the device, not lost.
      expect(harness.shipment(1).status, ShipmentStatus.delivered);
      expect(harness.shipment(1).pendingSync, isTrue);
      expect(harness.state.pending.single.id, 'op-2');
      expect((await harness.store.read('courier')).single.id, 'op-2');

      harness.repository.offline = false;
      await harness.viewModel.retryPending();

      expect(harness.state.pending, isEmpty);
      expect(await harness.store.read('courier'), isEmpty);
      expect(harness.shipment(1).pendingSync, isFalse);
      expect(harness.shipment(1).collectedAmount, 180000);
      expect(harness.repository.sentOperationIds, ['op-2']);
      harness.container.dispose();
    },
  );

  test(
    'records once when the server applied it but the answer was lost',
    () async {
      final harness = _Harness();
      await harness.receiveAll();

      harness.repository.loseNextResponse = true;
      await harness.viewModel.deliver(
        harness.shipment(1),
        collectedAmount: 180000,
      );
      expect(harness.state.pending.single.id, 'op-2');

      await harness.viewModel.retryPending();

      expect(harness.state.pending, isEmpty);
      expect(harness.repository.sentOperationIds, ['op-2', 'op-2']);
      final saved = harness.repository.route!.shipmentById(1)!;
      expect(saved.collections, hasLength(1));
      expect(saved.collectedAmount, 180000);
      expect(harness.shipment(1).collectedAmount, 180000);
      harness.container.dispose();
    },
  );

  test('resends attempts saved by a previous session on start', () async {
    final store = InMemoryPendingAttemptStore();
    final repository = FakeLogisticsRepository(
      route: FakeLogisticsRepository.sampleRoute(
        status: RouteStatus.inProgress,
      ),
    );
    final first = _Harness(repository: repository, store: store);
    await first.load();
    repository.offline = true;
    await first.viewModel.fail(first.shipment(2), reason: 'RECIPIENT_ABSENT');
    first.container.dispose();

    repository.offline = false;
    final second = _Harness(repository: repository, store: store);
    await second.load();
    // The view model resends on start; wait for that pass to finish.
    for (var i = 0; i < 20 && second.state.pending.isNotEmpty; i++) {
      await Future<void>.delayed(Duration.zero);
    }

    expect(second.state.pending, isEmpty);
    expect(repository.route!.shipmentById(2)!.status, ShipmentStatus.failed);
    expect(second.shipment(2).lastAttempt!.reason, 'RECIPIENT_ABSENT');
    second.container.dispose();
  });

  test(
    'drops an attempt the server rejects and shows the server state',
    () async {
      final harness = _Harness();
      await harness.receiveAll();
      harness.repository.offline = true;
      await harness.viewModel.deliver(
        harness.shipment(3),
        collectedAmount: 199000,
      );
      expect(harness.shipment(3).status, ShipmentStatus.delivered);

      // The route was closed elsewhere while the attempt waited.
      harness.repository.offline = false;
      await harness.repository.closeRoute(
        routeId: 9,
        idempotencyKey: 'close-1',
      );
      await harness.viewModel.retryPending();

      expect(harness.state.pending, isEmpty);
      expect(harness.shipment(3).status, ShipmentStatus.returnPending);
      expect(harness.state.errorMessage, 'El recorrido ya está cerrado.');
      harness.container.dispose();
    },
  );

  test('does not close the route while attempts are unsent', () async {
    final harness = _Harness();
    await harness.receiveAll();
    harness.repository.offline = true;
    await harness.viewModel.fail(harness.shipment(1), reason: 'REJECTED');

    expect(await harness.viewModel.closeRoute(), isFalse);
    expect(harness.state.errorMessage, contains('sin enviar'));

    harness.repository.offline = false;
    await harness.viewModel.retryPending();
    expect(await harness.viewModel.closeRoute(), isTrue);
    expect(harness.state.route!.status, RouteStatus.closed);
    expect(harness.state.settlement!.returnPendingCount, 4);
    harness.container.dispose();
  });

  test('puts a note on the collection when the amount differs', () async {
    final harness = _Harness();
    await harness.receiveAll();
    await harness.viewModel.deliver(
      harness.shipment(2),
      collectedAmount: 219950,
      note: 'No había cambio de 40',
    );

    final shipment = harness.shipment(2);
    expect(shipment.collectedAmount, 219950);
    expect(shipment.collectionStatus, CollectionStatus.partial);
    expect(shipment.collections.single.note, 'No había cambio de 40');
    harness.container.dispose();
  });
}
