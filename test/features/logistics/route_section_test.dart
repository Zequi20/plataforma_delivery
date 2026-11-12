import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/external_map_launcher.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/logistics/data/fake_logistics_repository.dart';
import 'package:y4pido_repartidor/features/logistics/data/pending_attempt_store.dart';
import 'package:y4pido_repartidor/features/logistics/domain/entities/logistics_models.dart';
import 'package:y4pido_repartidor/features/logistics/presentation/pages/route_section.dart';
import 'package:y4pido_repartidor/features/logistics/presentation/viewmodels/logistics_route_viewmodel.dart';

class _RecordingMaps implements ExternalMapLauncher, ExternalMapSearchLauncher {
  final List<String> calls = <String>[];

  @override
  Future<bool> openDirections({
    double? originLatitude,
    double? originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    calls.add('directions:$destinationLatitude,$destinationLongitude');
    return true;
  }

  @override
  Future<bool> openSearch({required String query}) async {
    calls.add('search:$query');
    return true;
  }
}

/// The route header (action card, stages, metrics) pushes the stops below the
/// test viewport, so scroll to a card before tapping it.
Future<void> _tapStop(WidgetTester tester, int id) async {
  final card = find.byKey(ValueKey('stop_card_$id'));
  await tester.scrollUntilVisible(
    card,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('receives the packages, navigates and delivers with cash', (
    tester,
  ) async {
    final repository = FakeLogisticsRepository();
    final maps = _RecordingMaps();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const FakeAuthRepository(artificialDelay: Duration.zero),
          ),
          logisticsRepositoryProvider.overrideWithValue(repository),
          pendingAttemptStoreProvider.overrideWithValue(
            InMemoryPendingAttemptStore(),
          ),
          externalMapLauncherProvider.overrideWithValue(maps),
          externalMapSearchLauncherProvider.overrideWithValue(maps),
        ],
        child: const MaterialApp(home: Scaffold(body: RouteSection())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fixy Logística · planilla 16523'), findsOneWidget);
    expect(find.byKey(const ValueKey('receipt_banner')), findsOneWidget);

    // The stage and the button share the name "Recibir paquetes".
    final receiptButton = find.descendant(
      of: find.byKey(const ValueKey('receipt_banner')),
      matching: find.text('Recibir paquetes'),
    );
    expect(receiptButton, findsOneWidget);
    await tester.tap(receiptButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('receipt_4')));
    await tester.pumpAndSettle();
    expect(find.text('Recibí 3 guías (4 bultos)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('receipt_4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm_receipt_button')));
    await tester.pumpAndSettle();

    expect(repository.route!.status, RouteStatus.inProgress);
    expect(find.byKey(const ValueKey('receipt_banner')), findsNothing);

    // A stop with only a plus code opens a Maps search.
    await _tapStop(tester, 2);
    await tester.tap(find.byKey(const ValueKey('open_maps_button')));
    await tester.pumpAndSettle();
    expect(maps.calls, ['search:GFFQ+VMF, Coronel Oviedo, Paraguay']);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A stop with coordinates opens directions, then the delivery is recorded.
    await _tapStop(tester, 1);
    await tester.tap(find.byKey(const ValueKey('open_maps_button')));
    await tester.pumpAndSettle();
    expect(maps.calls.last, 'directions:-25.468357,-56.46847');

    await tester.tap(find.byKey(const ValueKey('deliver_button_1')));
    await tester.pumpAndSettle();
    expect(find.text('180000'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delivery_confirm_button')));
    await tester.pumpAndSettle();

    final saved = repository.route!.shipmentById(1)!;
    expect(saved.status, ShipmentStatus.delivered);
    expect(saved.collectedAmount, 180000);
    expect(find.text('Entregada'), findsOneWidget);
    expect(find.byKey(const ValueKey('deliver_button_1')), findsNothing);
  });

  testWidgets('requires a reason and a note for "otro motivo"', (tester) async {
    final repository = FakeLogisticsRepository(
      route: FakeLogisticsRepository.sampleRoute(
        status: RouteStatus.inProgress,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const FakeAuthRepository(artificialDelay: Duration.zero),
          ),
          logisticsRepositoryProvider.overrideWithValue(repository),
          pendingAttemptStoreProvider.overrideWithValue(
            InMemoryPendingAttemptStore(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: RouteSection())),
      ),
    );
    await tester.pumpAndSettle();

    await _tapStop(tester, 3);
    await tester.tap(find.byKey(const ValueKey('fail_button_3')));
    await tester.pumpAndSettle();

    FilledButton confirm() => tester.widget<FilledButton>(
      find.byKey(const ValueKey('failure_confirm_button')),
    );
    expect(confirm().onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('failure_reason_OTHER')));
    await tester.pumpAndSettle();
    expect(confirm().onPressed, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('failure_note_field')),
      'Portón cerrado, perro suelto',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('failure_confirm_button')));
    await tester.pumpAndSettle();

    final saved = repository.route!.shipmentById(3)!;
    expect(saved.status, ShipmentStatus.failed);
    expect(saved.lastAttempt!.reason, 'OTHER');
    expect(saved.lastAttempt!.note, 'Portón cerrado, perro suelto');
  });

