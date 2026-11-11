import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/location/external_map_launcher.dart';
import 'package:y4pido_repartidor/features/logistics/data/api_logistics_repository.dart';
import 'package:y4pido_repartidor/features/logistics/domain/entities/logistics_models.dart';
import 'package:y4pido_repartidor/features/logistics/domain/repositories/logistics_repository.dart';

typedef _Handler =
    void Function(RequestOptions options, RequestInterceptorHandler handler);

ApiLogisticsRepository _repository(_Handler onRequest) {
  final dio = Dio();
  dio.interceptors.add(InterceptorsWrapper(onRequest: onRequest));
  return ApiLogisticsRepository(
    dio: dio,
    ordersBaseUrl: 'https://orders.test/api/v1',
  );
}

Map<String, Object?> _shipmentJson({
  int id = 3,
  String status = 'DELIVERED',
  String collected = '180000',
}) => {
  'id': id,
  'trackingNumber': '700001',
  'sourceOrder': '44',
  'senderName': 'Dropi',
  'recipientName': 'Destinatario Prueba',
  'recipientPhone': null,
  'addressText': 'GFFQ+VMF Coronel Oviedo - Calle sin nombre',
  'locality': 'Coronel Oviedo',
  'plusCode': 'GFFQ+VMF',
  'latitude': null,
  'longitude': null,
  'packages': 2,
  'amountToCollect': '180000',
  'collectedAmount': collected,
  'status': status,
  'collectionStatus': 'COLLECTED',
  'lastAttempt': {
    'id': 7,
    'result': 'DELIVERED',
    'reason': null,
    'occurredAt': '2026-10-29T15:00:00.000Z',
  },
  'collections': [
    {
      'id': 5,
      'amount': '180000',
      'status': 'RECORDED',
      'occurredAt': '2026-10-29T15:00:00.000Z',
    },
  ],
};

