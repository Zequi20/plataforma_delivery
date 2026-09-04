import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/location/device_location_service.dart';
import '../../domain/entities/delivery_location.dart';

class CourierDeliveryMap extends StatefulWidget {
  const CourierDeliveryMap({
    super.key,
    required this.courierLocation,
    required this.pickupLocation,
    required this.dropoffLocation,
    required this.isCustom,
  });

  final DeviceLocationResult? courierLocation;
  final DeliveryLocation pickupLocation;
  final DeliveryLocation dropoffLocation;
  final bool isCustom;

  @override
  State<CourierDeliveryMap> createState() => _CourierDeliveryMapState();
}

class _CourierDeliveryMapState extends State<CourierDeliveryMap> {
  static const double _initialZoom = 16;

  late final MapController _mapController;
  bool _isMapReady = false;

  LatLng? get _originPoint {
    if (widget.isCustom) {
      return _validPoint(
        widget.pickupLocation.latitude,
        widget.pickupLocation.longitude,
      );
    }
    final location = widget.courierLocation;
    if (location == null) return null;
    return _validPoint(location.latitude, location.longitude);
  }

  LatLng? get _destinationPoint {
    return _validPoint(
      widget.dropoffLocation.latitude,
      widget.dropoffLocation.longitude,
    );
  }

  LatLng? get _initialCenter => _originPoint ?? _destinationPoint;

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
    final pickupDidMove =
        oldWidget.pickupLocation.latitude != widget.pickupLocation.latitude ||
        oldWidget.pickupLocation.longitude != widget.pickupLocation.longitude;
    final dropoffDidMove =
        oldWidget.dropoffLocation.latitude != widget.dropoffLocation.latitude ||
        oldWidget.dropoffLocation.longitude != widget.dropoffLocation.longitude;
    final mapModeChanged = oldWidget.isCustom != widget.isCustom;
    if ((!courierDidMove &&
            !pickupDidMove &&
            !dropoffDidMove &&
            !mapModeChanged) ||
        !_isMapReady) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isMapReady) _showLocations();
    });
  }

  void _showLocations() {
    final originPoint = _originPoint;
    final destinationPoint = _destinationPoint;
    final points = <LatLng>[?originPoint, ?destinationPoint];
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
    final originPoint = _originPoint;
    final destinationPoint = _destinationPoint;
    final initialCenter = _initialCenter;
    if (initialCenter == null) {
      return const SizedBox.shrink();
    }

    return Semantics(
      label: originPoint == null || destinationPoint == null
          ? 'Mapa con una ubicación de la entrega'
          : widget.isCustom
          ? 'Mapa con el lugar de compra y el lugar de entrega del pedido'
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
                if (originPoint != null && destinationPoint != null) {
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
                  if (originPoint != null)
                    Marker(
                      key: ValueKey(
                        widget.isCustom
                            ? 'custom_place_a_marker'
                            : 'courier_location_marker',
                      ),
                      point: originPoint,
                      width: 52,
                      height: 52,
                      child: _MapMarkerBadge(
                        label: widget.isCustom
                            ? 'Lugar de compra'
                            : 'Tu ubicación',
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                        symbol: widget.isCustom ? 'C' : null,
                        icon: Icons.delivery_dining_rounded,
                        iconSize: 28,
                      ),
                    ),
                  if (destinationPoint != null)
                    Marker(
                      key: ValueKey(
                        widget.isCustom
                            ? 'custom_place_b_marker'
                            : 'customer_location_marker',
                      ),
                      point: destinationPoint,
                      width: 48,
                      height: 48,
                      child: _MapMarkerBadge(
                        label: widget.isCustom ? 'Lugar de entrega' : 'Cliente',
                        backgroundColor: colorScheme.tertiaryContainer,
                        foregroundColor: colorScheme.onTertiaryContainer,
                        symbol: widget.isCustom ? 'E' : null,
                        icon: Icons.person_pin_circle_rounded,
                        iconSize: 27,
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

class _MapMarkerBadge extends StatelessWidget {
  const _MapMarkerBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.icon,
    required this.iconSize,
    this.symbol,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData icon;
  final double iconSize;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          border: Border.all(color: foregroundColor, width: 3),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.shadow.withValues(alpha: 0.24),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: symbol == null
            ? Icon(icon, color: foregroundColor, size: iconSize)
            : Center(
                child: Text(
                  symbol!,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w800,
                  ),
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
