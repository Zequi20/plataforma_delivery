import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_provider.dart';
import '../../../../core/utils/operation_id.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../data/api_logistics_repository.dart';
import '../../data/pending_attempt_store.dart';
import '../../domain/entities/logistics_models.dart';
import '../../domain/repositories/logistics_repository.dart';

final logisticsRepositoryProvider = Provider<LogisticsRepository>((ref) {
  return ApiLogisticsRepository(dio: ref.read(dioProvider));
});

final pendingAttemptStoreProvider = Provider<PendingAttemptStore>((ref) {
  return SecurePendingAttemptStore();
});

final operationIdFactoryProvider = Provider<String Function()>((ref) {
  return newOperationId;
});

final logisticsClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

final logisticsRouteViewModelProvider =
    AsyncNotifierProvider.autoDispose<LogisticsRouteViewModel, RouteState>(
      LogisticsRouteViewModel.new,
    );

@immutable
class RouteState {
  const RouteState({
    this.route,
    this.openRouteIds = const [],
    this.reasons = FailureReason.defaults,
    this.pending = const [],
    this.settlement,
    this.isBusy = false,
    this.disabled = false,
    this.syncFailing = false,
    this.errorMessage,
    this.noticeMessage,
  });

  final LogisticsRoute? route;
  final List<int> openRouteIds;
  final List<FailureReason> reasons;

  /// Attempts saved on the device and not yet confirmed by the server.
  final List<PendingAttempt> pending;
  final RouteSettlement? settlement;
  final bool isBusy;

  /// The logistics module is off in orders-svc.
  final bool disabled;

  /// The last send did not reach the server: probably no signal right now.
  final bool syncFailing;
  final String? errorMessage;
  final String? noticeMessage;

  String reasonLabel(String? code) {
    if (code == null) return '';
    for (final reason in reasons) {
      if (reason.code == code) return reason.label;
    }
    return code;
  }

  RouteState copyWith({
    LogisticsRoute? route,
    List<int>? openRouteIds,
    List<FailureReason>? reasons,
    List<PendingAttempt>? pending,
    RouteSettlement? settlement,
    bool? isBusy,
    bool? syncFailing,
    bool clearSettlement = false,
    bool clearError = false,
    bool clearNotice = false,
    String? errorMessage,
    String? noticeMessage,
  }) {
    return RouteState(
      route: route ?? this.route,
      openRouteIds: openRouteIds ?? this.openRouteIds,
      reasons: reasons ?? this.reasons,
      pending: pending ?? this.pending,
      settlement: clearSettlement ? null : settlement ?? this.settlement,
      isBusy: isBusy ?? this.isBusy,
      disabled: disabled,
      syncFailing: syncFailing ?? this.syncFailing,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      noticeMessage: clearNotice ? null : noticeMessage ?? this.noticeMessage,
    );
  }
}

/// The courier's carrier route: receipt, attempts with their collection,
/// close. Attempts are applied on screen right away and kept on the device
/// until the server confirms them; retries reuse the same operation id, so a
/// lost answer never records a delivery or a collection twice.
class LogisticsRouteViewModel extends AutoDisposeAsyncNotifier<RouteState> {
  bool _flushing = false;
  Timer? _retryTimer;

  /// Pending attempts are resent on their own while there are any.
  static const Duration retryInterval = Duration(seconds: 20);
  String? _receiptKey;
  String? _closeKey;

  LogisticsRepository get _repository => ref.read(logisticsRepositoryProvider);
  PendingAttemptStore get _store => ref.read(pendingAttemptStoreProvider);

  String get _accountId {
    final user = ref.read(authViewModelProvider).user;
    return user?.id ?? user?.courierId ?? user?.email ?? 'courier';
  }

  @override
  Future<RouteState> build() async {
    ref.onDispose(() => _retryTimer?.cancel());
    final pending = await _store.read(_accountId);
    final loaded = await _load(pending);
    if (pending.isNotEmpty && loaded.route != null) {
      unawaited(Future<void>.microtask(retryPending));
    }
    return loaded;
  }

