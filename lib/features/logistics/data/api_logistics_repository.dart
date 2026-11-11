import 'package:dio/dio.dart';

import '../../../core/config/app_env.dart';
import '../../../core/network/problem_details.dart';
import '../domain/entities/logistics_models.dart';
import '../domain/repositories/logistics_repository.dart';

class ApiLogisticsRepository implements LogisticsRepository {
  ApiLogisticsRepository({
    required Dio dio,
    this.ordersBaseUrl = AppEnv.ordersBaseUrl,
  }) : _dio = dio;

  final Dio _dio;
  final String ordersBaseUrl;

  String get _base => '$ordersBaseUrl/logistics';

  Options _options({String? idempotencyKey}) => Options(
    headers: {
      'Accept': apiAcceptHeader,
      'Content-Type': apiJsonMediaType,
      'Idempotency-Key': ?idempotencyKey,
    },
  );

  Future<T> _call<T>(Future<T> Function() request, String fallback) async {
    try {
      return await request();
    } on DioException catch (error) {
      throw mapLogisticsError(error, fallback);
    } on LogisticsException {
      rethrow;
    } catch (_) {
      throw LogisticsException(fallback);
    }
  }

  @override
  Future<CurrentRoute> loadCurrentRoute() {
    return _call(() async {
      final response = await _dio.get<Object?>(
        '$_base/routes/current',
        options: _options(),
      );
      final root = _map(response.data) ?? const <String, Object?>{};
      final data = _map(root['data']);
      return CurrentRoute(
        route: data == null ? null : mapRoute(data),
        openRouteIds: _list(
          root['openRouteIds'],
        ).map(_int).whereType<int>().toList(growable: false),
      );
    }, 'No se pudo cargar tu recorrido.');
  }

  @override
  Future<LogisticsRoute> loadRoute(int routeId) {
    return _call(() async {
      final response = await _dio.get<Object?>(
        '$_base/routes/$routeId',
        options: _options(),
      );
      return mapRoute(_map(response.data)!);
    }, 'No se pudo cargar el recorrido.');
  }

  @override
  Future<List<FailureReason>> loadFailureReasons() {
    return _call(() async {
      final response = await _dio.get<Object?>(
        '$_base/contract',
        options: _options(),
      );
      final reasons = _list(_map(response.data)?['failureReasons'])
          .map(_map)
          .whereType<Map<String, Object?>>()
          .map(
            (reason) => FailureReason(
              code: reason['code'] as String,
              label: (reason['label'] as String?) ?? reason['code'] as String,
              requiresNote: reason['requiresNote'] == true,
            ),
          )
          .toList(growable: false);
      return reasons.isEmpty ? FailureReason.defaults : reasons;
    }, 'No se pudieron cargar los motivos.');
  }

  @override
  Future<LogisticsRoute> confirmReceipt({
    required int routeId,
    required List<int> missingShipmentIds,
    required String idempotencyKey,
  }) {
    return _call(() async {
      final response = await _dio.post<Object?>(
        '$_base/routes/$routeId/receipt',
        data: {'missingShipmentIds': missingShipmentIds},
        options: _options(idempotencyKey: idempotencyKey),
      );
      return mapRoute(_map(response.data)!);
    }, 'No se pudo confirmar la recepción.');
  }

  @override
  Future<LogisticsShipment> recordAttempt({
    required int shipmentId,
    required AttemptRequest request,
  }) {
    return _call(() async {
      final response = await _dio.post<Object?>(
        '$_base/shipments/$shipmentId/attempts',
        data: request.toJson(),
        // The operation id doubles as the HTTP idempotency key.
        options: _options(idempotencyKey: request.clientOperationId),
      );
      return mapShipment(_map(_map(response.data)!['data'])!);
    }, 'No se pudo registrar la entrega.');
  }

  @override
  Future<LogisticsShipment> voidCollection({
    required int collectionId,
    required String reason,
    required String idempotencyKey,
  }) {
    return _call(() async {
      final response = await _dio.post<Object?>(
        '$_base/collections/$collectionId/void',
        data: {'reason': reason},
        options: _options(idempotencyKey: idempotencyKey),
      );
      return mapShipment(_map(_map(response.data)!['data'])!);
    }, 'No se pudo anular el cobro.');
  }

  @override
  Future<RouteSettlement> closeRoute({
    required int routeId,
    required String idempotencyKey,
  }) {
    return _call(() async {
      final response = await _dio.post<Object?>(
        '$_base/routes/$routeId/close',
        data: const <String, Object?>{},
        options: _options(idempotencyKey: idempotencyKey),
      );
      return mapSettlement(_map(response.data)!);
    }, 'No se pudo cerrar el recorrido.');
  }

  @override
  Future<RouteSettlement> loadSettlement(int routeId, {required bool closed}) {
    return _call(() async {
      final response = await _dio.get<Object?>(
        closed
            ? '$_base/routes/$routeId/settlement'
            : '$_base/routes/$routeId/settlement/preview',
        options: _options(),
      );
      return mapSettlement(_map(response.data)!);
    }, 'No se pudo cargar la rendición.');
  }
}

