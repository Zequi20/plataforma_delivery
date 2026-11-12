import '../domain/entities/logistics_models.dart';
import '../domain/repositories/logistics_repository.dart';

/// In-memory logistics backend for tests and UI work without orders-svc.
/// Applies the same rules the API enforces for phase 1.
class FakeLogisticsRepository implements LogisticsRepository {
  FakeLogisticsRepository({LogisticsRoute? route})
    : _route = route ?? sampleRoute();

  /// A courier with no route assigned.
  FakeLogisticsRepository.empty() : _route = null;

  LogisticsRoute? _route;
  RouteSettlement? _settlement;
  final Set<String> _operationIds = <String>{};
  int _nextId = 1000;

  /// When set, the next calls fail as if there were no signal.
  bool offline = false;

  /// The next attempt is recorded but its answer is lost on the way back.
  bool loseNextResponse = false;
  final List<String> sentOperationIds = <String>[];

  LogisticsRoute? get route => _route;

  void _ensureOnline() {
    if (offline) {
      throw const LogisticsException('Sin conexión.', isNetwork: true);
    }
  }

  LogisticsRoute _requireRoute(int routeId) {
    final route = _route;
    if (route == null || route.id != routeId) {
      throw const LogisticsException(
        'El recorrido no existe.',
        code: 'ROUTE_NOT_FOUND',
        statusCode: 404,
      );
    }
    return route;
  }

  @override
  Future<CurrentRoute> loadCurrentRoute() async {
    _ensureOnline();
    final route = _route;
    final open = route != null && route.status != RouteStatus.closed;
    return CurrentRoute(
      route: open ? route : null,
      openRouteIds: open ? [route.id] : const [],
    );
  }

  @override
  Future<LogisticsRoute> loadRoute(int routeId) async {
    _ensureOnline();
    return _requireRoute(routeId);
  }

  @override
  Future<List<FailureReason>> loadFailureReasons() async {
    _ensureOnline();
    return FailureReason.defaults;
  }

  @override
  Future<LogisticsRoute> confirmReceipt({
    required int routeId,
    required List<int> missingShipmentIds,
    required String idempotencyKey,
  }) async {
    _ensureOnline();
    var route = _requireRoute(routeId);
    if (route.status != RouteStatus.assigned) {
      throw const LogisticsException(
        'La recepción de este recorrido ya fue confirmada.',
        code: 'ROUTE_ALREADY_RECEIVED',
        statusCode: 409,
      );
    }
    for (final shipment in route.shipments.toList()) {
      route = route.withShipment(
        shipment.copyWith(
          status: missingShipmentIds.contains(shipment.id)
              ? ShipmentStatus.missing
              : ShipmentStatus.received,
        ),
      );
    }
    _route = _withStatus(route, RouteStatus.inProgress);
    return _route!;
  }

  @override
  Future<LogisticsShipment> recordAttempt({
    required int shipmentId,
    required AttemptRequest request,
  }) async {
    _ensureOnline();
    sentOperationIds.add(request.clientOperationId);
    final route = _route!;
    final shipment = route.shipmentById(shipmentId)!;
    if (_operationIds.contains(request.clientOperationId)) return shipment;
    if (route.status == RouteStatus.closed) {
      throw const LogisticsException(
        'El recorrido ya está cerrado.',
        code: 'ROUTE_CLOSED',
        statusCode: 409,
      );
    }
    if (!shipment.status.isAttemptable) {
      throw const LogisticsException(
        'Esta guía no admite un nuevo intento.',
        code: 'SHIPMENT_NOT_ATTEMPTABLE',
        statusCode: 409,
      );
    }
    _operationIds.add(request.clientOperationId);
    final amount = request.collectionAmount ?? 0;
    final collections = [
      ...shipment.collections,
      if (amount > 0)
        ShipmentCollection(
          id: _nextId++,
          amount: amount,
          voided: false,
          occurredAt: request.occurredAt,
          note: request.collectionNote,
        ),
    ];
    final collected = shipment.collectedAmount + amount;
    final updated = shipment.copyWith(
      status: request.delivered
          ? ShipmentStatus.delivered
          : ShipmentStatus.failed,
      collectedAmount: collected,
      collectionStatus: _collectionStatus(shipment.amountToCollect, collected),
      collections: collections,
      lastAttempt: ShipmentAttempt(
        id: _nextId++,
        delivered: request.delivered,
        reason: request.reason,
        note: request.note,
        occurredAt: request.occurredAt,
      ),
      pendingSync: false,
    );
    _route = route.withShipment(updated);
    if (loseNextResponse) {
      loseNextResponse = false;
      throw const LogisticsException('Sin conexión.', isNetwork: true);
    }
    return updated;
  }

  @override
  Future<LogisticsShipment> voidCollection({
    required int collectionId,
    required String reason,
    required String idempotencyKey,
  }) async {
    _ensureOnline();
    final route = _route!;
    final shipment = route.shipments.firstWhere(
      (candidate) =>
          candidate.collections.any((item) => item.id == collectionId),
    );
    final collections = [
      for (final item in shipment.collections)
        item.id == collectionId
            ? ShipmentCollection(
                id: item.id,
                amount: item.amount,
                voided: true,
                occurredAt: item.occurredAt,
                note: item.note,
                voidReason: reason,
              )
            : item,
    ];
    final collected = collections
        .where((item) => !item.voided)
        .fold(0, (sum, item) => sum + item.amount);
    final updated = shipment.copyWith(
      collections: collections,
      collectedAmount: collected,
      collectionStatus: _collectionStatus(shipment.amountToCollect, collected),
    );
    _route = route.withShipment(updated);
    return updated;
  }

