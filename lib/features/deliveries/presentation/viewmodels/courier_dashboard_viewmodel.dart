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
import '../../domain/entities/courier_offer.dart';
import '../../domain/entities/courier_location_sample.dart';
import '../../domain/entities/delivery_task.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../../domain/entities/delivery_update.dart';
import '../../domain/repositories/deliveries_repository.dart';
import '../utils/delivery_status_presenter.dart';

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
    this.currentOffer,
    this.offerRemainingSeconds = 0,
    this.isRespondingToOffer = false,
    this.isUpdating = false,
    this.noticeMessage,
    this.errorMessage,
  });

  final CourierDashboardSnapshot snapshot;
  final DeviceLocationResult? lastLocation;
  final CourierOffer? currentOffer;
  final int offerRemainingSeconds;
  final bool isRespondingToOffer;
  final bool isUpdating;
  final String? noticeMessage;
  final String? errorMessage;

  CourierDashboardState copyWith({
    CourierDashboardSnapshot? snapshot,
    DeviceLocationResult? lastLocation,
    CourierOffer? currentOffer,
    int? offerRemainingSeconds,
    bool? isRespondingToOffer,
    bool? isUpdating,
    String? noticeMessage,
    String? errorMessage,
    bool clearNotice = false,
    bool clearError = false,
    bool clearOffer = false,
  }) {
    return CourierDashboardState(
      snapshot: snapshot ?? this.snapshot,
      lastLocation: lastLocation ?? this.lastLocation,
      currentOffer: clearOffer ? null : (currentOffer ?? this.currentOffer),
      offerRemainingSeconds: clearOffer
          ? 0
          : (offerRemainingSeconds ?? this.offerRemainingSeconds),
      isRespondingToOffer: isRespondingToOffer ?? this.isRespondingToOffer,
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
  static const Duration _offerTimerInterval = Duration(milliseconds: 250);

  StreamSubscription<DeliveryUpdate>? _deliveryUpdatesSubscription;
  Timer? _deliveryReconciliationTimer;
  Timer? _locationSharingTimer;
  Timer? _offerTimer;
  String? _locationSharingOrderId;
  Duration _serverClockOffset = Duration.zero;
  int _offerRevision = 0;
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
        _offerTimer?.cancel();
      });
    }

    await _deliveryUpdatesSubscription?.cancel();
    _deliveryUpdatesSubscription = null;
    _deliveryReconciliationTimer?.cancel();
    _offerTimer?.cancel();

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
              if (update.kind == DeliveryUpdateKind.offerCreated ||
                  update.kind == DeliveryUpdateKind.offerClosed) {
                final current = state.asData?.value;
                if (current == null) {
                  pendingUpdates.add(update);
                } else {
                  _applyCourierOfferUpdate(update, current);
                }
                if (update.requiresRefresh) {
                  _scheduleDeliveryReconciliation();
                }
                return;
              }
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
    final snapshotFuture = _loadSnapshot();
    final offerFuture = _loadCurrentCourierOfferSafely();
    var snapshot = await snapshotFuture;
    var currentOffer = await offerFuture;
    var offer = currentOffer?.offer;
    if (currentOffer != null) {
      _calibrateServerClock(currentOffer.serverNow);
    }
    var requiresRefresh = false;
    for (final update in pendingUpdates) {
      if (update.kind == DeliveryUpdateKind.offerCreated) {
        final incomingOffer = update.offer;
        final serverNow = update.serverNow;
        if (incomingOffer != null && serverNow != null) {
          _calibrateServerClock(serverNow);
          offer = incomingOffer;
        }
        continue;
      }
      if (update.kind == DeliveryUpdateKind.offerClosed) {
        final serverNow = update.serverNow;
        if (serverNow != null) _calibrateServerClock(serverNow);
        if (offer?.id == update.closedOfferId) offer = null;
        requiresRefresh = requiresRefresh || update.requiresRefresh;
        continue;
      }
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
    final remainingSeconds = offer == null ? 0 : _remainingSeconds(offer);
    if (remainingSeconds <= 0) offer = null;
    if (offer != null) _startOfferTimer();
    return CourierDashboardState(
      snapshot: snapshot,
      currentOffer: offer,
      offerRemainingSeconds: offer == null ? 0 : remainingSeconds,
    );
  }

  void _addAssignmentNotification(DeliveryTask delivery) {
    final presentation = DeliveryStatusPresenter.presentation(
      delivery.status,
      rawStatus: delivery.rawStatus,
    );
    ref
        .read(notificationCenterProvider.notifier)
        .add(
          AppNotification(
            id: courierAssignmentNotificationId(delivery.id),
            title: presentation.title,
            body:
                'Pedido ${delivery.code} de ${delivery.merchantName}. '
                '${presentation.message}',
            receivedAt: DateTime.now().toUtc(),
            source: courierAssignmentNotificationSource,
          ),
        );
  }

  void _addOfferNotification(CourierOffer offer) {
    ref
        .read(notificationCenterProvider.notifier)
        .add(
          AppNotification(
            id: courierOfferNotificationId(offer.id),
            title: 'Nuevo pedido disponible',
            body:
                'Pedido ${offer.order.code} de ${offer.order.merchantName}. '
                'Responde antes de que termine el tiempo.',
            receivedAt: DateTime.now().toUtc(),
            source: courierOfferNotificationSource,
          ),
        );
  }

  Future<void> acceptCurrentOffer() async {
    final current = state.asData?.value;
    final offer = current?.currentOffer;
    if (current == null || offer == null || current.isRespondingToOffer) return;
    if (_remainingSeconds(offer) <= 0) {
      _clearExpiredOffer(current);
      return;
    }

    state = AsyncData(
      current.copyWith(
        isRespondingToOffer: true,
        clearError: true,
        clearNotice: true,
      ),
    );
    try {
      final delivery = await ref
          .read(deliveriesRepositoryProvider)
          .acceptCourierOffer(offerId: offer.id);
      _offerTimer?.cancel();
      _offerRevision++;
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          snapshot: latest.snapshot.withDelivery(delivery),
          isRespondingToOffer: false,
          clearOffer: true,
          noticeMessage:
              'Aceptaste el pedido ${delivery.code}. Ya aparece en tus entregas.',
        ),
      );
    } catch (error) {
      final latest = state.asData?.value ?? current;
      final terminal = error is CourierOfferException && error.isTerminal;
      if (terminal) {
        _offerTimer?.cancel();
        _offerRevision++;
      }
      state = AsyncData(
        latest.copyWith(
          isRespondingToOffer: false,
          errorMessage: _messageFor(error),
          clearOffer: terminal,
        ),
      );
      if (terminal) _scheduleDeliveryReconciliation();
    }
  }

  Future<void> rejectCurrentOffer() async {
    final current = state.asData?.value;
    final offer = current?.currentOffer;
    if (current == null || offer == null || current.isRespondingToOffer) return;
    if (_remainingSeconds(offer) <= 0) {
      _clearExpiredOffer(current);
      return;
    }

    state = AsyncData(
      current.copyWith(
        isRespondingToOffer: true,
        clearError: true,
        clearNotice: true,
      ),
    );
    try {
      await ref
          .read(deliveriesRepositoryProvider)
          .rejectCourierOffer(offerId: offer.id);
      _offerTimer?.cancel();
      _offerRevision++;
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          isRespondingToOffer: false,
          clearOffer: true,
          noticeMessage: 'Rechazaste la oferta. Buscaremos otro repartidor.',
        ),
      );
    } catch (error) {
      final latest = state.asData?.value ?? current;
      final terminal = error is CourierOfferException && error.isTerminal;
      if (terminal) {
        _offerTimer?.cancel();
        _offerRevision++;
      }
      state = AsyncData(
        latest.copyWith(
          isRespondingToOffer: false,
          errorMessage: _messageFor(error),
          clearOffer: terminal,
        ),
      );
      if (terminal) _scheduleDeliveryReconciliation();
    }
  }

  Future<void> refresh() async {
    final current = state.asData?.value;
    final offerRevision = _offerRevision;
    if (current != null) {
      state = AsyncData(current.copyWith(isUpdating: true, clearError: true));
    }
    try {
      final snapshotFuture = _loadSnapshot();
      final offerFuture = _loadCurrentCourierOfferSafely();
      final snapshot = await snapshotFuture;
      final currentOffer = await offerFuture;
      _syncLocationSharing(snapshot);
      final latest = state.asData?.value ?? current;
      final offerChangedDuringRefresh = _offerRevision != offerRevision;
      if (!offerChangedDuringRefresh && currentOffer != null) {
        _calibrateServerClock(currentOffer.serverNow);
      }
      final offer = offerChangedDuringRefresh || currentOffer == null
          ? latest?.currentOffer
          : currentOffer.offer;
      final remainingSeconds = offer == null ? 0 : _remainingSeconds(offer);
      if (offer != null && remainingSeconds > 0) {
        _startOfferTimer();
      } else {
        _offerTimer?.cancel();
      }
      state = AsyncData(
        CourierDashboardState(
          snapshot: snapshot,
          lastLocation: latest?.lastLocation,
          currentOffer: remainingSeconds > 0 ? offer : null,
          offerRemainingSeconds: remainingSeconds,
          isUpdating: false,
          noticeMessage: latest?.noticeMessage,
        ),
      );
    } catch (error, stackTrace) {
      final latest = state.asData?.value ?? current;
      if (latest == null) {
        state = AsyncError(error, stackTrace);
      } else {
        state = AsyncData(
          latest.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
        );
      }
    }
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
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          snapshot: latest.snapshot.copyWithShiftOnline(isOnline),
          isUpdating: false,
          noticeMessage: isOnline
              ? 'Ya estás disponible para recibir nuevas entregas.'
              : 'Tu disponibilidad quedó pausada. No recibirás nuevas entregas por ahora.',
        ),
      );
    } catch (error) {
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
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
              'Primero confirma el precio final para iniciar el retiro en local.',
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
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
    }
  }

  Future<bool> updateEstimatedDelivery(
    DeliveryTask delivery,
    DateTime estimatedDeliveryAt,
  ) async {
    final current = state.asData?.value;
    if (current == null) return false;
    final version = delivery.version;
    if (!delivery.isActive || version == null) {
      state = AsyncData(
        current.copyWith(
          errorMessage: !delivery.isActive
              ? 'La estimación no puede cambiarse en un pedido finalizado.'
              : 'Actualiza la lista y vuelve a intentarlo.',
          clearNotice: true,
        ),
      );
      return false;
    }
    if (!estimatedDeliveryAt.isAfter(DateTime.now())) {
      state = AsyncData(
        current.copyWith(
          errorMessage: 'La fecha y hora deben estar en el futuro.',
          clearNotice: true,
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
          .updateEstimatedDelivery(
            orderId: delivery.id,
            estimatedDeliveryAt: estimatedDeliveryAt,
            expectedVersion: version,
          );
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          snapshot: latest.snapshot.withDelivery(updated),
          isUpdating: false,
          noticeMessage: 'La hora estimada del pedido quedó actualizada.',
        ),
      );
      return true;
    } catch (error) {
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
      );
      return false;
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
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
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
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(
          lastLocation: location,
          isUpdating: false,
          noticeMessage: 'Tu ubicación se actualizó correctamente.',
        ),
      );
    } catch (error) {
      final latest = state.asData?.value ?? current;
      state = AsyncData(
        latest.copyWith(isUpdating: false, errorMessage: _messageFor(error)),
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

  Future<CurrentCourierOffer?> _loadCurrentCourierOfferSafely() async {
    try {
      return await ref
          .read(deliveriesRepositoryProvider)
          .loadCurrentCourierOffer();
    } catch (error) {
      debugPrint('Courier offer reconciliation failed: ${_messageFor(error)}');
      return null;
    }
  }

  void _applyCourierOfferUpdate(
    DeliveryUpdate update,
    CourierDashboardState current,
  ) {
    final serverNow = update.serverNow;
    if (serverNow != null) _calibrateServerClock(serverNow);

    if (update.kind == DeliveryUpdateKind.offerCreated) {
      final offer = update.offer;
      if (offer == null || offer.status != 'PENDING') return;
      final remainingSeconds = _remainingSeconds(offer);
      if (remainingSeconds <= 0) {
        _clearExpiredOffer(current);
        return;
      }
      _offerRevision++;
      state = AsyncData(
        current.copyWith(
          currentOffer: offer,
          offerRemainingSeconds: remainingSeconds,
          isRespondingToOffer: false,
          clearError: true,
        ),
      );
      _startOfferTimer();
      _addOfferNotification(offer);
      return;
    }

    if (update.kind == DeliveryUpdateKind.offerClosed &&
        current.currentOffer?.id == update.closedOfferId) {
      _offerRevision++;
      _offerTimer?.cancel();
      state = AsyncData(
        current.copyWith(isRespondingToOffer: false, clearOffer: true),
      );
    }
  }

  void _calibrateServerClock(DateTime serverNow) {
    _serverClockOffset = serverNow.toUtc().difference(DateTime.now().toUtc());
  }

  DateTime get _estimatedServerNow =>
      DateTime.now().toUtc().add(_serverClockOffset);

  int _remainingSeconds(CourierOffer offer) {
    final milliseconds = offer.expiresAt
        .toUtc()
        .difference(_estimatedServerNow)
        .inMilliseconds;
    if (milliseconds <= 0) return 0;
    return (milliseconds / Duration.millisecondsPerSecond).ceil();
  }

  void _startOfferTimer() {
    _offerTimer?.cancel();
    _offerTimer = Timer.periodic(_offerTimerInterval, (_) => _tickOfferTimer());
  }

  void _tickOfferTimer() {
    if (_isDisposed) {
      _offerTimer?.cancel();
      return;
    }
    final current = state.asData?.value;
    final offer = current?.currentOffer;
    if (current == null || offer == null) {
      _offerTimer?.cancel();
      return;
    }
    final remainingSeconds = _remainingSeconds(offer);
    if (remainingSeconds <= 0) {
      _clearExpiredOffer(current);
      return;
    }
    if (remainingSeconds != current.offerRemainingSeconds) {
      state = AsyncData(
        current.copyWith(offerRemainingSeconds: remainingSeconds),
      );
    }
  }

  void _clearExpiredOffer(CourierDashboardState current) {
    _offerRevision++;
    _offerTimer?.cancel();
    state = AsyncData(
      current.copyWith(
        isRespondingToOffer: false,
        clearOffer: true,
        noticeMessage: 'El tiempo para responder la oferta terminó.',
      ),
    );
    _scheduleDeliveryReconciliation();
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
    final offerRevision = _offerRevision;
    try {
      final snapshotFuture = _loadSnapshot();
      final offerFuture = _loadCurrentCourierOfferSafely();
      final snapshot = await snapshotFuture;
      final currentOffer = await offerFuture;
      if (_isDisposed) return;

      final current = state.asData?.value;
      if (current == null) {
        _reconcileDeliveriesAgain = true;
        return;
      }

      _syncLocationSharing(snapshot);
      state = AsyncData(current.copyWith(snapshot: snapshot));
      if (_offerRevision == offerRevision && currentOffer != null) {
        _replaceCurrentOffer(currentOffer);
      }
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

  void _replaceCurrentOffer(CurrentCourierOffer result) {
    final current = state.asData?.value;
    if (current == null) return;
    _calibrateServerClock(result.serverNow);
    final offer = result.offer;
    final remainingSeconds = offer == null ? 0 : _remainingSeconds(offer);
    if (offer == null || remainingSeconds <= 0) {
      _offerRevision++;
      _offerTimer?.cancel();
      state = AsyncData(
        current.copyWith(isRespondingToOffer: false, clearOffer: true),
      );
      return;
    }
    final isNewOffer = current.currentOffer?.id != offer.id;
    _offerRevision++;
    state = AsyncData(
      current.copyWith(
        currentOffer: offer,
        offerRemainingSeconds: remainingSeconds,
        isRespondingToOffer: false,
      ),
    );
    _startOfferTimer();
    if (isNewOffer) _addOfferNotification(offer);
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
    return incoming.copyWith(
      merchantName: incoming.merchantName == 'Comercio'
          ? existing.merchantName
          : incoming.merchantName,
      customerName: incoming.customerName == 'Cliente'
          ? existing.customerName
          : incoming.customerName,
      pickup:
          incoming.pickup.address == 'Retiro' ||
              incoming.pickup.address == 'Retiro en local'
          ? existing.pickup
          : incoming.pickup,
      dropoff:
          incoming.dropoff.address == 'Entrega' ||
              incoming.dropoff.address == 'Entrega a domicilio'
          ? existing.dropoff
          : incoming.dropoff,
      distanceKm: incoming.distanceKm ?? existing.distanceKm,
      earningsAmount: incoming.earningsAmount ?? existing.earningsAmount,
      createdAt: incoming.createdAt ?? existing.createdAt,
      estimatedPickupAt:
          incoming.estimatedPickupAt ?? existing.estimatedPickupAt,
      estimatedDeliveryAt:
          incoming.estimatedDeliveryAt ?? existing.estimatedDeliveryAt,
      notes: incoming.notes ?? existing.notes,
      isCustom: incoming.isCustom || existing.isCustom,
      productDescription:
          incoming.productDescription ?? existing.productDescription,
      contactPhone: incoming.contactPhone ?? existing.contactPhone,
      estimatedDeliveryCost:
          incoming.estimatedDeliveryCost ?? existing.estimatedDeliveryCost,
      finalTotal: incoming.finalTotal ?? existing.finalTotal,
      priceStatus: incoming.priceStatus,
    );
  }
}