LogisticsException mapLogisticsError(DioException error, String fallback) {
  final isNetwork =
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      (error.type == DioExceptionType.unknown && error.response == null);
  if (isNetwork) {
    return const LogisticsException(
      'Sin conexión. Lo guardamos y se enviará al recuperar señal.',
      isNetwork: true,
    );
  }
  final details = tryParseProblemDetails(error.response?.data);
  final statusCode = resolveErrorStatusCode(error, details: details);
  final data = error.response?.data;
  final code = data is Map ? data['code'] as String? : null;
  final detail = data is Map ? data['detail'] as String? : null;
  return LogisticsException(
    detail ?? details?.detail ?? fallback,
    code: code,
    statusCode: statusCode,
    // 5xx may have been applied or not; the same id makes a retry safe.
    isNetwork: statusCode != null && statusCode >= 500,
  );
}

Map<String, Object?>? _map(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return value.map((key, item) => MapEntry('$key', item));
  return null;
}

List<Object?> _list(Object? value) => value is List ? value : const [];

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value) ?? num.tryParse(value)?.toInt();
  }
  return null;
}

double? _double(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String? _string(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

LogisticsShipment mapShipment(Map<String, Object?> json) {
  final lastAttempt = _map(json['lastAttempt']);
  return LogisticsShipment(
    id: _int(json['id'])!,
    trackingNumber: _string(json['trackingNumber']) ?? '—',
    sourceOrder: _string(json['sourceOrder']),
    senderName: _string(json['senderName']),
    remito: _string(json['remito']),
    recipientName: _string(json['recipientName']),
    recipientPhone: _string(json['recipientPhone']),
    addressText: _string(json['addressText']),
    locality: _string(json['locality']),
    plusCode: _string(json['plusCode']),
    latitude: _double(json['latitude']),
    longitude: _double(json['longitude']),
    notes: _string(json['notes']),
    packages: _int(json['packages']) ?? 1,
    amountToCollect: _int(json['amountToCollect']) ?? 0,
    collectedAmount: _int(json['collectedAmount']) ?? 0,
    status: ShipmentStatus.fromApi(_string(json['status'])),
    collectionStatus: CollectionStatus.fromApi(
      _string(json['collectionStatus']),
    ),
    lastAttempt: lastAttempt == null
        ? null
        : ShipmentAttempt(
            id: _int(lastAttempt['id']) ?? 0,
            delivered: lastAttempt['result'] == 'DELIVERED',
            reason: _string(lastAttempt['reason']),
            note: _string(lastAttempt['note']),
            occurredAt:
                _date(lastAttempt['occurredAt']) ?? DateTime.now().toUtc(),
          ),
    collections: _list(json['collections'])
        .map(_map)
        .whereType<Map<String, Object?>>()
        .map(
          (collection) => ShipmentCollection(
            id: _int(collection['id']) ?? 0,
            amount: _int(collection['amount']) ?? 0,
            voided: collection['status'] == 'VOIDED',
            occurredAt:
                _date(collection['occurredAt']) ?? DateTime.now().toUtc(),
            note: _string(collection['note']),
            voidReason: _string(collection['voidReason']),
          ),
        )
        .toList(growable: false),
  );
}

LogisticsRoute mapRoute(Map<String, Object?> json) {
  final carrier = _map(json['carrier']) ?? const <String, Object?>{};
  final import = _map(json['import']) ?? const <String, Object?>{};
  return LogisticsRoute(
    id: _int(json['id'])!,
    status: RouteStatus.fromApi(_string(json['status'])),
    version: _int(json['version']) ?? 0,
    businessDate: _string(json['businessDate']) ?? '',
    carrierName: _string(carrier['name']) ?? 'Empresa de logística',
    sheetNumber: _string(import['sheetNumber']) ?? '',
    receivedAt: _date(json['receivedAt']),
    closedAt: _date(json['closedAt']),
    stops: _list(json['stops'])
        .map(_map)
        .whereType<Map<String, Object?>>()
        .map(
          (stop) => RouteStop(
            id: _int(stop['id']) ?? 0,
            sequence: _int(stop['sequence']) ?? 0,
            addressText: _string(stop['addressText']),
            locality: _string(stop['locality']),
            plusCode: _string(stop['plusCode']),
            latitude: _double(stop['latitude']),
            longitude: _double(stop['longitude']),
            shipments: _list(stop['shipments'])
                .map(_map)
                .whereType<Map<String, Object?>>()
                .map(mapShipment)
                .toList(growable: false),
          ),
        )
        .toList(growable: false),
  );
}

RouteSettlement mapSettlement(Map<String, Object?> json) {
  // Closed routes answer {.., snapshot}; the open-route preview is the snapshot.
  final snapshot = _map(json['snapshot']) ?? json;
  final counts = _map(snapshot['counts']) ?? const <String, Object?>{};
  List<SettlementReturnLine> lines(Object? value) => _list(value)
      .map(_map)
      .whereType<Map<String, Object?>>()
      .map(
        (line) => SettlementReturnLine(
          shipmentId: _int(line['shipmentId']) ?? 0,
          trackingNumber: _string(line['trackingNumber']) ?? '—',
          senderName: _string(line['senderName']),
          packages: _int(line['packages']) ?? 1,
          reason: _string(line['reason']),
        ),
      )
      .toList(growable: false);
  return RouteSettlement(
    expectedAmount: _int(snapshot['expectedAmount']) ?? 0,
    collectedAmount: _int(snapshot['collectedAmount']) ?? 0,
    differenceAmount: _int(snapshot['differenceAmount']) ?? 0,
    deliveredCount: _int(counts['delivered']) ?? 0,
    returnPendingCount: _int(counts['returnPending']) ?? 0,
    missingCount: _int(counts['missing']) ?? 0,
    toReturn: lines(snapshot['toReturn']),
    missing: lines(snapshot['missing']),
    generatedAt: _date(json['generatedAt']),
  );
}
