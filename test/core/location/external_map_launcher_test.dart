import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/external_map_launcher.dart';

void main() {
  test('builds a Google Maps route from the courier to the customer', () {
    final uri = googleMapsDirectionsUri(
      originLatitude: -25.28646,
      originLongitude: -57.647,
      destinationLatitude: -25.2924,
      destinationLongitude: -57.5931,
    );

    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/dir/');
    expect(uri.queryParameters, <String, String>{
      'api': '1',
      'destination': '-25.2924,-57.5931',
      'travelmode': 'driving',
      'dir_action': 'navigate',
      'origin': '-25.28646,-57.647',
    });
  });

  test('lets Google Maps use the current position when origin is absent', () {
    final uri = googleMapsDirectionsUri(
      destinationLatitude: -25.2924,
      destinationLongitude: -57.5931,
    );

    expect(uri.queryParameters['destination'], '-25.2924,-57.5931');
    expect(uri.queryParameters, isNot(contains('origin')));
  });

  test('rejects invalid destination coordinates', () {
    expect(
      () => googleMapsDirectionsUri(
        destinationLatitude: 100,
        destinationLongitude: -57.5931,
      ),
      throwsArgumentError,
    );
  });
}
