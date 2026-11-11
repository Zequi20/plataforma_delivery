import '../entities/logistics_models.dart';

/// A delivery attempt as the device builds it; [clientOperationId] is
/// generated before the first send and reused on every retry.
class AttemptRequest {
  const AttemptRequest({
    required this.clientOperationId,
    required this.delivered,
    required this.occurredAt,
    this.reason,
    this.note,
    this.collectionAmount,
    this.collectionNote,
  });

  final String clientOperationId;
  final bool delivered;
  final DateTime occurredAt;
  final String? reason;
  final String? note;
  final int? collectionAmount;
  final String? collectionNote;

  Map<String, Object?> toJson() => {
    'clientOperationId': clientOperationId,
    'result': delivered ? 'DELIVERED' : 'FAILED',
    'occurredAt': occurredAt.toUtc().toIso8601String(),
    if (reason != null) 'reason': reason,
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
    if (collectionAmount != null)
      'collection': {
        'amount': collectionAmount,
        'method': 'CASH',
        if (collectionNote != null && collectionNote!.trim().isNotEmpty)
          'note': collectionNote!.trim(),
      },
  };

  static AttemptRequest fromJson(Map<String, Object?> json) {
    final collection = json['collection'];
    final collectionMap = collection is Map ? collection : null;
    return AttemptRequest(
      clientOperationId: json['clientOperationId'] as String,
      delivered: json['result'] == 'DELIVERED',
      occurredAt: DateTime.parse(json['occurredAt'] as String),
      reason: json['reason'] as String?,
      note: json['note'] as String?,
      collectionAmount: (collectionMap?['amount'] as num?)?.toInt(),
      collectionNote: collectionMap?['note'] as String?,
    );
  }
}

abstract class LogisticsRepository {
  Future<CurrentRoute> loadCurrentRoute();

  Future<LogisticsRoute> loadRoute(int routeId);

  Future<List<FailureReason>> loadFailureReasons();

  Future<LogisticsRoute> confirmReceipt({
    required int routeId,
    required List<int> missingShipmentIds,
    required String idempotencyKey,
  });

  Future<LogisticsShipment> recordAttempt({
    required int shipmentId,
    required AttemptRequest request,
  });

  Future<LogisticsShipment> voidCollection({
    required int collectionId,
    required String reason,
    required String idempotencyKey,
  });

  Future<RouteSettlement> closeRoute({
    required int routeId,
    required String idempotencyKey,
  });

  Future<RouteSettlement> loadSettlement(int routeId, {required bool closed});
}

class LogisticsException implements Exception {
  const LogisticsException(
    this.message, {
    this.code,
    this.statusCode,
    this.isNetwork = false,
  });

  final String message;
  final String? code;
  final int? statusCode;

  /// The request may not have reached the server: retry with the same id.
  final bool isNetwork;

  /// The module is off in orders-svc.
  bool get isDisabled => statusCode == 404 && code == null;

  @override
  String toString() => message;
}
