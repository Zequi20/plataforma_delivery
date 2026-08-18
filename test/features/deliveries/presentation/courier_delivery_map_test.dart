import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_location.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/widgets/courier_delivery_map.dart';

void main() {
  testWidgets('shows the courier and customer markers together', (
    tester,
  ) async {
    final courierLocation = _courierLocation(
      latitude: -25.28646,
      longitude: -57.647,
    );
    const customerLocation = DeliveryLocation(
      address: 'Tte. Vera 826',
      latitude: -25.2924,
      longitude: -57.5931,
    );

    await tester.pumpWidget(
      _TestApp(
        courierLocation: courierLocation,
        pickupLocation: const DeliveryLocation(address: 'Comercio'),
        dropoffLocation: customerLocation,
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('courier_delivery_map')), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(
      _markerPoint(tester, 'courier_location_marker'),
      LatLng(courierLocation.latitude, courierLocation.longitude),
    );
    expect(
      _markerPoint(tester, 'customer_location_marker'),
      const LatLng(-25.2924, -57.5931),
    );
  });

  testWidgets('updates the courier marker when a newer GPS sample arrives', (
    tester,
  ) async {
    const customerLocation = DeliveryLocation(
      address: 'Tte. Vera 826',
      latitude: -25.2924,
      longitude: -57.5931,
    );
    final firstLocation = _courierLocation(
      latitude: -25.28646,
      longitude: -57.647,
    );
    final nextLocation = _courierLocation(
      latitude: -25.287,
      longitude: -57.648,
    );

    await tester.pumpWidget(
      _TestApp(
        courierLocation: firstLocation,
        pickupLocation: const DeliveryLocation(address: 'Comercio'),
        dropoffLocation: customerLocation,
      ),
    );
    await tester.pump();

    await tester.pumpWidget(
      _TestApp(
        courierLocation: nextLocation,
        pickupLocation: const DeliveryLocation(address: 'Comercio'),
        dropoffLocation: customerLocation,
      ),
    );
    await tester.pump();

    expect(
      _markerPoint(tester, 'courier_location_marker'),
      LatLng(nextLocation.latitude, nextLocation.longitude),
    );
  });

  testWidgets('custom delivery shows only place A and place B', (tester) async {
    const pickupLocation = DeliveryLocation(
      address: 'Lugar A',
      latitude: -25.2822,
      longitude: -57.6351,
    );
    const dropoffLocation = DeliveryLocation(
      address: 'Lugar B',
      latitude: -25.29,
      longitude: -57.62,
    );

    await tester.pumpWidget(
      const _TestApp(
        courierLocation: null,
        pickupLocation: pickupLocation,
        dropoffLocation: dropoffLocation,
        isCustom: true,
      ),
    );
    await tester.pump();

    expect(
      _markerPoint(tester, 'custom_place_a_marker'),
      const LatLng(-25.2822, -57.6351),
    );
    expect(
      _markerPoint(tester, 'custom_place_b_marker'),
      const LatLng(-25.29, -57.62),
    );
    expect(find.byKey(const ValueKey('courier_location_marker')), findsNothing);
    expect(
      find.byKey(const ValueKey('customer_location_marker')),
      findsNothing,
    );
  });
}

LatLng _markerPoint(WidgetTester tester, String key) {
  final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
  return markerLayer.markers
      .singleWhere((marker) => marker.key == ValueKey(key))
      .point;
}

DeviceLocationResult _courierLocation({
  required double latitude,
  required double longitude,
}) {
  return DeviceLocationResult(
    latitude: latitude,
    longitude: longitude,
    accuracyMeters: 8,
    capturedAt: DateTime.utc(2026, 7, 20, 12),
  );
}

class _TestApp extends StatelessWidget {
  const _TestApp({
    required this.courierLocation,
    required this.pickupLocation,
    required this.dropoffLocation,
    this.isCustom = false,
  });

  final DeviceLocationResult? courierLocation;
  final DeliveryLocation pickupLocation;
  final DeliveryLocation dropoffLocation;
  final bool isCustom;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: CourierDeliveryMap(
          courierLocation: courierLocation,
          pickupLocation: pickupLocation,
          dropoffLocation: dropoffLocation,
          isCustom: isCustom,
        ),
      ),
    );
  }
}
