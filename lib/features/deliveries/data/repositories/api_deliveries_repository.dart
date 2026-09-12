import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/config/app_env.dart';
import '../../../../core/network/problem_details.dart';
import '../../../../core/utils/api_datetime.dart';
import '../../domain/entities/courier_dashboard_snapshot.dart';
import '../../domain/entities/courier_offer.dart';
import '../../domain/entities/courier_location_sample.dart';
import '../../domain/entities/courier_shift.dart';
import '../../domain/entities/delivery_item.dart';
import '../../domain/entities/delivery_location.dart';
import '../../domain/entities/delivery_task.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../../domain/entities/delivery_update.dart';
import '../../domain/entities/operational_message.dart';
import '../../domain/repositories/deliveries_repository.dart';
import '../operational_message_error_mapper.dart';

class ApiDeliveriesRepository implements DeliveriesRepository {
  ApiDeliveriesRepository({
    required Dio dio,
    this.ordersBaseUrl = AppEnv.ordersBaseUrl,
    this.authBaseUrl = AppEnv.authBaseUrl,
  }) : _dio = dio;

  final Dio _dio;
  final String ordersBaseUrl;
  final String authBaseUrl;

  @override
  Stream<DeliveryUpdate> watchDeliveryUpdates({required String accessToken}) {
    late final StreamController<DeliveryUpdate> controller;
    io.Socket? socket;

    void handleEvent(Object? payload, DeliveryUpdateKind kind) {
      final root = _asMap(payload);
      final snapshot = _asMap(root?['snapshot']);
      final task = _mapDeliveryTask(snapshot?['order'] ?? root);
      if (controller.isClosed) return;
      controller.add(
        DeliveryUpdate(delivery: task, kind: kind, requiresRefresh: true),
      );
    }

    void handleAssigned(Object? payload) {
      handleEvent(payload, DeliveryUpdateKind.assigned);
    }

    void handleCreated(Object? payload) {
      handleEvent(payload, DeliveryUpdateKind.assigned);
    }

    void handleUpdated(Object? payload) {
      handleEvent(payload, DeliveryUpdateKind.updated);
    }

    void handlePriceConfirmed(Object? payload) {
      handleEvent(payload, DeliveryUpdateKind.priceConfirmed);
    }

    void handleItemsUpdated(Object? payload) {
      handleEvent(payload, DeliveryUpdateKind.itemsUpdated);
    }

    void handleOfferCreated(Object? payload) {
      final root = _asMap(payload);
      final offer = _mapCourierOffer(root);
      final serverNow = _readDateTime(root ?? const <String, dynamic>{}, const [
        'serverNow',
      ]);
      if (controller.isClosed || offer == null || serverNow == null) return;
      controller.add(
        DeliveryUpdate.offerCreated(offer: offer, serverNow: serverNow),
      );
    }

    void handleOfferClosed(Object? payload) {
      final root = _asMap(payload);
      final offerId = _readString(root, const ['id', 'offerId', 'offer_id']);
      final status = _readString(root, const ['status']);
      final serverNow = _readDateTime(root ?? const <String, dynamic>{}, const [
        'serverNow',
      ]);
      if (controller.isClosed ||
          offerId == null ||
          status == null ||
          serverNow == null) {
        return;
      }
      controller.add(
        DeliveryUpdate.offerClosed(
          offerId: offerId,
          status: status.toUpperCase(),
          serverNow: serverNow,
        ),
      );
    }

    void handleDeleted(Object? payload) {
      final root = _asMap(payload);
      final deliveryId = _readString(root, const ['id', 'orderId', 'order_id']);
      if (controller.isClosed) return;
      if (deliveryId == null) {
        controller.add(const DeliveryUpdate.synchronized());
        return;
      }
      controller.add(DeliveryUpdate.deleted(deliveryId));
    }

    void disconnect() {
      final currentSocket = socket;
      if (currentSocket == null) return;
      currentSocket
        ..off('order.created', handleCreated)
        ..off('order.assigned', handleAssigned)
        ..off('order.updated', handleUpdated)
        ..off('order.price_confirmed', handlePriceConfirmed)
        ..off('order.items_updated', handleItemsUpdated)
        ..off('order.deleted', handleDeleted)
        ..off('order.offer.created', handleOfferCreated)
        ..off('order.offer.closed', handleOfferClosed)
        ..off('orders.updated', handleUpdated)
        ..dispose();
      socket = null;
    }

    controller = StreamController<DeliveryUpdate>(
      onListen: () {
        final options = io.OptionBuilder()
            .setTransports(<String>['websocket'])
            .setPath(AppEnv.ordersSocketPath)
            .setAuth(<String, String>{'token': 'Bearer $accessToken'})
            .enableForceNew()
            .enableReconnection()
            .disableAutoConnect()
            .build();
        final connectedSocket = io.io(AppEnv.ordersSocketBaseUrl, options);
        socket = connectedSocket;
        connectedSocket
          ..onConnect((_) {
            debugPrint(
              'Delivery socket connected: ${AppEnv.ordersSocketBaseUrl}',
            );
            if (!controller.isClosed) {
              controller.add(const DeliveryUpdate.synchronized());
            }
          })
          ..onConnectError((error) {
            debugPrint('Delivery socket connection error: $error');
          })
          ..onError((error) {
            debugPrint('Delivery socket error: $error');
          })
          ..onDisconnect((reason) {
            debugPrint('Delivery socket disconnected: $reason');
          })
          ..on('order.created', handleCreated)
          ..on('order.assigned', handleAssigned)
          ..on('order.updated', handleUpdated)
          ..on('order.price_confirmed', handlePriceConfirmed)
          ..on('order.items_updated', handleItemsUpdated)
          ..on('order.deleted', handleDeleted)
          ..on('order.offer.created', handleOfferCreated)
          ..on('order.offer.closed', handleOfferClosed)
          ..on('orders.updated', handleUpdated)
          ..connect();
      },
      onCancel: disconnect,
    );

    return controller.stream;
  }