  @override
  Future<RouteSettlement> closeRoute({
    required int routeId,
    required String idempotencyKey,
  }) async {
    _ensureOnline();
    var route = _requireRoute(routeId);
    if (route.status == RouteStatus.closed) return _settlement!;
    for (final shipment in route.shipments.toList()) {
      if (shipment.status.isPending) {
        route = route.withShipment(
          shipment.copyWith(status: ShipmentStatus.returnPending),
        );
      }
    }
    _route = _withStatus(route, RouteStatus.closed);
    _settlement = _settle(_route!, DateTime.now().toUtc());
    return _settlement!;
  }

  @override
  Future<RouteSettlement> loadSettlement(
    int routeId, {
    required bool closed,
  }) async {
    _ensureOnline();
    final route = _requireRoute(routeId);
    return closed && _settlement != null ? _settlement! : _settle(route, null);
  }

  static CollectionStatus _collectionStatus(int expected, int collected) {
    if (expected <= 0) return CollectionStatus.notRequired;
    if (collected <= 0) return CollectionStatus.pending;
    return collected >= expected
        ? CollectionStatus.collected
        : CollectionStatus.partial;
  }

  static RouteSettlement _settle(LogisticsRoute route, DateTime? generatedAt) {
    SettlementReturnLine line(LogisticsShipment shipment) =>
        SettlementReturnLine(
          shipmentId: shipment.id,
          trackingNumber: shipment.trackingNumber,
          senderName: shipment.senderName,
          packages: shipment.packages,
          reason: shipment.lastAttempt?.reason,
        );
    final returning = route.shipments
        .where(
          (shipment) =>
              shipment.status.isPending ||
              shipment.status == ShipmentStatus.returnPending,
        )
        .toList();
    final missing = route.shipments
        .where((shipment) => shipment.status == ShipmentStatus.missing)
        .toList();
    return RouteSettlement(
      expectedAmount: route.deliveredExpectedAmount,
      collectedAmount: route.collectedAmount,
      differenceAmount: route.collectedAmount - route.deliveredExpectedAmount,
      deliveredCount: route.deliveredCount,
      returnPendingCount: returning.length,
      missingCount: missing.length,
      toReturn: returning.map(line).toList(),
      missing: missing.map(line).toList(),
      generatedAt: generatedAt,
    );
  }

  static LogisticsRoute _withStatus(LogisticsRoute route, RouteStatus status) {
    return LogisticsRoute(
      id: route.id,
      status: status,
      version: route.version + 1,
      businessDate: route.businessDate,
      carrierName: route.carrierName,
      sheetNumber: route.sheetNumber,
      receivedAt: route.receivedAt ?? DateTime.now().toUtc(),
      closedAt: status == RouteStatus.closed ? DateTime.now().toUtc() : null,
      stops: route.stops,
    );
  }

  /// Three stops shaped like the anonymized sheet 16523: coordinates, a plus
  /// code, and plain text with two guides at the same address.
  static LogisticsRoute sampleRoute({
    RouteStatus status = RouteStatus.assigned,
  }) {
    final shipmentStatus = status == RouteStatus.assigned
        ? ShipmentStatus.pendingReceipt
        : ShipmentStatus.received;
    LogisticsShipment shipment(
      int id,
      String tracking,
      int amount, {
      String sender = 'Dropi',
      int packages = 1,
    }) => LogisticsShipment(
      id: id,
      trackingNumber: tracking,
      senderName: sender,
      recipientName: 'Destinatario Prueba $id',
      packages: packages,
      amountToCollect: amount,
      collectedAmount: 0,
      status: shipmentStatus,
      collectionStatus: amount > 0
          ? CollectionStatus.pending
          : CollectionStatus.notRequired,
    );
    return LogisticsRoute(
      id: 9,
      status: status,
      version: 0,
      businessDate: '2026-10-29',
      carrierName: 'Fixy Logística',
      sheetNumber: '16523',
      stops: [
        RouteStop(
          id: 1,
          sequence: 1,
          addressText: 'Coordenadas: (-25468357 -56468470) cerca de "Comercio"',
          locality: 'Coronel Oviedo',
          latitude: -25.468357,
          longitude: -56.46847,
          shipments: [shipment(1, '700001', 180000, packages: 2)],
        ),
        RouteStop(
          id: 2,
          sequence: 2,
          addressText: 'GFFQ+VMF Coronel Oviedo - Calle sin nombre',
          locality: 'Coronel Oviedo',
          plusCode: 'GFFQ+VMF',
          shipments: [shipment(2, '700002', 219990)],
        ),
        RouteStop(
          id: 3,
          sequence: 3,
          addressText: 'Calle Ficticia 3 casi Calle Ejemplo 4',
          locality: 'Coronel Oviedo',
          shipments: [
            shipment(3, '700003', 199000, sender: 'TAVIM'),
            shipment(4, '700004', 0, sender: 'TAVIM'),
          ],
        ),
      ],
    );
  }
}