  Future<RouteState> _load(List<PendingAttempt> pending) async {
    final CurrentRoute current;
    try {
      current = await _repository.loadCurrentRoute();
    } on LogisticsException catch (error) {
      if (error.isDisabled) return const RouteState(disabled: true);
      rethrow;
    }
    final reasons = await _repository.loadFailureReasons().catchError(
      (_) => FailureReason.defaults,
    );
    return RouteState(
      route: _applyPending(current.route, pending),
      openRouteIds: current.openRouteIds,
      reasons: reasons,
      pending: pending,
    );
  }

  LogisticsRoute? _applyPending(
    LogisticsRoute? route,
    List<PendingAttempt> pending,
  ) {
    if (route == null) return null;
    var result = route;
    for (final attempt in pending) {
      final shipment = result.shipmentById(attempt.shipmentId);
      if (shipment != null && shipment.status.isAttemptable) {
        result = result.withShipment(_optimistic(shipment, attempt.request));
      }
    }
    return result;
  }

  LogisticsShipment _optimistic(
    LogisticsShipment shipment,
    AttemptRequest request,
  ) {
    final amount = request.collectionAmount ?? 0;
    final collected = shipment.collectedAmount + amount;
    return shipment.copyWith(
      status: request.delivered
          ? ShipmentStatus.delivered
          : ShipmentStatus.failed,
      collectedAmount: collected,
      collectionStatus: shipment.amountToCollect <= 0
          ? CollectionStatus.notRequired
          : collected <= 0
          ? CollectionStatus.pending
          : collected >= shipment.amountToCollect
          ? CollectionStatus.collected
          : CollectionStatus.partial,
      lastAttempt: ShipmentAttempt(
        id: 0,
        delivered: request.delivered,
        reason: request.reason,
        note: request.note,
        occurredAt: request.occurredAt,
      ),
      collections: [
        ...shipment.collections,
        if (amount > 0)
          ShipmentCollection(
            id: 0,
            amount: amount,
            voided: false,
            occurredAt: request.occurredAt,
            note: request.collectionNote,
          ),
      ],
      pendingSync: true,
    );
  }

  RouteState? get _current => state.asData?.value;

  void _emit(RouteState next) {
    state = AsyncData(next);
    _syncRetryTimer(next.pending.isNotEmpty);
  }

  Future<void> refresh() async {
    final current = _current;
    if (current != null) {
      _emit(current.copyWith(isBusy: true, clearError: true));
    }
    try {
      final pending = await _store.read(_accountId);
      final loaded = await _load(pending);
      _emit(
        loaded.copyWith(
          settlement: current?.settlement,
          noticeMessage: current?.noticeMessage,
        ),
      );
      if (pending.isNotEmpty) unawaited(retryPending());
    } on LogisticsException catch (error) {
      final latest = _current ?? const RouteState();
      _emit(latest.copyWith(isBusy: false, errorMessage: error.message));
    }
  }

  Future<void> confirmReceipt(List<int> missingShipmentIds) async {
    final current = _current;
    final route = current?.route;
    if (current == null || route == null) return;
    _receiptKey ??= ref.read(operationIdFactoryProvider)();
    _emit(current.copyWith(isBusy: true, clearError: true, clearNotice: true));
    try {
      final updated = await _repository.confirmReceipt(
        routeId: route.id,
        missingShipmentIds: missingShipmentIds,
        idempotencyKey: _receiptKey!,
      );
      _receiptKey = null;
      _emit(
        _current!.copyWith(
          route: updated,
          isBusy: false,
          noticeMessage: missingShipmentIds.isEmpty
              ? 'Recepción confirmada. ¡Buen recorrido!'
              : 'Recepción confirmada con ${missingShipmentIds.length} faltantes.',
        ),
      );
    } on LogisticsException catch (error) {
      if (!error.isNetwork) _receiptKey = null;
      _emit(_current!.copyWith(isBusy: false, errorMessage: error.message));
    }
  }

