import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

final deviceLocationServiceProvider = Provider<DeviceLocationService>((ref) {
  return const GeolocatorDeviceLocationService();
});

enum DeviceLocationFailure {
  servicesDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class DeviceLocationException implements Exception {
  const DeviceLocationException({required this.failure, required this.message});

  final DeviceLocationFailure failure;
  final String message;
}

@immutable
class DeviceLocationResult {
  const DeviceLocationResult({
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

abstract class DeviceLocationService {
  Future<DeviceLocationResult> getCurrentLocation();
}

class GeolocatorDeviceLocationService implements DeviceLocationService {
  const GeolocatorDeviceLocationService({
    this.requestTimeout = const Duration(seconds: 12),
  });

  final Duration requestTimeout;

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    await _ensurePermissionGranted();
    await _ensureLocationServiceEnabled();

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: requestTimeout,
      );
      return DeviceLocationResult(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        capturedAt: position.timestamp,
      );
    } on TimeoutException {
      throw const DeviceLocationException(
        failure: DeviceLocationFailure.unavailable,
        message:
            'No se pudo obtener una ubicación con buena precisión a tiempo.',
      );
    } catch (_) {
      throw const DeviceLocationException(
        failure: DeviceLocationFailure.unavailable,
        message: 'No se pudo obtener tu ubicación actual.',
      );
    }
  }

  Future<void> _ensurePermissionGranted() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const DeviceLocationException(
        failure: DeviceLocationFailure.permissionDenied,
        message: 'Permite el acceso a ubicación para usar el GPS.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const DeviceLocationException(
        failure: DeviceLocationFailure.permissionDeniedForever,
        message:
            'La app no tiene permiso de ubicación. Habilítalo desde ajustes.',
      );
    }
  }

  Future<void> _ensureLocationServiceEnabled() async {
    final isEnabled = await Geolocator.isLocationServiceEnabled();
    if (!isEnabled) {
      throw const DeviceLocationException(
        failure: DeviceLocationFailure.servicesDisabled,
        message: 'Activa el GPS para capturar tu ubicación.',
      );
    }
  }
}
