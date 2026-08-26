import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/core/location/external_map_launcher.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/pages/courier_shell_page.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';

class _FixedLocationService implements DeviceLocationService {
  const _FixedLocationService(this.location);

  final DeviceLocationResult location;

  @override
  Future<DeviceLocationResult> getCurrentLocation() async => location;
}

class _RecordingMapLauncher implements ExternalMapLauncher {
  double? originLatitude;
  double? originLongitude;
  double? destinationLatitude;
  double? destinationLongitude;

  @override
  Future<bool> openDirections({
    double? originLatitude,
    double? originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    this.originLatitude = originLatitude;
    this.originLongitude = originLongitude;
    this.destinationLatitude = destinationLatitude;
    this.destinationLongitude = destinationLongitude;
    return true;
  }
}

void main() {
  testWidgets('delivery detail shows route, products and opens Google Maps', (
    tester,
  ) async {
    final courierLocation = DeviceLocationResult(
      latitude: -25.28646,
      longitude: -57.647,
      accuracyMeters: 8,
      capturedAt: DateTime.utc(2026, 7, 20, 12),
    );
    final mapLauncher = _RecordingMapLauncher();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deliveriesRepositoryProvider.overrideWithValue(
            FakeDeliveriesRepository(artificialDelay: Duration.zero),
          ),
          deviceLocationServiceProvider.overrideWithValue(
            _FixedLocationService(courierLocation),
          ),
          externalMapLauncherProvider.overrideWithValue(mapLauncher),
        ],
        child: const MaterialApp(home: CourierShellPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pizza Norte').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(const ValueKey('delivery_map_card')), findsOneWidget);
    final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(
      markerLayer.markers.map((marker) => marker.key),
      containsAll(const [
        ValueKey('courier_location_marker'),
        ValueKey('customer_location_marker'),
      ]),
    );
    expect(find.text('Tu ubicación'), findsOneWidget);
    expect(find.text('Cliente'), findsWidgets);

    final button = find.byKey(const ValueKey('open_google_maps_button'));
    await Scrollable.ensureVisible(
      tester.element(button),
      alignment: 0.25,
      duration: Duration.zero,
    );
    await tester.pump();
    await tester.tap(button);
    await tester.pump();

    expect(mapLauncher.originLatitude, courierLocation.latitude);
    expect(mapLauncher.originLongitude, courierLocation.longitude);
    expect(mapLauncher.destinationLatitude, -25.2924);
    expect(mapLauncher.destinationLongitude, -57.5931);

    await tester.dragUntilVisible(
      find.byKey(const ValueKey('order_summary_card')),
      find.byType(ListView),
      const Offset(0, -400),
    );
    await tester.pump();

    expect(find.text('Productos'), findsOneWidget);
    expect(find.text('Pizza grande pepperoni'), findsOneWidget);
    expect(find.text('Cantidad: 2'), findsOneWidget);
    expect(find.text('₲ 65.000 c/u'), findsOneWidget);
    expect(find.text('Subtotal: ₲ 130.000'), findsOneWidget);
    expect(find.text('Total del pedido'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('order_summary_card')),
        matching: find.text('₲ 148.000'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('custom delivery maps and opens only places A and B', (
    tester,
  ) async {
    final courierLocation = DeviceLocationResult(
      latitude: -25.28646,
      longitude: -57.647,
      accuracyMeters: 8,
      capturedAt: DateTime.utc(2026, 7, 20, 12),
    );
    final mapLauncher = _RecordingMapLauncher();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deliveriesRepositoryProvider.overrideWithValue(
            FakeDeliveriesRepository(artificialDelay: Duration.zero),
          ),
          deviceLocationServiceProvider.overrideWithValue(
            _FixedLocationService(courierLocation),
          ),
          externalMapLauncherProvider.overrideWithValue(mapLauncher),
        ],
        child: const MaterialApp(home: CourierShellPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Negocio externo X').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(
      markerLayer.markers.map((marker) => marker.key),
      containsAll(const [
        ValueKey('custom_place_a_marker'),
        ValueKey('custom_place_b_marker'),
      ]),
    );
    expect(
      markerLayer.markers.map((marker) => marker.key),
      isNot(contains(const ValueKey('courier_location_marker'))),
    );
    expect(find.text('Lugar A'), findsOneWidget);
    expect(find.text('Lugar B'), findsOneWidget);

    final button = find.byKey(const ValueKey('open_google_maps_button'));
    await Scrollable.ensureVisible(
      tester.element(button),
      alignment: 0.25,
      duration: Duration.zero,
    );
    await tester.pump();
    await tester.tap(button);
    await tester.pump();

    expect(mapLauncher.originLatitude, -25.2822);
    expect(mapLauncher.originLongitude, -57.6351);
    expect(mapLauncher.destinationLatitude, -25.29);
    expect(mapLauncher.destinationLongitude, -57.62);
  });
}
