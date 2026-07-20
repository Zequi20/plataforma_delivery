import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/location/device_location_service.dart';
import '../../domain/entities/delivery_location.dart';

class CourierDeliveryMap extends StatefulWidget {
  const CourierDeliveryMap({
    super.key,
    required this.courierLocation,
    required this.customerLocation,
  });

  final DeviceLocationResult? courierLocation;
  final DeliveryLocation customerLocation;

  @override
  State<CourierDeliveryMap> createState() => _CourierDeliveryMapState();
}

class _CourierDeliveryMapState extends State<CourierDeliveryMap> {
  static const double _initialZoom = 16;

  late final MapController _mapController;
  bool _isMapReady = false;

  LatLng? get _courierPoint {
    final location = widget.courierLocation;
    if (location == null) return null;
    return _validPoint(location.latitude, location.longitude);
  }

  LatLng? get _customerPoint {
    return _validPoint(
      widget.customerLocation.latitude,
      widget.customerLocation.longitude,
    );
  }

  LatLng? get _initialCenter => _courierPoint ?? _customerPoint;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
  }

  @override
  void didUpdateWidget(covariant CourierDeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final courierDidMove =
        oldWidget.courierLocation?.latitude !=
            widget.courierLocation?.latitude ||
        oldWidget.courierLocation?.longitude !=
            widget.courierLocation?.longitude;
    final customerDidMove =
        oldWidget.customerLocation.latitude !=
            widget.customerLocation.latitude ||
        oldWidget.customerLocation.longitude !=
            widget.customerLocation.longitude;
    if ((!courierDidMove && !customerDidMove) || !_isMapReady) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isMapReady) _showLocations();
    });
  }

  void _showLocations() {
    final courierPoint = _courierPoint;
    final customerPoint = _customerPoint;
    final points = <LatLng>[?courierPoint, ?customerPoint];
    if (points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.single, _mapController.camera.zoom);
      return;
    }

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.all(48),
        maxZoom: _initialZoom,
      ),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final courierPoint = _courierPoint;
    final customerPoint = _customerPoint;
    final initialCenter = _initialCenter;
    if (initialCenter == null) {
      return const SizedBox.shrink();
    }

    return Semantics(
      label: courierPoint == null || customerPoint == null
          ? 'Mapa con una ubicación de la entrega'
          : 'Mapa con las ubicaciones del repartidor y del cliente',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          key: const ValueKey('courier_delivery_map'),
          height: 220,
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: _initialZoom,
              minZoom: 4,
              maxZoom: 19,
              keepAlive: true,
              onMapReady: () {
                _isMapReady = true;
                if (courierPoint != null && customerPoint != null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && _isMapReady) _showLocations();
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.y4pido.repartidor',
              ),
              MarkerLayer(
                markers: [
                  if (courierPoint != null)
                    Marker(
                      key: const ValueKey('courier_location_marker'),
                      point: courierPoint,
                      width: 52,
                      height: 52,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorScheme.onPrimary,
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colorScheme.shadow.withValues(alpha: 0.24),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.delivery_dining_rounded,
                          color: colorScheme.onPrimary,
                          size: 28,
                        ),
                      ),
                    ),
                  if (customerPoint != null)
                    Marker(
                      key: const ValueKey('customer_location_marker'),
                      point: customerPoint,
                      width: 48,
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.tertiaryContainer,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colorScheme.onTertiaryContainer,
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colorScheme.shadow.withValues(alpha: 0.24),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.person_pin_circle_rounded,
                          color: colorScheme.onTertiaryContainer,
                          size: 27,
                        ),
                      ),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.bottomRight,
                child: SafeArea(
                  minimum: const EdgeInsets.all(4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colorScheme.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

LatLng? _validPoint(double? latitude, double? longitude) {
  if (latitude == null ||
      longitude == null ||
      !latitude.isFinite ||
      !longitude.isFinite ||
      latitude < -90 ||
      latitude > 90 ||
      longitude < -180 ||
      longitude > 180) {
    return null;
  }
  return LatLng(latitude, longitude);
}
