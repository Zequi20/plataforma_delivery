import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/api_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/operational_message.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/repositories/deliveries_repository.dart';

void main() {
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

  test('maps product details, quantities, prices and order total', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-5',
          'status': 'ASSIGNED',
          'currency': 'PYG',
          'total': '105000',
          'items': <Object?>[
            <String, Object?>{
              'productId': 1001,
              'sku': 'PIZ-GRA',
              'name': 'Pizza grande muzzarella',
              'quantity': 2,
              'unitPrice': 45000,
            },
            <String, Object?>{
              'productId': 1002,
              'name': 'Gaseosa 1,5 L',
              'quantity': 1,
              'unitPrice': '15000',
            },
          ],
        },
      ],
    });

    final snapshot = await repository.loadDashboard();
    final delivery = snapshot.assignedDeliveries.single;

    expect(delivery.itemsCount, 2);
    expect(delivery.items, hasLength(2));
    expect(delivery.items.first.productId, '1001');
    expect(delivery.items.first.sku, 'PIZ-GRA');
    expect(delivery.items.first.name, 'Pizza grande muzzarella');
    expect(delivery.items.first.quantity, 2);
    expect(delivery.items.first.unitPrice, 45000);
    expect(delivery.items.first.lineTotal, 90000);
    expect(delivery.finalTotal, 105000);
  });

  test('maps the canonical estimated delivery timestamp', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-eta',
          'status': 'ASSIGNED',
          'estimatedDeliveryAt': '2026-09-06T19:30:00Z',
        },
      ],
    });

    final snapshot = await repository.loadDashboard();

    expect(
      snapshot.assignedDeliveries.single.estimatedDeliveryAt,
      DateTime.utc(2026, 9, 6, 19, 30),
    );
  });

  test('updates estimated delivery in UTC with optimistic version', () async {
    String? requestedPath;
    Map<String, dynamic>? requestedBody;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requestedPath = options.path;
          requestedBody = Map<String, dynamic>.from(options.data as Map);
          handler.resolve(
            Response<Object?>(
              requestOptions: options,
              statusCode: 200,
              data: <String, Object?>{
                'data': <String, Object?>{
                  'id': 'order-eta',
                  'status': 'ASSIGNED',
                  'version': 5,
                  'estimatedDeliveryAt': '2026-09-06T20:45:00Z',
                },
              },
            ),
          );
        },
      ),
    );
    final repository = ApiDeliveriesRepository(
      dio: dio,
      ordersBaseUrl: 'https://orders.test/api/v1',
      authBaseUrl: 'https://auth.test/api/v1',
    );

    final updated = await repository.updateEstimatedDelivery(
      orderId: 'order-eta',
      estimatedDeliveryAt: DateTime.parse('2026-09-06T17:45:00-03:00'),
      expectedVersion: 4,
    );

    expect(
      requestedPath,
      'https://orders.test/api/v1/orders/order-eta/estimated-delivery',
    );
    expect(requestedBody?['estimatedDeliveryAt'], '2026-09-06T20:45:00.000Z');
    expect(requestedBody?['expectedVersion'], 4);
    expect(updated.version, 5);
  });

  test('calculates total from items when legacy response omits it', () async {
    final repository = _repositoryFor(<String, Object?>{
      'data': <Object?>[
        <String, Object?>{
          'id': 'order-6',
          'status': 'ASSIGNED',
          'items': <Object?>[
            <String, Object?>{
              'productId': 1001,
              'name': 'Producto',
              'quantity': 3,
              'unitPrice': 2500,
            },
          ],
        },
      ],
    });

    final snapshot = await repository.loadDashboard();

    expect(snapshot.assignedDeliveries.single.finalTotal, 7500);
  });

  test(
    'maps a custom order with its route, request and pending price',
    () async {
      final repository = _repositoryFor(<String, Object?>{
        'data': <Object?>[
          <String, Object?>{
            'id': 'custom-1',
            'code': 'C-100',
            'status': 'ASSIGNED',
            'orderType': 'CUSTOM',
            'currency': 'PYG',
            'version': 3,
            'priceStatus': 'PENDING',
            'estimatedDeliveryCost': 15000,
            'customRequest': <String, Object?>{
              'productDescription': 'Comprar una cafetera italiana',
              'contactPhone': '+595981000000',
              'origin': <String, Object?>{
                'label': 'Mercado 4',
                'address': 'Mercado 4, local 15',
                'latitude': -25.3001,
                'longitude': -57.6201,
              },
              'destination': <String, Object?>{
                'label': 'Casa del cliente',
                'address': 'Eusebio Ayala 4200',
                'latitude': -25.3102,
                'longitude': -57.5902,
              },
            },
          },
        ],
      });

      final snapshot = await repository.loadDashboard();
      final delivery = snapshot.assignedDeliveries.single;

      expect(delivery.isCustom, isTrue);
      expect(delivery.code, '#C-100');
      expect(delivery.merchantName, 'Mercado 4');
      expect(delivery.pickup.address, 'Mercado 4, local 15');
      expect(delivery.pickup.latitude, -25.3001);
      expect(delivery.dropoff.address, 'Eusebio Ayala 4200');
      expect(delivery.dropoff.longitude, -57.5902);
      expect(delivery.itemsCount, 1);
      expect(delivery.productDescription, 'Comprar una cafetera italiana');
      expect(delivery.contactPhone, '+595981000000');
      expect(delivery.estimatedDeliveryCost, 15000);
      expect(delivery.isPriceConfirmed, isFalse);
      expect(delivery.finalTotal, isNull);
    },
  );

  test('does not expose technical backend error copy', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException.badResponse(
              statusCode: 409,
              requestOptions: options,
              response: Response<Object?>(
                requestOptions: options,
                statusCode: 409,
                data: const <String, Object?>{
                  'title': 'Conflict',
                  'detail': 'Order status changed to IN_PROGRESS',
                  'status': 409,
                },
              ),
            ),
          );
        },
      ),
    );
    final repository = ApiDeliveriesRepository(
      dio: dio,
      ordersBaseUrl: 'https://orders.test/api/v1',
      authBaseUrl: 'https://auth.test/api/v1',
    );

    await expectLater(
      repository.loadDashboard(),
      throwsA(
        isA<DeliveriesException>().having(
          (error) => error.message,
          'message',
          'El pedido cambió recientemente. Actualiza la lista e intenta nuevamente.',
        ),
      ),
    );
  });

  test(
    'sends a predefined operational message with the canonical payload',
    () async {
      String? requestedPath;
      Map<String, dynamic>? requestedBody;
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requestedPath = options.path;
            requestedBody = Map<String, dynamic>.from(options.data as Map);
            handler.resolve(
              Response<Object?>(
                requestOptions: options,
                statusCode: 201,
                data: <String, Object?>{
                  'data': <String, Object?>{
                    'id': 17,
                    'orderId': 4201,
                    'senderId': 91,
                    'courierId': 7,
                    'type': 'ARRIVING',
                    'text': 'Estoy llegando.',
                    'createdAt': '2026-09-12T15:00:00Z',
                  },
                },
              ),
            );
          },
        ),
      );
      final repository = ApiDeliveriesRepository(
        dio: dio,
        ordersBaseUrl: 'https://orders.test/api/v1',
      );

      final message = await repository.sendOperationalMessage(
        orderId: '4201',
        type: OperationalMessageType.arriving,
      );

      expect(requestedPath, 'https://orders.test/api/v1/orders/4201/messages');
      expect(requestedBody, <String, dynamic>{'type': 'ARRIVING'});
      expect(message.type, OperationalMessageType.arriving);
      expect(message.text, 'Estoy llegando.');
    },
  );

  test(
    'maps a forbidden operational message response to a typed failure',
    () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException.badResponse(
                statusCode: 403,
                requestOptions: options,
                response: Response<Object?>(
                  requestOptions: options,
                  statusCode: 403,
                  data: const <String, Object?>{
                    'title': 'Forbidden',
                    'detail': 'Only the assigned courier can send messages',
                    'status': 403,
                    'code': 'MESSAGE_SENDER_NOT_ASSIGNED',
                  },
                ),
              ),
            );
          },
        ),
      );
      final repository = ApiDeliveriesRepository(
        dio: dio,
        ordersBaseUrl: 'https://orders.test/api/v1',
      );

      await expectLater(
        repository.sendOperationalMessage(
          orderId: '4201',
          type: OperationalMessageType.arriving,
        ),
        throwsA(
          isA<OperationalMessageException>().having(
            (error) => error.failure,
            'failure',
            OperationalMessageFailure.forbidden,
          ),
        ),
      );
    },
  );

  test(
    'maps connectivity failures to a safe operational message error',
    () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
          },
        ),
      );
      final repository = ApiDeliveriesRepository(
        dio: dio,
        ordersBaseUrl: 'https://orders.test/api/v1',
      );

      await expectLater(
        repository.sendOperationalMessage(
          orderId: '4201',
          type: OperationalMessageType.arriving,
        ),
        throwsA(
          isA<OperationalMessageException>()
              .having(
                (error) => error.failure,
                'failure',
                OperationalMessageFailure.network,
              )
              .having(
                (error) => error.message,
                'message',
                contains('conectarnos'),
              ),
        ),
      );
    },
  );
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