  Future<void> deliver(
    LogisticsShipment shipment, {
    required int collectedAmount,
    String? note,
  }) {
    final collects = shipment.amountToCollect > 0 && collectedAmount > 0;
    final differs = collectedAmount != shipment.amountStillOwed;
    return _submitAttempt(
      shipment,
      AttemptRequest(
        clientOperationId: ref.read(operationIdFactoryProvider)(),
        delivered: true,
        occurredAt: ref.read(logisticsClockProvider)().toUtc(),
        collectionAmount: collects ? collectedAmount : null,
        collectionNote: collects && differs ? note : null,
        note: collects && differs ? null : note,
      ),
      successNotice: 'Guía ${shipment.trackingNumber} entregada.',
    );
  }

  Future<void> fail(
    LogisticsShipment shipment, {
    required String reason,
    String? note,
  }) {
    return _submitAttempt(
      shipment,
      AttemptRequest(
        clientOperationId: ref.read(operationIdFactoryProvider)(),
        delivered: false,
        occurredAt: ref.read(logisticsClockProvider)().toUtc(),
        reason: reason,
        note: note,
      ),
      successNotice: 'Guía ${shipment.trackingNumber}: no entregada.',
    );
  }

  Future<void> _submitAttempt(
    LogisticsShipment shipment,
    AttemptRequest request, {
    required String successNotice,
  }) async {
    final current = _current;
    final route = current?.route;
    if (current == null || route == null) return;

    final pendingAttempt = PendingAttempt(
      shipmentId: shipment.id,
      request: request,
    );
    // Saved before the first send: a crash or a lost answer cannot lose it.
    final pending = [...current.pending, pendingAttempt];
    await _store.write(_accountId, pending);
    _emit(
      current.copyWith(
        route: route.withShipment(_optimistic(shipment, request)),
        pending: pending,
        clearError: true,
        clearNotice: true,
      ),
    );
    await _send(pendingAttempt, successNotice: successNotice);
  }

  /// Returns false when the attempt stays pending (no signal).
  Future<bool> _send(PendingAttempt attempt, {String? successNotice}) async {
    try {
      final saved = await _repository.recordAttempt(
        shipmentId: attempt.shipmentId,
        request: attempt.request,
      );
      await _removePending(attempt.id);
      final latest = _current!;
      _emit(
        latest.copyWith(
          syncFailing: false,
          route: latest.route?.withShipment(saved),
          noticeMessage: successNotice,
        ),
      );
      return true;
    } on LogisticsException catch (error) {
      if (error.isNetwork) {
        await _replacePending(attempt.withError(error.message));
        _emit(
          _current!.copyWith(
            syncFailing: true,
            noticeMessage:
                'Guardado en el dispositivo · Se enviará automáticamente.',
          ),
        );
        return false;
      }
      // Rejected by the server: drop it and show what the server has.
      await _removePending(attempt.id);
      final latest = _current!;
      final route = latest.route;
      try {
        final fresh = route == null
            ? null
            : await _repository.loadRoute(route.id);
        _emit(
          _current!.copyWith(
            route: _applyPending(fresh, _current!.pending),
            errorMessage: error.message,
          ),
        );
      } on LogisticsException {
        _emit(_current!.copyWith(errorMessage: error.message));
      }
      return true;
    }
  }

  void _syncRetryTimer(bool hasPending) {
    if (!hasPending) {
      _retryTimer?.cancel();
      _retryTimer = null;
      return;
    }
    _retryTimer ??= Timer.periodic(retryInterval, (_) => retryPending());
  }

  Future<void> _removePending(String id) async {
    final latest = _current!;
    final pending = latest.pending.where((item) => item.id != id).toList();
    await _store.write(_accountId, pending);
    _emit(latest.copyWith(pending: pending));
  }

  Future<void> _replacePending(PendingAttempt attempt) async {
    final latest = _current!;
    final pending = [
      for (final item in latest.pending) item.id == attempt.id ? attempt : item,
    ];
    await _store.write(_accountId, pending);
    _emit(latest.copyWith(pending: pending));
  }