void main() {
  test('maps the current route with its stops and shipments', () async {
    late RequestOptions sent;
    final repository = _repository((options, handler) {
      sent = options;
      handler.resolve(
        Response<Object?>(
          requestOptions: options,
          statusCode: 200,
          data: {
            'data': {
              'id': 9,
              'status': 'IN_PROGRESS',
              'version': 2,
              'businessDate': '2026-10-29',
              'carrier': {'name': 'Fixy Logística'},
              'import': {'sheetNumber': '16523'},
              'stops': [
                {
                  'id': 1,
                  'sequence': 1,
                  'addressText': 'GFFQ+VMF Coronel Oviedo - Calle sin nombre',
                  'locality': 'Coronel Oviedo',
                  'plusCode': 'GFFQ+VMF',
                  'shipments': [_shipmentJson()],
                },
              ],
            },
            'openRouteIds': [9],
          },
        ),
      );
    });

    final current = await repository.loadCurrentRoute();

    expect(sent.path, 'https://orders.test/api/v1/logistics/routes/current');
    expect(current.openRouteIds, [9]);
    final route = current.route!;
    expect(route.status, RouteStatus.inProgress);
    expect(route.carrierName, 'Fixy Logística');
    expect(route.sheetNumber, '16523');
    final shipment = route.stops.single.shipments.single;
    expect(shipment.amountToCollect, 180000);
    expect(shipment.collectedAmount, 180000);
    expect(shipment.status, ShipmentStatus.delivered);
    expect(shipment.collections.single.id, 5);
    expect(route.stops.single.hasCoordinates, isFalse);
    expect(
      route.stops.single.searchQuery,
      'GFFQ+VMF, Coronel Oviedo, Paraguay',
    );
  });

  test('sends the attempt with its operation id as idempotency key', () async {
    late RequestOptions sent;
    final repository = _repository((options, handler) {
      sent = options;
      handler.resolve(
        Response<Object?>(
          requestOptions: options,
          statusCode: 201,
          data: {'data': _shipmentJson(), 'replayed': false},
        ),
      );
    });

    final shipment = await repository.recordAttempt(
      shipmentId: 3,
      request: AttemptRequest(
        clientOperationId: 'op-1234-5678',
        delivered: true,
        occurredAt: DateTime.utc(2026, 10, 29, 15),
        collectionAmount: 180000,
      ),
    );

    expect(
      sent.path,
      'https://orders.test/api/v1/logistics/shipments/3/attempts',
    );
    expect(sent.headers['Idempotency-Key'], 'op-1234-5678');
    expect(sent.data, {
      'clientOperationId': 'op-1234-5678',
      'result': 'DELIVERED',
      'occurredAt': '2026-10-29T15:00:00.000Z',
      'collection': {'amount': 180000, 'method': 'CASH'},
    });
    expect(shipment.status, ShipmentStatus.delivered);
  });

  test('maps a closed settlement and an open-route preview', () {
    final snapshot = {
      'expectedAmount': 400000,
      'collectedAmount': 399950,
      'differenceAmount': -50,
      'counts': {'delivered': 2, 'returnPending': 1, 'missing': 1},
      'toReturn': [
        {
          'shipmentId': 4,
          'trackingNumber': '700004',
          'senderName': 'TAVIM',
          'packages': 2,
          'reason': 'RECIPIENT_ABSENT',
        },
      ],
      'missing': [
        {'shipmentId': 5, 'trackingNumber': '700005', 'packages': 1},
      ],
    };
    final closed = mapSettlement({
      'generatedAt': '2026-10-29T22:00:00.000Z',
      'expectedAmount': '400000',
      'snapshot': snapshot,
    });
    final preview = mapSettlement(snapshot);

    for (final settlement in [closed, preview]) {
      expect(settlement.collectedAmount, 399950);
      expect(settlement.differenceAmount, -50);
      expect(settlement.returnPendingCount, 1);
      expect(settlement.toReturn.single.reason, 'RECIPIENT_ABSENT');
      expect(settlement.missing.single.trackingNumber, '700005');
    }
    expect(closed.generatedAt, isNotNull);
    expect(preview.generatedAt, isNull);
  });

  test('tells network failures from business errors', () async {
    final offline = _repository((options, handler) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        ),
      );
    });
    final network = await offline.loadCurrentRoute().then<Object?>(
      (_) => null,
      onError: (Object error) => error,
    );
    expect(network, isA<LogisticsException>());
    expect((network! as LogisticsException).isNetwork, isTrue);

    final closed = _repository((options, handler) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<Object?>(
            requestOptions: options,
            statusCode: 409,
            data: {
              'status': 409,
              'title': 'Route closed',
              'detail': 'El recorrido ya está cerrado.',
              'code': 'ROUTE_CLOSED',
            },
          ),
        ),
      );
    });
    final business = await closed
        .recordAttempt(
          shipmentId: 3,
          request: AttemptRequest(
            clientOperationId: 'op-1234-5678',
            delivered: false,
            reason: 'REJECTED',
            occurredAt: DateTime.utc(2026),
          ),
        )
        .then<Object?>((_) => null, onError: (Object error) => error);
    final exception = business! as LogisticsException;
    expect(exception.isNetwork, isFalse);
    expect(exception.code, 'ROUTE_CLOSED');
    expect(exception.message, 'El recorrido ya está cerrado.');

    final disabled = _repository((options, handler) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response<Object?>(
            requestOptions: options,
            statusCode: 404,
            data: {'status': 404, 'title': 'Not Found'},
          ),
        ),
      );
    });
    final off = await disabled.loadCurrentRoute().then<Object?>(
      (_) => null,
      onError: (Object error) => error,
    );
    expect((off! as LogisticsException).isDisabled, isTrue);
  });

  test('builds a Google Maps search for stops without coordinates', () {
    expect(
      googleMapsSearchUri('GFFQ+VMF, Coronel Oviedo, Paraguay').toString(),
      'https://www.google.com/maps/search/?api=1&query=GFFQ%2BVMF%2C+Coronel+Oviedo%2C+Paraguay',
    );
    expect(() => googleMapsSearchUri('  '), throwsArgumentError);
  });
}
