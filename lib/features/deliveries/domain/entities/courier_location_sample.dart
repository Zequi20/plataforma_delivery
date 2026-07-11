import 'package:flutter/foundation.dart';

@immutable
class CourierLocationSample {
  const CourierLocationSample({
    required this.latitude,
    required this.longitude,
    required this.capturedAt,
    this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final DateTime capturedAt;
}
