import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

final externalMapLauncherProvider = Provider<ExternalMapLauncher>((ref) {
  return const GoogleMapsExternalMapLauncher();
});

abstract interface class ExternalMapLauncher {
  Future<bool> openDirections({
    double? originLatitude,
    double? originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  });
}

class GoogleMapsExternalMapLauncher implements ExternalMapLauncher {
  const GoogleMapsExternalMapLauncher();

  @override
  Future<bool> openDirections({
    double? originLatitude,
    double? originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) {
    return launchUrl(
      googleMapsDirectionsUri(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      ),
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    );
  }
}

Uri googleMapsDirectionsUri({
  double? originLatitude,
  double? originLongitude,
  required double destinationLatitude,
  required double destinationLongitude,
}) {
  if (!_areValidCoordinates(
    latitude: destinationLatitude,
    longitude: destinationLongitude,
  )) {
    throw ArgumentError('Las coordenadas del destino no son válidas.');
  }

  final queryParameters = <String, String>{
    'api': '1',
    'destination': '$destinationLatitude,$destinationLongitude',
    'travelmode': 'driving',
    'dir_action': 'navigate',
  };
  if (originLatitude != null &&
      originLongitude != null &&
      _areValidCoordinates(
        latitude: originLatitude,
        longitude: originLongitude,
      )) {
    queryParameters['origin'] = '$originLatitude,$originLongitude';
  }

  return Uri.https('www.google.com', '/maps/dir/', queryParameters);
}

bool _areValidCoordinates({
  required double latitude,
  required double longitude,
}) {
  return latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}
