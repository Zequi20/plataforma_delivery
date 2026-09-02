import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/api_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/delivery_task_status.dart';

void main() {
  test(
    'loads the current courier offer and its server-calibrated deadline',
    () async {
      final repository = _repositoryWithHandler((options) {
        expect(options.method, 'GET');
        expect(
          options.path,
          'https://orders.test/api/v1/courier-offers/current',
        );
        return <String, Object?>{
          'serverNow': '2026-08-31T15:00:00.000Z',
          'data': <String, Object?>{
            'id': 91,
            'orderId': 4501,
            'courierId': 73,
            'round': 2,
            'sequence': 1,
            'merchantFavorite': true,
            'status': 'PENDING',
            'offeredAt': '2026-08-31T15:00:00.000Z',
            'expiresAt': '2026-08-31T15:00:20.000Z',
            'respondedAt': null,
            'order': <String, Object?>{
              'id': 4501,
              'status': 'CONFIRMED',
              'merchant': <String, Object?>{'id': 10, 'name': 'Pizza Norte'},
              'customer': <String, Object?>{'id': 20, 'name': 'Lucía'},
              'address': 'Tte. Vera 826',
              'currency': 'PYG',
              'total': 45000,
              'items': <Object?>[
                <String, Object?>{
                  'productId': 1001,
                  'name': 'Pizza grande',
                  'quantity': 1,
                  'unitPrice': 45000,
                },
              ],
            },
          },
        };
      });

      final result = await repository.loadCurrentCourierOffer();

      expect(result.serverNow, DateTime.utc(2026, 8, 31, 15));
      expect(result.offer?.id, '91');
      expect(result.offer?.round, 2);
      expect(result.offer?.merchantFavorite, isTrue);
      expect(result.offer?.responseWindow, const Duration(seconds: 20));
      expect(result.offer?.order.status, DeliveryTaskStatus.confirmed);
      expect(result.offer?.order.merchantName, 'Pizza Norte');
      expect(result.offer?.order.dropoff.address, 'Tte. Vera 826');
      expect(result.offer?.order.items, hasLength(1));
      expect(result.offer?.order.items.single.name, 'Pizza grande');
      expect(result.offer?.order.items.single.unitPrice, 45000);
      expect(result.offer?.order.items.single.lineTotal, 45000);
      expect(result.offer?.order.finalTotal, 45000);
    },
  );

  test('accepts and rejects offers through the dedicated endpoints', () async {
    final requests = <String>[];
    final repository = _repositoryWithHandler((options) {
      requests.add('${options.method} ${options.path}');
      if (options.path.endsWith('/accept')) {
        return <String, Object?>{
          'id': 4501,
          'status': 'ASSIGNED',
          'currency': 'PYG',
          'items': <Object?>[],
        };
      }
      return <String, Object?>{
        'serverNow': '2026-08-31T15:00:04.000Z',
        'data': <String, Object?>{'id': 91, 'status': 'REJECTED'},
      };
    });

    final assigned = await repository.acceptCourierOffer(offerId: '91');
    await repository.rejectCourierOffer(offerId: '92');

    expect(assigned.status, DeliveryTaskStatus.assigned);
    expect(requests, <String>[
      'POST https://orders.test/api/v1/courier-offers/91/accept',
      'POST https://orders.test/api/v1/courier-offers/92/reject',
    ]);
  });
}

ApiDeliveriesRepository _repositoryWithHandler(
  Object? Function(RequestOptions options) handler,
) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, requestHandler) {
        requestHandler.resolve(
          Response<Object?>(
            requestOptions: options,
            statusCode: 200,
            data: handler(options),
          ),
        );
      },
    ),
  );
  return ApiDeliveriesRepository(
    dio: dio,
    ordersBaseUrl: 'https://orders.test/api/v1',
    authBaseUrl: 'https://auth.test/api/v1',
  );
}
