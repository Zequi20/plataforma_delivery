import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/api_deliveries_repository.dart';

void main() {
  test('maps the product breakdown and authoritative order total', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-products',
          'status': 'ASSIGNED',
          'currency': 'PYG',
          'total': '60000',
          'items': <Object?>[
            <String, Object?>{
              'productId': 101,
              'sku': 'PIZZA-G',
              'name': 'Pizza grande',
              'quantity': 2,
              'unitPrice': 24000,
            },
            <String, Object?>{
              'productId': 202,
              'name': 'Gaseosa',
              'quantity': 1,
              'unitPrice': '10000',
            },
          ],
        },
      ],
    });

    final snapshot = await repository.loadDashboard();
    final delivery = snapshot.assignedDeliveries.single;

    expect(delivery.itemsCount, 2);
    expect(delivery.items, hasLength(2));
    expect(delivery.items.first.productId, '101');
    expect(delivery.items.first.name, 'Pizza grande');
    expect(delivery.items.first.sku, 'PIZZA-G');
    expect(delivery.items.first.quantity, 2);
    expect(delivery.items.first.unitPrice, 24000);
    expect(delivery.items.first.resolvedLineTotal, 48000);
    expect(delivery.finalTotal, 60000);
  });

  test('reads customer coordinates from a GPS delivery address', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-1',
          'status': 'ASSIGNED',
          'address': 'GPS -25.452533, -56.432621',
        },
      ],
    });

    final snapshot = await repository.loadDashboard(courierId: 'courier-1');
    final delivery = snapshot.assignedDeliveries.single;

    expect(delivery.dropoff.address, 'GPS -25.452533, -56.432621');
    expect(delivery.dropoff.latitude, -25.452533);
    expect(delivery.dropoff.longitude, -56.432621);
  });

  test('accepts spacing, casing and colon variants of GPS addresses', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-2',
          'status': 'ASSIGNED',
          'deliveryLocation': <String, Object?>{},
          'deliveryAddress': ' gps:  -25.452533,-56.432621 ',
        },
      ],
    });

    final snapshot = await repository.loadDashboard();
    final delivery = snapshot.assignedDeliveries.single;

    expect(delivery.dropoff.latitude, -25.452533);
    expect(delivery.dropoff.longitude, -56.432621);
  });

  test('prefers valid explicit coordinates over the GPS address', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-3',
          'status': 'ASSIGNED',
          'deliveryLocation': <String, Object?>{
            'address': 'GPS -25.452533, -56.432621',
            'latitude': -25.3,
            'longitude': -57.6,
          },
        },
      ],
    });

    final snapshot = await repository.loadDashboard();
    final delivery = snapshot.assignedDeliveries.single;

    expect(delivery.dropoff.latitude, -25.3);
    expect(delivery.dropoff.longitude, -57.6);
  });

  test('does not accept GPS coordinates outside valid bounds', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-4',
          'status': 'ASSIGNED',
          'address': 'GPS -125.452533, -256.432621',
        },
      ],
    });

    final snapshot = await repository.loadDashboard();
    final delivery = snapshot.assignedDeliveries.single;

    expect(delivery.dropoff.latitude, isNull);
    expect(delivery.dropoff.longitude, isNull);
  });
}

ApiDeliveriesRepository _repositoryFor(Object? payload) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        handler.resolve(
          Response<Object?>(
            requestOptions: options,
            statusCode: 200,
            data: payload,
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
