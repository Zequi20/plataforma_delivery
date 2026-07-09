import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/location/device_location_service.dart';
import '../../../../core/network/dio_provider.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../data/repositories/api_deliveries_repository.dart';
import '../../domain/entities/courier_dashboard_snapshot.dart';
import '../../domain/entities/delivery_task.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../../domain/repositories/deliveries_repository.dart';

final deliveriesRepositoryProvider = Provider<DeliveriesRepository>((ref) {
  return ApiDeliveriesRepository(dio: ref.read(dioProvider));
});

final courierDashboardViewModelProvider =
    AsyncNotifierProvider<CourierDashboardViewModel, CourierDashboardState>(
      CourierDashboardViewModel.new,
    );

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

class CourierDashboardViewModel extends AsyncNotifier<CourierDashboardState> {
  @override
  Future<CourierDashboardState> build() async {
    final snapshot = await _loadSnapshot();
    return CourierDashboardState(snapshot: snapshot);
  }

  Future<void> refresh() async {
    state = const AsyncLoading<CourierDashboardState>();
    state = await AsyncValue.guard(() async {
      final snapshot = await _loadSnapshot();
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
      final snapshot = await _loadSnapshot();
      state = AsyncData(
        current.copyWith(
          snapshot: snapshot.copyWithShiftOnline(isOnline),
          isUpdating: false,
          noticeMessage: isOnline
              ? 'Disponibilidad activada.'
              : 'Disponibilidad pausada.',
        ),
      );
    } catch (error) {
      state = AsyncData(
        current.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
    }
  }

  Future<void> acceptDelivery(DeliveryTask delivery) async {
    final current = state.asData?.value;
    if (current == null) return;

    state = AsyncData(
      current.copyWith(isUpdating: true, clearError: true, clearNotice: true),
    );
    try {
      await ref
          .read(deliveriesRepositoryProvider)
          .acceptDelivery(
            orderId: delivery.id,
            expectedVersion: delivery.version,
          );
      final snapshot = await _loadSnapshot();
      state = AsyncData(
        current.copyWith(
          snapshot: snapshot,
          isUpdating: false,
          noticeMessage: 'Entrega ${delivery.code} aceptada.',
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

    state = AsyncData(
      current.copyWith(isUpdating: true, clearError: true, clearNotice: true),
    );
    try {
      await ref
          .read(deliveriesRepositoryProvider)
          .updateDeliveryStatus(
            orderId: delivery.id,
            status: nextStatus,
            expectedVersion: delivery.version,
          );
      final snapshot = await _loadSnapshot();
      state = AsyncData(
        current.copyWith(
          snapshot: snapshot,
          isUpdating: false,
          noticeMessage: 'Entrega ${delivery.code}: ${nextStatus.label}.',
        ),
      );
    } catch (error) {
      state = AsyncData(
        current.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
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
          noticeMessage: 'Ubicacion capturada.',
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

  Future<CourierDashboardSnapshot> _loadSnapshot() {
    return ref
        .read(deliveriesRepositoryProvider)
        .loadDashboard(courierId: _courierId);
  }

  String? get _courierId {
    return ref.read(authViewModelProvider).user?.courierId;
  }

  DeliveryTaskStatus? _nextStatusFor(DeliveryTaskStatus status) {
    switch (status) {
      case DeliveryTaskStatus.assigned:
      case DeliveryTaskStatus.headingToMerchant:
        return DeliveryTaskStatus.pickedUp;
      case DeliveryTaskStatus.pickedUp:
        return DeliveryTaskStatus.headingToCustomer;
      case DeliveryTaskStatus.headingToCustomer:
        return DeliveryTaskStatus.delivered;
      case DeliveryTaskStatus.available:
      case DeliveryTaskStatus.delivered:
      case DeliveryTaskStatus.cancelled:
        return null;
    }
  }

  String _messageFor(Object error) {
    if (error is DeliveriesException) return error.message;
    if (error is DeviceLocationException) return error.message;
    return 'No se pudo completar la accion.';
  }
}

extension on CourierDashboardSnapshot {
  CourierDashboardSnapshot copyWithShiftOnline(bool isOnline) {
    return CourierDashboardSnapshot(
      shift: shift.copyWith(isOnline: isOnline),
      availableDeliveries: availableDeliveries,
      assignedDeliveries: assignedDeliveries,
      completedDeliveries: completedDeliveries,
      cancelledDeliveries: cancelledDeliveries,
    );
  }
}
