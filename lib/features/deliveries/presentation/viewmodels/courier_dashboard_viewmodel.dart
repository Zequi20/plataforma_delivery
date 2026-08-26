import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/location/device_location_service.dart';
import '../../../../core/network/dio_provider.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../notifications/domain/entities/app_notification.dart';
import '../../../notifications/domain/notification_identity.dart';
import '../../../notifications/presentation/viewmodels/notification_center_viewmodel.dart';
import '../../data/repositories/api_deliveries_repository.dart';
import '../../domain/entities/courier_dashboard_snapshot.dart';
import '../../domain/entities/courier_location_sample.dart';
import '../../domain/entities/delivery_task.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../../domain/entities/delivery_update.dart';
import '../../domain/repositories/deliveries_repository.dart';

final deliveriesRepositoryProvider = Provider<DeliveriesRepository>((ref) {
  return ApiDeliveriesRepository(dio: ref.read(dioProvider));
});

final courierMapLocationProvider =
    FutureProvider.autoDispose<DeviceLocationResult>((ref) {
      return ref.watch(deviceLocationServiceProvider).getCurrentLocation();
    });

final courierDashboardViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      CourierDashboardViewModel,
      CourierDashboardState
    >(CourierDashboardViewModel.new);

@immutable
class CourierDashboardState {
  const CourierDashboardState({
    required this.snapshot,
    this.lastLocation,
    this.isUpdating = false,
    this.noticeMessage,
    this.errorMessage,
  });

  final CourierDashboardSnapshot snapshot;
  final DeviceLocationResult? lastLocation;
  final bool isUpdating;
  final String? noticeMessage;
  final String? errorMessage;