  @override
  Future<CurrentCourierOffer> loadCurrentCourierOffer() async {
    try {
      final response = await _dio.get<Object?>(
        '$ordersBaseUrl/courier-offers/current',
        options: Options(headers: const {'Accept': apiAcceptHeader}),
      );
      final root = _asMap(response.data);
      final serverNow = _readDateTime(root ?? const <String, dynamic>{}, const [
        'serverNow',
      ]);
      if (serverNow == null) {
        throw const DeliveriesException(
          'No se pudo sincronizar el tiempo de la oferta.',
        );
      }
      final data = root?['data'];
      if (data == null) {
        return CurrentCourierOffer(serverNow: serverNow);
      }
      final offer = _mapCourierOffer(data);
      if (offer == null) {
        throw const DeliveriesException(
          'No se pudo leer la oferta disponible.',
        );
      }
      return CurrentCourierOffer(serverNow: serverNow, offer: offer);
    } on DioException catch (error) {
      throw _courierOfferException(error);
    }
  }

  @override
  Future<DeliveryTask> acceptCourierOffer({required String offerId}) async {
    try {
      final response = await _dio.post<Object?>(
        '$ordersBaseUrl/courier-offers/$offerId/accept',
        options: Options(headers: const {'Accept': apiAcceptHeader}),
      );
      final delivery = _mapDeliveryTask(_extractObject(response.data));
      if (delivery == null) {
        throw const DeliveriesException('No se pudo leer el pedido asignado.');
      }
      return delivery;
    } on DioException catch (error) {
      throw _courierOfferException(error);
    }
  }

  @override
  Future<void> rejectCourierOffer({required String offerId}) async {
    try {
      await _dio.post<Object?>(
        '$ordersBaseUrl/courier-offers/$offerId/reject',
        options: Options(headers: const {'Accept': apiAcceptHeader}),
      );
    } on DioException catch (error) {
      throw _courierOfferException(error);
    }
  }

