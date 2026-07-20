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
        customerLocation: customerLocation,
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
        customerLocation: customerLocation,
      ),
    );
    await tester.pump();

    await tester.pumpWidget(
      _TestApp(
        courierLocation: nextLocation,
        customerLocation: customerLocation,
      ),
    );
    await tester.pump();

    expect(
      _markerPoint(tester, 'courier_location_marker'),
      LatLng(nextLocation.latitude, nextLocation.longitude),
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
    required this.customerLocation,
  });

  final DeviceLocationResult courierLocation;
  final DeliveryLocation customerLocation;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: CourierDeliveryMap(
          courierLocation: courierLocation,
          customerLocation: customerLocation,
        ),
      ),
    );
  }
}