  CourierDashboardState copyWith({
    CourierDashboardSnapshot? snapshot,
    DeviceLocationResult? lastLocation,
    bool? isUpdating,
    String? noticeMessage,
    String? errorMessage,
    bool clearNotice = false,
    bool clearError = false,
  }) {
    return CourierDashboardState(
      snapshot: snapshot ?? this.snapshot,
      lastLocation: lastLocation ?? this.lastLocation,
      isUpdating: isUpdating ?? this.isUpdating,
      noticeMessage: clearNotice ? null : (noticeMessage ?? this.noticeMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CourierDashboardViewModel
    extends AutoDisposeAsyncNotifier<CourierDashboardState> {
  static const Duration _locationSharingInterval = Duration(seconds: 15);
  static const Duration _deliveryReconciliationDelay = Duration(
    milliseconds: 300,
  );

  StreamSubscription<DeliveryUpdate>? _deliveryUpdatesSubscription;
  Timer? _deliveryReconciliationTimer;
  Timer? _locationSharingTimer;
  String? _locationSharingOrderId;
  bool _isPublishingLocation = false;
  bool _isReconcilingDeliveries = false;
  bool _reconcileDeliveriesAgain = false;
  bool _isDisposed = false;
  bool _disposeRegistered = false;

  @override
  Future<CourierDashboardState> build() async {
    if (!_disposeRegistered) {
      _disposeRegistered = true;
      ref.onDispose(() {
        _isDisposed = true;
        _deliveryUpdatesSubscription?.cancel();
        _deliveryReconciliationTimer?.cancel();
        _locationSharingTimer?.cancel();
      });
    }

    await _deliveryUpdatesSubscription?.cancel();
    _deliveryUpdatesSubscription = null;
    _deliveryReconciliationTimer?.cancel();

    final pendingUpdates = <DeliveryUpdate>[];
    final accessToken = ref.watch(
      authViewModelProvider.select((auth) => auth.accessToken),
    );
    if (accessToken != null && accessToken.isNotEmpty) {
      _deliveryUpdatesSubscription = ref
          .read(deliveriesRepositoryProvider)
          .watchDeliveryUpdates(accessToken: accessToken)
          .listen(
            (update) {
              final delivery = update.delivery;
              final removedDeliveryId = update.removedDeliveryId;
              if (delivery != null) {
                if (update.kind == DeliveryUpdateKind.assigned) {
                  _addAssignmentNotification(delivery);
                }
                if (delivery.status == DeliveryTaskStatus.pickedUp) {
                  _startLocationSharing(delivery.id);
                } else if (delivery.status == DeliveryTaskStatus.delivered ||
                    delivery.status == DeliveryTaskStatus.canceled) {
                  _stopLocationSharing(delivery.id);
                }
              }
              if (removedDeliveryId != null) {
                _stopLocationSharing(removedDeliveryId);
              }
              final current = state.asData?.value;
              if (current == null) {
                pendingUpdates.add(update);
                return;
              }
              if (delivery != null) {
                state = AsyncData(
                  current.copyWith(
                    snapshot: current.snapshot.withDelivery(delivery),
                  ),
                );
              } else if (removedDeliveryId != null) {
                state = AsyncData(
                  current.copyWith(
                    snapshot: current.snapshot.withoutDelivery(
                      removedDeliveryId,
                    ),
                  ),
                );
              }
              if (update.requiresRefresh) {
                _scheduleDeliveryReconciliation();
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              debugPrint('Delivery stream error: $error');
            },
          );
    }
    var snapshot = await _loadSnapshot();
    var requiresRefresh = false;
    for (final update in pendingUpdates) {
      final delivery = update.delivery;
      if (delivery != null) {
        snapshot = snapshot.withDelivery(delivery);
      } else if (update.removedDeliveryId != null) {
        snapshot = snapshot.withoutDelivery(update.removedDeliveryId!);
      }
      requiresRefresh = requiresRefresh || update.requiresRefresh;
    }
    if (requiresRefresh) {
      try {
        snapshot = await _loadSnapshot();
      } catch (error) {
        debugPrint(
          'Delivery reconciliation during startup failed: ${_messageFor(error)}',
        );
      }
    }
    _syncLocationSharing(snapshot);
    return CourierDashboardState(snapshot: snapshot);
  }

  void _addAssignmentNotification(DeliveryTask delivery) {
    ref
        .read(notificationCenterProvider.notifier)
        .add(
          AppNotification(
            id: courierAssignmentNotificationId(delivery.id),
            title: 'Nuevo pedido asignado',
            body: '${delivery.code} · ${delivery.merchantName}',
            receivedAt: DateTime.now(),
            source: courierAssignmentNotificationSource,
          ),
        );
  }

  Future<void> refresh() async {
    state = const AsyncLoading<CourierDashboardState>();
    state = await AsyncValue.guard(() async {
      final snapshot = await _loadSnapshot();
      _syncLocationSharing(snapshot);
      return CourierDashboardState(snapshot: snapshot);
    });
  }

  Future<void> setAvailability(bool isOnline) async {
    final current = state.asData?.value;
    if (current == null) return;

    state = AsyncData(
      current.copyWith(isUpdating: true, clearError: true, clearNotice: true),
    );
    try {
      await ref
          .read(deliveriesRepositoryProvider)
          .setAvailability(isOnline: isOnline, courierId: _courierId);
      state = AsyncData(
        current.copyWith(
          snapshot: current.snapshot.copyWithShiftOnline(isOnline),
          isUpdating: false,
          noticeMessage: isOnline
              ? 'Ya estás disponible para recibir nuevas entregas.'
              : 'Tu disponibilidad quedó pausada. No recibirás nuevas entregas por ahora.',
        ),
      );
    } catch (error) {
      state = AsyncData(
        current.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
    }
  }

  Future<void> advanceDelivery(DeliveryTask delivery) async {
    final nextStatus = _nextStatusFor(delivery.status);
    if (nextStatus == null) return;

    final current = state.asData?.value;
    if (current == null) return;

    if (delivery.isCustom &&
        nextStatus == DeliveryTaskStatus.pickedUp &&
        !delivery.isPriceConfirmed) {
      state = AsyncData(
        current.copyWith(
          errorMessage:
              'Primero confirma el precio final para poder retirar este pedido.',
          clearNotice: true,
        ),
      );
      return;
    }

    state = AsyncData(
      current.copyWith(isUpdating: true, clearError: true, clearNotice: true),
    );
    try {
      final repository = ref.read(deliveriesRepositoryProvider);
      final DeliveryTask updated;
      DeviceLocationResult? sharedLocation;
      if (nextStatus == DeliveryTaskStatus.pickedUp) {
        sharedLocation = await ref
            .read(deviceLocationServiceProvider)
            .getCurrentLocation();
        await repository.updateCourierLocation(
          orderId: delivery.id,
          location: CourierLocationSample(
            latitude: sharedLocation.latitude,
            longitude: sharedLocation.longitude,
            accuracyMeters: sharedLocation.accuracyMeters,
            capturedAt: sharedLocation.capturedAt,
          ),
        );
      }
      updated = await repository.updateDeliveryStatus(
        orderId: delivery.id,
        status: nextStatus,
        expectedVersion: delivery.version,
      );
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          snapshot: latest.snapshot.withDelivery(updated),
          lastLocation: sharedLocation,
          isUpdating: false,
          noticeMessage: nextStatus == DeliveryTaskStatus.pickedUp
              ? 'La entrega ${delivery.code} ya está en camino. Compartiremos tu ubicación durante el recorrido.'
              : 'La entrega ${delivery.code} se completó con éxito.',
        ),
      );
      if (nextStatus == DeliveryTaskStatus.pickedUp) {
        _startLocationSharing(delivery.id);
      } else if (nextStatus == DeliveryTaskStatus.delivered ||
          nextStatus == DeliveryTaskStatus.canceled) {
        _stopLocationSharing(delivery.id);
      }
    } catch (error) {
      state = AsyncData(
        current.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
    }
  }

  Future<bool> confirmCustomPrice(DeliveryTask delivery, double total) async {
    final current = state.asData?.value;
    if (current == null) return false;
    final version = delivery.version;
    if (version == null) {
      state = AsyncData(
        current.copyWith(
          errorMessage:
              'Actualiza la lista y vuelve a intentar confirmar el precio.',
        ),
      );
      return false;
    }

    state = AsyncData(
      current.copyWith(isUpdating: true, clearError: true, clearNotice: true),
    );
    try {
      final updated = await ref
          .read(deliveriesRepositoryProvider)
          .confirmCustomPrice(
            orderId: delivery.id,
            total: total,
            expectedVersion: version,
          );
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          snapshot: latest.snapshot.withDelivery(updated),
          isUpdating: false,
          noticeMessage:
              'El precio final quedó confirmado y el cliente ya puede verlo.',
        ),
      );
      return true;
    } catch (error) {
      state = AsyncData(
        current.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
      return false;
    }
  }

  Future<void> captureLocation() async {
    final current = state.asData?.value;
    if (current == null) return;

    state = AsyncData(
      current.copyWith(isUpdating: true, clearError: true, clearNotice: true),
    );
    try {
      final location = await ref
          .read(deviceLocationServiceProvider)
          .getCurrentLocation();
      state = AsyncData(
        current.copyWith(
          lastLocation: location,
          isUpdating: false,
          noticeMessage: 'Tu ubicación se actualizó correctamente.',
        ),
      );
    } catch (error) {
      state = AsyncData(
        current.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
    }
  }

  void clearMessages() {
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(clearError: true, clearNotice: true));
  }

  void _startLocationSharing(String orderId) {
    if (_locationSharingOrderId == orderId &&
        _locationSharingTimer?.isActive == true) {
      return;
    }
    _locationSharingTimer?.cancel();
    _locationSharingOrderId = orderId;
    _locationSharingTimer = Timer.periodic(
      _locationSharingInterval,
      (_) => _publishLocationInBackground(orderId),
    );
  }

  void _syncLocationSharing(CourierDashboardSnapshot snapshot) {
    final activeTrip = snapshot.assignedDeliveries
        .where((delivery) => delivery.status == DeliveryTaskStatus.pickedUp)
        .firstOrNull;
    if (activeTrip != null) {
      _startLocationSharing(activeTrip.id);
      return;
    }
    _locationSharingTimer?.cancel();
    _locationSharingTimer = null;
    _locationSharingOrderId = null;
  }

  void _stopLocationSharing(String orderId) {
    if (_locationSharingOrderId != orderId) return;
    _locationSharingTimer?.cancel();
    _locationSharingTimer = null;
    _locationSharingOrderId = null;
  }

  Future<void> _publishLocationInBackground(String orderId) async {
    if (_locationSharingOrderId != orderId || _isPublishingLocation) return;
    _isPublishingLocation = true;
    try {
      final location = await ref
          .read(deviceLocationServiceProvider)
          .getCurrentLocation();
      await ref
          .read(deliveriesRepositoryProvider)
          .updateCourierLocation(
            orderId: orderId,
            location: CourierLocationSample(
              latitude: location.latitude,
              longitude: location.longitude,
              accuracyMeters: location.accuracyMeters,
              capturedAt: location.capturedAt,
            ),
          );
      final current = state.asData?.value;
      if (current != null && _locationSharingOrderId == orderId) {
        state = AsyncData(current.copyWith(lastLocation: location));
      }
    } catch (error) {
      debugPrint('Courier location update failed: ${_messageFor(error)}');
    } finally {
      _isPublishingLocation = false;
    }
  }

  Future<CourierDashboardSnapshot> _loadSnapshot() {
    return ref
        .read(deliveriesRepositoryProvider)
        .loadDashboard(courierId: _courierId);
  }

  void _scheduleDeliveryReconciliation() {
    if (_isDisposed) return;

    _deliveryReconciliationTimer?.cancel();
    _deliveryReconciliationTimer = Timer(_deliveryReconciliationDelay, () {
      _deliveryReconciliationTimer = null;
      unawaited(_reconcileDeliveries());
    });
  }

  Future<void> _reconcileDeliveries() async {
    if (_isDisposed) return;
    if (_isReconcilingDeliveries) {
      _reconcileDeliveriesAgain = true;
      return;
    }

    _isReconcilingDeliveries = true;
    try {
      final snapshot = await _loadSnapshot();
      if (_isDisposed) return;

      final current = state.asData?.value;
      if (current == null) {
        _reconcileDeliveriesAgain = true;
        return;
      }

      _syncLocationSharing(snapshot);
      state = AsyncData(current.copyWith(snapshot: snapshot));
    } catch (error) {
      debugPrint('Delivery reconciliation failed: ${_messageFor(error)}');
    } finally {
      _isReconcilingDeliveries = false;
      if (_reconcileDeliveriesAgain && !_isDisposed) {
        _reconcileDeliveriesAgain = false;
        _scheduleDeliveryReconciliation();
      }
    }
  }

  String? get _courierId {
    return ref.read(authViewModelProvider).user?.courierId;
  }

  DeliveryTaskStatus? _nextStatusFor(DeliveryTaskStatus status) {
    switch (status) {
      case DeliveryTaskStatus.assigned:
        return DeliveryTaskStatus.pickedUp;
      case DeliveryTaskStatus.pickedUp:
        return DeliveryTaskStatus.delivered;
      case DeliveryTaskStatus.placed:
      case DeliveryTaskStatus.confirmed:
      case DeliveryTaskStatus.delivered:
      case DeliveryTaskStatus.canceled:
        return null;
    }
  }

  String _messageFor(Object error) {
    if (error is DeliveriesException) return error.message;
    if (error is DeviceLocationException) return error.message;
    return 'No pudimos completar la acción. Intenta nuevamente.';
  }
}

extension on CourierDashboardSnapshot {
  CourierDashboardSnapshot copyWithShiftOnline(bool isOnline) {
    return CourierDashboardSnapshot(
      shift: shift.copyWith(isOnline: isOnline),
      assignedDeliveries: assignedDeliveries,
      completedDeliveries: completedDeliveries,
      cancelledDeliveries: cancelledDeliveries,
    );
  }

  CourierDashboardSnapshot withDelivery(DeliveryTask incoming) {
    final existing = _findById(incoming.id);
    if (existing != null &&
        existing.version != null &&
        incoming.version != null &&
        existing.version! > incoming.version!) {
      return this;
    }

    final delivery = existing == null
        ? incoming
        : _mergeDeliveryDetails(existing, incoming);
    final assigned = assignedDeliveries
        .where((item) => item.id != delivery.id)
        .toList();
    final completed = completedDeliveries
        .where((item) => item.id != delivery.id)
        .toList();
    final cancelled = cancelledDeliveries
        .where((item) => item.id != delivery.id)
        .toList();

    if (delivery.isActive) {
      assigned.insert(0, delivery);
    } else if (delivery.isDone) {
      completed.insert(0, delivery);
    } else if (delivery.status == DeliveryTaskStatus.canceled) {
      cancelled.insert(0, delivery);
    }

    final earnings = completed.fold<double>(
      0,
      (total, item) => total + (item.earningsAmount ?? 0),
    );
    return CourierDashboardSnapshot(
      shift: shift.copyWith(
        todayDeliveries: completed.length,
        todayEarnings: earnings,
      ),
      assignedDeliveries: List<DeliveryTask>.unmodifiable(assigned),
      completedDeliveries: List<DeliveryTask>.unmodifiable(completed),
      cancelledDeliveries: List<DeliveryTask>.unmodifiable(cancelled),
    );
  }

  CourierDashboardSnapshot withoutDelivery(String deliveryId) {
    final assigned = assignedDeliveries
        .where((delivery) => delivery.id != deliveryId)
        .toList(growable: false);
    final completed = completedDeliveries
        .where((delivery) => delivery.id != deliveryId)
        .toList(growable: false);
    final cancelled = cancelledDeliveries
        .where((delivery) => delivery.id != deliveryId)
        .toList(growable: false);
    final earnings = completed.fold<double>(
      0,
      (total, delivery) => total + (delivery.earningsAmount ?? 0),
    );

    return CourierDashboardSnapshot(
      shift: shift.copyWith(
        todayDeliveries: completed.length,
        todayEarnings: earnings,
      ),
      assignedDeliveries: List<DeliveryTask>.unmodifiable(assigned),
      completedDeliveries: List<DeliveryTask>.unmodifiable(completed),
      cancelledDeliveries: List<DeliveryTask>.unmodifiable(cancelled),
    );
  }

  DeliveryTask? _findById(String id) {
    for (final delivery in <DeliveryTask>[
      ...assignedDeliveries,
      ...completedDeliveries,
      ...cancelledDeliveries,
    ]) {
      if (delivery.id == id) return delivery;
    }
    return null;
  }

  DeliveryTask _mergeDeliveryDetails(
    DeliveryTask existing,
    DeliveryTask incoming,
  ) {
    final shouldPreserveItems =
        incoming.items.isEmpty && existing.items.isNotEmpty;
    return incoming.copyWith(
      merchantName: incoming.merchantName == 'Comercio'
          ? existing.merchantName
          : incoming.merchantName,
      customerName: incoming.customerName == 'Cliente'
          ? existing.customerName
          : incoming.customerName,
      pickup: incoming.pickup.address == 'Retiro'
          ? existing.pickup
          : incoming.pickup,
      dropoff: incoming.dropoff.address == 'Entrega'
          ? existing.dropoff
          : incoming.dropoff,
      distanceKm: incoming.distanceKm ?? existing.distanceKm,
      earningsAmount: incoming.earningsAmount ?? existing.earningsAmount,
      createdAt: incoming.createdAt ?? existing.createdAt,
      estimatedPickupAt:
          incoming.estimatedPickupAt ?? existing.estimatedPickupAt,
      estimatedDropoffAt:
          incoming.estimatedDropoffAt ?? existing.estimatedDropoffAt,
      notes: incoming.notes ?? existing.notes,
      isCustom: incoming.isCustom || existing.isCustom,
      productDescription:
          incoming.productDescription ?? existing.productDescription,
      contactPhone: incoming.contactPhone ?? existing.contactPhone,
      estimatedDeliveryCost:
          incoming.estimatedDeliveryCost ?? existing.estimatedDeliveryCost,
      finalTotal: incoming.finalTotal ?? existing.finalTotal,
      itemsCount: shouldPreserveItems
          ? existing.itemsCount
          : incoming.itemsCount,
      items: shouldPreserveItems ? existing.items : incoming.items,
      priceStatus: incoming.priceStatus,
    );
  }
}