  @override
  Future<CourierDashboardSnapshot> loadDashboard({String? courierId}) async {
    try {
      final response = await _dio.get<Object?>(
        '$ordersBaseUrl/orders',
        queryParameters: <String, Object?>{
          'roleScope': 'courier',
          'courierId': courierId,
          'limit': 40,
          'expand': 'merchant,customer,courier',
        }..removeWhere((key, value) => value == null || value == ''),
        options: Options(headers: const {'Accept': apiAcceptHeader}),
      );
      final tasks = _extractItems(
        response.data,
      ).map(_mapDeliveryTask).whereType<DeliveryTask>().toList(growable: false);

      final assigned = tasks
          .where((delivery) => delivery.isActive)
          .toList(growable: false);
      final completed = tasks
          .where((delivery) => delivery.isDone)
          .toList(growable: false);
      final cancelled = tasks
          .where((delivery) => delivery.status == DeliveryTaskStatus.canceled)
          .toList(growable: false);

      return CourierDashboardSnapshot(
        shift: _mapShift(response.data, completed: completed),
        assignedDeliveries: assigned,
        completedDeliveries: completed,
        cancelledDeliveries: cancelled,
      );
    } on DioException catch (error) {
      throw DeliveriesException(_resolveNetworkError(error));
    } catch (_) {
      throw const DeliveriesException('No se pudieron cargar las entregas.');
    }
  }