  testWidgets('keeps an offline delivery on the phone and resends it', (
    tester,
  ) async {
    final repository = FakeLogisticsRepository(
      route: FakeLogisticsRepository.sampleRoute(
        status: RouteStatus.inProgress,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const FakeAuthRepository(artificialDelay: Duration.zero),
          ),
          logisticsRepositoryProvider.overrideWithValue(repository),
          pendingAttemptStoreProvider.overrideWithValue(
            InMemoryPendingAttemptStore(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: RouteSection())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('next_stop_card')), findsOneWidget);

    repository.offline = true;
    await _tapStop(tester, 1);
    await tester.tap(find.byKey(const ValueKey('deliver_button_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delivery_confirm_button')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('pending_sync_banner')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey('pending_sync_banner')), findsOneWidget);
    expect(
      repository.route!.shipmentById(1)!.status,
      isNot(ShipmentStatus.delivered),
    );

    await tester.tap(find.text('Ver y reintentar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Guardado en el dispositivo'), findsWidgets);
    expect(find.byKey(const ValueKey('retry_pending_button')), findsOneWidget);

    repository.offline = false;
    await tester.tap(find.byKey(const ValueKey('retry_pending_button')));
    await tester.pumpAndSettle();
    expect(
      find.text('Todo enviado. No hay operaciones pendientes.'),
      findsOneWidget,
    );
    expect(repository.route!.shipmentById(1)!.status, ShipmentStatus.delivered);
  });

  testWidgets('builds only the visible stops of a long sheet', (tester) async {
    const stopCount = 120;
    final repository = FakeLogisticsRepository(
      route: LogisticsRoute(
        id: 9,
        status: RouteStatus.inProgress,
        version: 0,
        businessDate: '2026-11-12',
        carrierName: 'Fixy Logística',
        sheetNumber: '16523',
        stops: [
          for (var id = 1; id <= stopCount; id++)
            RouteStop(
              id: id,
              sequence: id,
              addressText: 'Calle Ficticia $id',
              shipments: [
                LogisticsShipment(
                  id: id,
                  trackingNumber: '${700000 + id}',
                  packages: 1,
                  amountToCollect: 100000,
                  collectedAmount: 0,
                  status: ShipmentStatus.received,
                  collectionStatus: CollectionStatus.pending,
                ),
              ],
            ),
        ],
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            const FakeAuthRepository(artificialDelay: Duration.zero),
          ),
          logisticsRepositoryProvider.overrideWithValue(repository),
          pendingAttemptStoreProvider.overrideWithValue(
            InMemoryPendingAttemptStore(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: RouteSection())),
      ),
    );
    await tester.pumpAndSettle();

    final built = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('stop_card_'),
    );
    expect(built.evaluate().length, lessThan(20));

    // The last stop is built when it scrolls into view and still opens.
    final last = find.byKey(const ValueKey('stop_card_$stopCount'));
    await tester.scrollUntilVisible(
      last,
      600,
      maxScrolls: 100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(find.text('Parada $stopCount'), findsOneWidget);
  });
}