  /// Resends saved attempts in the order they were made; stops at the first
  /// one that still has no signal.
  Future<void> retryPending() async {
    if (_flushing) return;
    _flushing = true;
    try {
      final queue = List<PendingAttempt>.of(_current?.pending ?? const []);
      for (final attempt in queue) {
        final reached = await _send(attempt);
        if (!reached) break;
      }
      final latest = _current;
      if (latest != null && latest.pending.isEmpty && queue.isNotEmpty) {
        _emit(latest.copyWith(noticeMessage: 'Entregas pendientes enviadas.'));
      }
    } finally {
      _flushing = false;
    }
  }

  Future<bool> voidCollection(
    LogisticsShipment shipment,
    ShipmentCollection collection,
    String reason,
  ) async {
    final current = _current;
    if (current == null) return false;
    _emit(current.copyWith(isBusy: true, clearError: true, clearNotice: true));
    try {
      final updated = await _repository.voidCollection(
        collectionId: collection.id,
        reason: reason,
        idempotencyKey: ref.read(operationIdFactoryProvider)(),
      );
      final latest = _current!;
      _emit(
        latest.copyWith(
          route: latest.route?.withShipment(updated),
          isBusy: false,
          noticeMessage:
              'Cobro anulado. Registralo de nuevo con el monto correcto.',
        ),
      );
      return true;
    } on LogisticsException catch (error) {
      _emit(_current!.copyWith(isBusy: false, errorMessage: error.message));
      return false;
    }
  }

  Future<void> loadSettlementPreview() async {
    final current = _current;
    final route = current?.route;
    if (current == null || route == null) return;
    try {
      final settlement = await _repository.loadSettlement(
        route.id,
        closed: route.status == RouteStatus.closed,
      );
      _emit(_current!.copyWith(settlement: settlement));
    } on LogisticsException catch (error) {
      _emit(_current!.copyWith(errorMessage: error.message));
    }
  }

  Future<bool> closeRoute() async {
    final current = _current;
    final route = current?.route;
    if (current == null || route == null) return false;
    if (current.pending.isNotEmpty) {
      _emit(
        current.copyWith(
          errorMessage:
              'Hay entregas sin enviar. Esperá a tener señal antes de cerrar.',
        ),
      );
      return false;
    }
    _closeKey ??= ref.read(operationIdFactoryProvider)();
    _emit(current.copyWith(isBusy: true, clearError: true, clearNotice: true));
    try {
      final settlement = await _repository.closeRoute(
        routeId: route.id,
        idempotencyKey: _closeKey!,
      );
      _closeKey = null;
      final closed = await _repository.loadRoute(route.id);
      _emit(
        _current!.copyWith(
          route: closed,
          settlement: settlement,
          isBusy: false,
          noticeMessage:
              'Recorrido cerrado. Entregá el efectivo y devolvé los paquetes.',
        ),
      );
      return true;
    } on LogisticsException catch (error) {
      if (!error.isNetwork) _closeKey = null;
      _emit(_current!.copyWith(isBusy: false, errorMessage: error.message));
      return false;
    }
  }

  void clearMessages() {
    final current = _current;
    if (current == null) return;
    _emit(current.copyWith(clearError: true, clearNotice: true));
  }
}

/// What the shell needs to show outside the "Recorrido" tab: a badge and the
/// sync status in the top bar.
@immutable
class LogisticsAttention {
  const LogisticsAttention({
    this.pendingSync = 0,
    this.needsReceipt = false,
    this.syncFailing = false,
  });

  final int pendingSync;
  final bool needsReceipt;
  final bool syncFailing;

  bool get hasTask => pendingSync > 0 || needsReceipt;
}

final logisticsAttentionProvider = Provider.autoDispose<LogisticsAttention>((
  ref,
) {
  final state = ref.watch(logisticsRouteViewModelProvider).asData?.value;
  if (state == null) return const LogisticsAttention();
  return LogisticsAttention(
    pendingSync: state.pending.length,
    needsReceipt: state.route?.status == RouteStatus.assigned,
    syncFailing: state.syncFailing,
  );
});