  @override
  Future<DeliveryTask> updateDeliveryStatus({
    required String orderId,
    required DeliveryTaskStatus status,
    int? expectedVersion,
  }) async {
    try {
      final payload = <String, Object?>{'toStatus': status.apiValue};
      if (expectedVersion != null) {
        payload['expectedVersion'] = expectedVersion;
      }
      final response = await _dio.patch<Object?>(
        '$ordersBaseUrl/orders/$orderId/status',
        data: payload,
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
      final task = _mapDeliveryTask(_extractObject(response.data));
      if (task == null) {
        throw const DeliveriesException(
          'No se pudo leer el pedido actualizado.',
        );
      }
      return task;
    } on DioException catch (error) {
      throw DeliveriesException(_resolveNetworkError(error));
    }
  }

  @override
  Future<DeliveryTask> updateEstimatedDelivery({
    required String orderId,
    required DateTime estimatedDeliveryAt,
    required int expectedVersion,
  }) async {
    try {
      final response = await _dio.patch<Object?>(
        '$ordersBaseUrl/orders/$orderId/estimated-delivery',
        data: <String, Object?>{
          'estimatedDeliveryAt': estimatedDeliveryAt.toUtc().toIso8601String(),
          'expectedVersion': expectedVersion,
        },
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
      final task = _mapDeliveryTask(_extractObject(response.data));
      if (task == null) {
        throw const DeliveriesException(
          'No se pudo leer la estimación actualizada.',
        );
      }
      return task;
    } on DioException catch (error) {
      throw DeliveriesException(_resolveNetworkError(error));
    }
  }

  @override
  Future<DeliveryTask> confirmCustomPrice({
    required String orderId,
    required double total,
    required int expectedVersion,
  }) async {
    try {
      final response = await _dio.patch<Object?>(
        '$ordersBaseUrl/orders/$orderId/price',
        data: <String, Object?>{
          'total': total,
          'expectedVersion': expectedVersion,
        },
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
      final task = _mapDeliveryTask(_extractObject(response.data));
      if (task == null) {
        throw const DeliveriesException(
          'No se pudo leer el precio confirmado.',
        );
      }
      return task;
    } on DioException catch (error) {
      throw DeliveriesException(_resolveNetworkError(error));
    }
  }

  @override
  Future<OperationalMessage> sendOperationalMessage({
    required String orderId,
    required OperationalMessageType type,
    String? text,
  }) async {
    final normalizedOrderId = orderId.trim();
    final normalizedText = text?.trim();
    if (normalizedOrderId.isEmpty) {
      throw const OperationalMessageException(
        'No se pudo identificar el pedido.',
        failure: OperationalMessageFailure.validation,
      );
    }
    if (type.requiresText &&
        (normalizedText == null || normalizedText.isEmpty)) {
      throw const OperationalMessageException(
        'Escribe un mensaje antes de enviarlo.',
        failure: OperationalMessageFailure.validation,
      );
    }
    if (type.requiresText && normalizedText!.length > 300) {
      throw const OperationalMessageException(
        'El mensaje no puede superar los 300 caracteres.',
        failure: OperationalMessageFailure.validation,
      );
    }
    if (!type.requiresText &&
        normalizedText != null &&
        normalizedText.isNotEmpty) {
      throw const OperationalMessageException(
        'Los mensajes predefinidos no admiten texto adicional.',
        failure: OperationalMessageFailure.validation,
      );
    }

    try {
      final response = await _dio.post<Object?>(
        '$ordersBaseUrl/orders/${Uri.encodeComponent(normalizedOrderId)}/messages',
        data: <String, Object?>{
          'type': type.apiValue,
          if (type.requiresText) 'text': normalizedText,
        },
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
      final payload = _extractObject(response.data);
      if (payload == null) {
        throw const FormatException('Missing operational message payload.');
      }
      return OperationalMessage.fromJson(payload);
    } on DioException catch (error) {
      throw operationalMessageExceptionFromDio(error);
    } on FormatException {
      throw const OperationalMessageException(
        'No pudimos leer el mensaje enviado.',
        failure: OperationalMessageFailure.unknown,
      );
    }
  }

  @override
  Future<void> updateCourierLocation({
    required String orderId,
    required CourierLocationSample location,
  }) async {
    try {
      await _dio.put<Object?>(
        '$ordersBaseUrl/orders/$orderId/courier-location',
        data: <String, Object?>{
          'latitude': location.latitude,
          'longitude': location.longitude,
          if (location.accuracyMeters != null)
            'accuracyMeters': location.accuracyMeters,
          'capturedAt': location.capturedAt.toUtc().toIso8601String(),
        },
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
    } on DioException catch (error) {
      throw DeliveriesException(_resolveNetworkError(error));
    }
  }

  @override
  Future<void> setAvailability({
    required bool isOnline,
    String? courierId,
  }) async {
    final id = courierId?.trim();
    if (id == null || id.isEmpty) return;

    try {
      await _dio.patch<Object?>(
        '$authBaseUrl/couriers/$id',
        data: <String, Object?>{'available': isOnline, 'isOnline': isOnline},
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
    } on DioException catch (error) {
      throw DeliveriesException(_resolveNetworkError(error));
    }
  }

  CourierShift _mapShift(
    Object? payload, {
    required List<DeliveryTask> completed,
  }) {
    final root = _extractObject(payload);
    final summary =
        _asMap(root?['summary']) ??
        _asMap(root?['meta']) ??
        _asMap(root?['stats']);
    final earnings = completed.fold<double>(
      0,
      (total, delivery) => total + (delivery.earningsAmount ?? 0),
    );

    return CourierShift(
      isOnline:
          _readBool(summary, const ['isOnline', 'online', 'available']) ?? true,
      todayDeliveries:
          _readInt(summary, const ['todayDeliveries', 'completedToday']) ??
          completed.length,
      todayEarnings:
          _readDouble(summary, const ['todayEarnings', 'earningsToday']) ??
          earnings,
      currency: _readString(summary, const ['currency']) ?? 'PYG',
      acceptanceRate: _readDouble(summary, const [
        'acceptanceRate',
        'acceptance',
      ]),
      rating: _readDouble(summary, const ['rating', 'score']),
      activeMinutes: _readInt(summary, const [
        'activeMinutes',
        'onlineMinutes',
      ]),
      currentZone: _readString(summary, const ['zone', 'currentZone']),
    );
  }

  DeliveryTask? _mapDeliveryTask(Object? value) {
    final json = _asMap(value);
    if (json == null) return null;
    final id = _readString(json, const ['id', 'orderId', 'order_id']);
    if (id == null) return null;

    final merchant = _asMap(json['merchant']);
    final customer = _asMap(json['customer']);
    final customRequest = _asMap(json['customRequest']);
    final customOrigin = _asMap(customRequest?['origin']);
    final customDestination = _asMap(customRequest?['destination']);
    final isCustom =
        _readString(json, const ['orderType'])?.toUpperCase() == 'CUSTOM';
    final pickupLocation =
        customOrigin ??
        _asMap(json['pickup']) ??
        _asMap(json['pickupLocation']) ??
        _asMap(merchant?['address']) ??
        merchant;
    final dropoffLocation =
        customDestination ??
        _asMap(json['dropoff']) ??
        _asMap(json['dropoffLocation']) ??
        _asMap(json['deliveryLocation']) ??
        json;
    final code =
        _readString(json, const ['code', 'number', 'shortId']) ?? '#$id';
    final items = _readItems(
      json,
    ).map(_mapDeliveryItem).whereType<DeliveryItem>().toList(growable: false);
    final reportedTotal = _readDouble(json, const ['total', 'totalAmount']);
    final rawStatus = _readString(json, const [
      'status',
      'orderStatus',
      'deliveryStatus',
    ]);

    return DeliveryTask(
      id: id,
      code: code.startsWith('#') ? code : '#$code',
      status: deliveryTaskStatusFromRaw(rawStatus),
      rawStatus: rawStatus,
      merchantName:
          _readString(customOrigin, const ['label']) ??
          _readString(json, const ['merchantName', 'commerceName']) ??
          _readString(merchant, const ['name', 'merchantName']) ??
          'Comercio',
      customerName:
          _readString(json, const ['customerName', 'clientName']) ??
          _readString(customer, const ['name', 'email']) ??
          'Cliente',
      pickup: _mapLocation(pickupLocation, fallbackAddress: 'Retiro en local'),
      dropoff: _mapLocation(
        dropoffLocation,
        fallbackAddress:
            _readString(json, const ['address', 'deliveryAddress']) ??
            'Entrega a domicilio',
      ),
      itemsCount:
          _readInt(json, const ['itemsCount', 'itemCount', 'totalItems']) ??
          (isCustom ? 1 : items.length),
      currency: _readString(json, const ['currency']) ?? 'PYG',
      items: items,
      distanceKm: _readDouble(json, const ['distanceKm', 'distance']),
      earningsAmount: _readDouble(json, const [
        'courierFee',
        'deliveryFee',
        'earnings',
        'earningsAmount',
      ]),
      createdAt: _readDateTime(json, const ['createdAt', 'created_at']),
      estimatedPickupAt: _readDateTime(json, const [
        'estimatedPickupAt',
        'pickupEta',
      ]),
      estimatedDeliveryAt: _readDateTime(json, const [
        'estimatedDeliveryAt',
        'estimated_delivery_at',
        'estimatedDropoffAt',
        'deliveryEta',
        'eta',
      ]),
      version: _readInt(json, const ['version']),
      notes: _readString(json, const ['notes', 'deliveryNotes']),
      isCustom: isCustom,
      productDescription: _readString(customRequest, const [
        'productDescription',
      ]),
      contactPhone: _readString(customRequest, const ['contactPhone']),
      estimatedDeliveryCost: _readDouble(json, const ['estimatedDeliveryCost']),
      finalTotal: reportedTotal ?? _calculateItemsTotal(items),
      priceStatus: _readString(json, const ['priceStatus']) ?? 'CONFIRMED',
    );
  }

  CourierOffer? _mapCourierOffer(Object? value) {
    final json = _asMap(value);
    if (json == null) return null;
    final snapshot = _asMap(json['snapshot']);
    final offerJson = _asMap(snapshot?['offer']) ?? json;
    final orderJson = _asMap(json['order']) ?? _asMap(snapshot?['order']);
    final id = _readString(offerJson, const ['id', 'offerId', 'offer_id']);
    final orderId = _readString(offerJson, const ['orderId', 'order_id']);
    final courierId = _readString(offerJson, const ['courierId', 'courier_id']);
    final round = _readInt(offerJson, const ['round']);
    final sequence = _readInt(offerJson, const ['sequence']);
    final status = _readString(offerJson, const ['status']);
    final offeredAt = _readDateTime(offerJson, const ['offeredAt']);
    final expiresAt = _readDateTime(offerJson, const ['expiresAt']);
    final order = _mapDeliveryTask(orderJson);
    if (id == null ||
        orderId == null ||
        courierId == null ||
        round == null ||
        sequence == null ||
        status == null ||
        offeredAt == null ||
        expiresAt == null ||
        order == null) {
      return null;
    }

    return CourierOffer(
      id: id,
      orderId: orderId,
      courierId: courierId,
      round: round,
      sequence: sequence,
      merchantFavorite:
          _readBool(offerJson, const ['merchantFavorite']) ?? false,
      status: status.toUpperCase(),
      offeredAt: offeredAt,
      expiresAt: expiresAt,
      respondedAt: _readDateTime(offerJson, const ['respondedAt']),
      order: order,
    );
  }

  DeliveryItem? _mapDeliveryItem(Object? value) {
    final json = _asMap(value);
    if (json == null) return null;

    final productId = _readString(json, const [
      'productId',
      'product_id',
      'id',
    ]);
    final quantity = _readInt(json, const ['quantity', 'qty', 'count']);
    final unitPrice = _readDouble(json, const [
      'unitPrice',
      'price',
      'unit_amount',
    ]);
    if (productId == null ||
        quantity == null ||
        quantity <= 0 ||
        unitPrice == null ||
        !unitPrice.isFinite ||
        unitPrice < 0) {
      return null;
    }

    return DeliveryItem(
      productId: productId,
      name:
          _readString(json, const ['productName', 'name', 'title']) ??
          'Producto #$productId',
      quantity: quantity,
      unitPrice: unitPrice,
      sku: _readString(json, const ['sku']),
    );
  }

  double? _calculateItemsTotal(List<DeliveryItem> items) {
    if (items.isEmpty) return null;
    return items.fold<double>(0, (total, item) => total + item.lineTotal);
  }

  DeliveryLocation _mapLocation(
    Map<String, dynamic>? json, {
    required String fallbackAddress,
  }) {
    final address =
        _readString(json, const [
          'address',
          'formattedAddress',
          'street',
          'location',
        ]) ??
        fallbackAddress;
    final explicitLatitude = _readDouble(json, const ['latitude', 'lat']);
    final explicitLongitude = _readDouble(json, const [
      'longitude',
      'lng',
      'lon',
    ]);
    final hasExplicitCoordinates = _areValidCoordinates(
      explicitLatitude,
      explicitLongitude,
    );
    final addressCoordinates = hasExplicitCoordinates
        ? null
        : _coordinatesFromGpsAddress(address);

    return DeliveryLocation(
      label: _readString(json, const ['label', 'name', 'title']),
      address: address,
      latitude: hasExplicitCoordinates
          ? explicitLatitude
          : addressCoordinates?.latitude ?? explicitLatitude,
      longitude: hasExplicitCoordinates
          ? explicitLongitude
          : addressCoordinates?.longitude ?? explicitLongitude,
      instructions: _readString(json, const [
        'instructions',
        'notes',
        'reference',
      ]),
    );
  }

  ({double latitude, double longitude})? _coordinatesFromGpsAddress(
    String address,
  ) {
    final match = RegExp(
      r'^\s*GPS\s*(?::|=)?\s*'
      r'([+-]?(?:\d+(?:\.\d+)?|\.\d+))\s*[,;]\s*'
      r'([+-]?(?:\d+(?:\.\d+)?|\.\d+))\s*$',
      caseSensitive: false,
    ).firstMatch(address);
    if (match == null) return null;

    final latitude = double.tryParse(match.group(1)!);
    final longitude = double.tryParse(match.group(2)!);
    if (!_areValidCoordinates(latitude, longitude)) return null;
    return (latitude: latitude!, longitude: longitude!);
  }

  bool _areValidCoordinates(double? latitude, double? longitude) {
    return latitude != null &&
        longitude != null &&
        latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }

  List<Object?> _extractItems(Object? payload) {
    final root = _extractObject(payload);
    final direct = _asList(payload);
    if (direct != null) return direct;
    if (root == null) return const <Object?>[];

    final candidates = <Object?>[
      root['data'],
      root['items'],
      root['orders'],
      root['results'],
    ];

    for (final candidate in candidates) {
      final list = _asList(candidate);
      if (list != null) return list;
      final nested = _asMap(candidate);
      final nestedList =
          _asList(nested?['items']) ??
          _asList(nested?['orders']) ??
          _asList(nested?['data']);
      if (nestedList != null) return nestedList;
    }

    return const <Object?>[];
  }

  List<Object?> _readItems(Map<String, dynamic> json) {
    return _asList(json['items']) ??
        _asList(json['orderItems']) ??
        const <Object?>[];
  }

  Map<String, dynamic>? _extractObject(Object? payload) {
    final root = _asMap(payload);
    if (root == null) return null;
    final data = _asMap(root['data']);
    return data ?? root;
  }

  Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, dynamic item) => MapEntry(key.toString(), item));
    }
    return null;
  }

  List<Object?>? _asList(Object? value) {
    if (value is List<Object?>) return value;
    if (value is List) return value.cast<Object?>();
    return null;
  }

  String? _readString(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return null;
    for (final key in keys) {
      final raw = json[key];
      if (raw == null) continue;
      final value = raw.toString().trim();
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  int? _readInt(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return null;
    for (final key in keys) {
      final raw = json[key];
      if (raw == null) continue;
      if (raw is int) return raw;
      if (raw is num) return raw.round();
      final parsed = int.tryParse(raw.toString());
      if (parsed != null) return parsed;
    }
    return null;
  }

  double? _readDouble(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return null;
    for (final key in keys) {
      final raw = json[key];
      if (raw == null) continue;
      if (raw is num) return raw.toDouble();
      final parsed = double.tryParse(raw.toString());
      if (parsed != null) return parsed;
    }
    return null;
  }

  bool? _readBool(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return null;
    for (final key in keys) {
      final raw = json[key];
      if (raw == null) continue;
      if (raw is bool) return raw;
      final normalized = raw.toString().trim().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return null;
  }

  DateTime? _readDateTime(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final raw = json[key];
      if (raw == null) continue;
      final parsed = parseApiInstant(raw);
      if (parsed != null) return parsed;
    }
    return null;
  }

  String _resolveNetworkError(DioException error) {
    final problem = error.problemDetails;
    final statusCode = resolveErrorStatusCode(error, details: problem);
    if (statusCode == null) {
      return 'No pudimos conectarnos. Revisa tu conexión e intenta nuevamente.';
    }
    if (statusCode == 401) {
      return 'Tu sesión venció. Vuelve a iniciar sesión para continuar.';
    }
    if (statusCode == 403) {
      return 'Tu cuenta no tiene permiso para realizar esta acción.';
    }
    if (statusCode == 400 || statusCode == 422) {
      return 'Revisa los datos del pedido e intenta nuevamente.';
    }
    if (statusCode == 404) return 'No encontramos este pedido.';
    if (statusCode == 409) {
      return 'El pedido cambió recientemente. Actualiza la lista e intenta nuevamente.';
    }
    if (statusCode == 429) {
      return 'Realizaste demasiados intentos. Espera un momento y vuelve a intentar.';
    }
    if (statusCode >= 500) {
      return 'El servicio de pedidos no está disponible por el momento. Intenta más tarde.';
    }
    return 'No pudimos completar la acción. Intenta nuevamente.';
  }

  CourierOfferException _courierOfferException(DioException error) {
    final problem = error.problemDetails;
    final nestedExtensions = _asMap(problem?.extensions['extensions']);
    final code =
        _readString(problem?.extensions, const ['code']) ??
        _readString(nestedExtensions, const ['code']);
    final message = switch (code) {
      'OFFER_EXPIRED' ||
      'OFFER_NOT_PENDING' => 'El tiempo para responder esta oferta terminó.',
      'ORDER_ALREADY_ASSIGNED' =>
        'Este pedido ya fue asignado y la oferta dejó de estar disponible.',
      'ORDER_NOT_ASSIGNABLE' =>
        'Este pedido ya no está disponible para asignación.',
      'OFFER_NOT_FOUND' => 'La oferta ya no está disponible.',
      'OFFER_NOT_OWNED' => 'Esta oferta pertenece a otro repartidor.',
      'OFFER_ACCEPT_CONFLICT' =>
        'La oferta cambió mientras intentabas aceptarla.',
      _ => _resolveNetworkError(error),
    };
    return CourierOfferException(message, code: code);
  }
}
