import 'dart:async';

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

class FakeDeliveriesRepository implements DeliveriesRepository {
  FakeDeliveriesRepository({
    Duration artificialDelay = const Duration(milliseconds: 250),
    CourierOffer? currentOffer,
  }) : _artificialDelay = artificialDelay,
       _deliveries = _seedDeliveries(),
       _currentOffer = currentOffer;

  final Duration _artificialDelay;
  final List<DeliveryTask> _deliveries;
  final StreamController<DeliveryUpdate> _updates =
      StreamController<DeliveryUpdate>.broadcast();
  bool _isOnline = true;
  CourierOffer? _currentOffer;
  int _messageSequence = 1;
  String? lastLocationOrderId;
  CourierLocationSample? lastLocation;
  final List<OperationalMessage> sentOperationalMessages =
      <OperationalMessage>[];

  @override
  Future<CourierDashboardSnapshot> loadDashboard({String? courierId}) async {
    await Future<void>.delayed(_artificialDelay);
    return _snapshot();
  }

  @override
  Stream<DeliveryUpdate> watchDeliveryUpdates({required String accessToken}) {
    return _updates.stream;
  }

  void emitDeliveryUpdate(
    DeliveryTask delivery, {
    DeliveryUpdateKind kind = DeliveryUpdateKind.updated,
  }) {
    _replace(delivery);
    _updates.add(DeliveryUpdate(delivery: delivery, kind: kind));
  }

  void emitCourierOffer(CourierOffer offer, {DateTime? serverNow}) {
    _currentOffer = offer;
    _updates.add(
      DeliveryUpdate.offerCreated(
        offer: offer,
        serverNow: serverNow ?? DateTime.now().toUtc(),
      ),
    );
  }

  void emitCourierOfferClosed({
    required String offerId,
    String status = 'EXPIRED',
    DateTime? serverNow,
  }) {
    if (_currentOffer?.id == offerId) _currentOffer = null;
    _updates.add(
      DeliveryUpdate.offerClosed(
        offerId: offerId,
        status: status,
        serverNow: serverNow ?? DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Future<CurrentCourierOffer> loadCurrentCourierOffer() async {
    await Future<void>.delayed(_artificialDelay);
    return CurrentCourierOffer(
      serverNow: DateTime.now().toUtc(),
      offer: _currentOffer,
    );
  }

  @override
  Future<DeliveryTask> acceptCourierOffer({required String offerId}) async {
    await Future<void>.delayed(_artificialDelay);
    final offer = _currentOffer;
    if (offer == null || offer.id != offerId) {
      throw const CourierOfferException(
        'La oferta ya no está disponible.',
        code: 'OFFER_NOT_FOUND',
      );
    }
    final delivery = offer.order.copyWith(
      status: DeliveryTaskStatus.assigned,
      rawStatus: 'ASSIGNED',
      version: (offer.order.version ?? 0) + 1,
    );
    _replace(delivery);
    _currentOffer = null;
    return delivery;
  }

  @override
  Future<void> rejectCourierOffer({required String offerId}) async {
    await Future<void>.delayed(_artificialDelay);
    if (_currentOffer?.id != offerId) {
      throw const CourierOfferException(
        'La oferta ya no está disponible.',
        code: 'OFFER_NOT_FOUND',
      );
    }
    _currentOffer = null;
  }

  @override
  Future<DeliveryTask> updateDeliveryStatus({
    required String orderId,
    required DeliveryTaskStatus status,
    int? expectedVersion,
  }) async {
    await Future<void>.delayed(_artificialDelay);
    final delivery = _find(orderId);
    final updated = delivery.copyWith(
      status: status,
      rawStatus: status.apiValue,
      version: (delivery.version ?? 0) + 1,
    );
    _replace(updated);
    return updated;
  }

  @override
  Future<DeliveryTask> updateEstimatedDelivery({
    required String orderId,
    required DateTime estimatedDeliveryAt,
    required int expectedVersion,
  }) async {
    await Future<void>.delayed(_artificialDelay);
    final delivery = _find(orderId);
    if (!delivery.isActive) {
      throw const DeliveriesException(
        'La estimación no puede cambiarse en un pedido finalizado.',
      );
    }
    if ((delivery.version ?? 0) != expectedVersion) {
      throw const DeliveriesException(
        'El pedido cambió. Actualiza e intenta nuevamente.',
      );
    }
    if (!estimatedDeliveryAt.isAfter(DateTime.now())) {
      throw const DeliveriesException(
        'La hora estimada debe estar en el futuro.',
      );
    }
    final updated = delivery.copyWith(
      estimatedDeliveryAt: estimatedDeliveryAt.toUtc(),
      version: (delivery.version ?? 0) + 1,
    );
    _replace(updated);
    return updated;
  }

  @override
  Future<DeliveryTask> confirmCustomPrice({
    required String orderId,
    required double total,
    required int expectedVersion,
  }) async {
    await Future<void>.delayed(_artificialDelay);
    final delivery = _find(orderId);
    if (!delivery.isCustom || delivery.status != DeliveryTaskStatus.assigned) {
      throw const DeliveriesException(
        'El precio solo puede confirmarse para un pedido libre asignado.',
      );
    }
    if ((delivery.version ?? 0) != expectedVersion) {
      throw const DeliveriesException(
        'El pedido cambió. Actualiza e intenta nuevamente.',
      );
    }
    final updated = delivery.copyWith(
      finalTotal: total,
      priceStatus: 'CONFIRMED',
      version: (delivery.version ?? 0) + 1,
    );
    _replace(updated);
    return updated;
  }

  @override
  Future<void> updateCourierLocation({
    required String orderId,
    required CourierLocationSample location,
  }) async {
    await Future<void>.delayed(_artificialDelay);
    _find(orderId);
    lastLocationOrderId = orderId;
    lastLocation = location;
  }

  @override
  Future<OperationalMessage> sendOperationalMessage({
    required String orderId,
    required OperationalMessageType type,
    String? text,
  }) async {
    await Future<void>.delayed(_artificialDelay);
    final delivery = _find(orderId.trim());
    final normalizedText = text?.trim();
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
    if (delivery.status != DeliveryTaskStatus.assigned &&
        delivery.status != DeliveryTaskStatus.pickedUp) {
      throw const OperationalMessageException(
        'El pedido ya no permite enviar mensajes.',
        failure: OperationalMessageFailure.orderStateConflict,
      );
    }

    final message = OperationalMessage(
      id: 'fake-operational-message-${_messageSequence++}',
      orderId: delivery.id,
      senderId: 'fake-courier-user',
      courierId: 'fake-courier',
      type: type,
      text: normalizedText ?? type.predefinedText!,
      createdAt: DateTime.now().toUtc(),
    );
    sentOperationalMessages.add(message);
    return message;
  }

  @override
  Future<void> setAvailability({
    required bool isOnline,
    String? courierId,
  }) async {
    await Future<void>.delayed(_artificialDelay);
    _isOnline = isOnline;
  }

  CourierDashboardSnapshot _snapshot() {
    final assigned = _deliveries
        .where((delivery) => delivery.isActive)
        .toList(growable: false);
    final completed = _deliveries
        .where((delivery) => delivery.isDone)
        .toList(growable: false);
    final cancelled = _deliveries
        .where((delivery) => delivery.status == DeliveryTaskStatus.canceled)
        .toList(growable: false);
    final earnings = completed.fold<double>(
      0,
      (total, delivery) => total + (delivery.earningsAmount ?? 0),
    );

    return CourierDashboardSnapshot(
      shift: CourierShift(
        isOnline: _isOnline,
        todayDeliveries: completed.length,
        todayEarnings: earnings,
        currency: 'PYG',
        acceptanceRate: 0.92,
        rating: 4.86,
        activeMinutes: 186,
        currentZone: 'Centro',
      ),
      assignedDeliveries: assigned,
      completedDeliveries: completed,
      cancelledDeliveries: cancelled,
    );
  }

  DeliveryTask _find(String orderId) {
    for (final delivery in _deliveries) {
      if (delivery.id == orderId) return delivery;
    }
    throw const DeliveriesException('No se encontro el pedido.');
  }

  void _replace(DeliveryTask delivery) {
    final index = _deliveries.indexWhere((item) => item.id == delivery.id);
    if (index == -1) {
      _deliveries.add(delivery);
      return;
    }
    _deliveries[index] = delivery;
  }

  static List<DeliveryTask> _seedDeliveries() {
    final now = DateTime.now().toUtc();
    return <DeliveryTask>[
      DeliveryTask(
        id: 'o_4200',
        code: '#4200',
        status: DeliveryTaskStatus.assigned,
        merchantName: 'Negocio externo X',
        customerName: 'Cliente pedido libre',
        pickup: const DeliveryLocation(
          label: 'Lugar de compra',
          address: 'Av. España 123',
          latitude: -25.2822,
          longitude: -57.6351,
        ),
        dropoff: const DeliveryLocation(
          label: 'Lugar de entrega',
          address: 'Tte. Fariña 456',
          latitude: -25.29,
          longitude: -57.62,
        ),
        itemsCount: 1,
        currency: 'PYG',
        version: 0,
        isCustom: true,
        productDescription:
            'Una estufa negra; consultar antes si cambia la marca.',
        contactPhone: '+595981123456',
        estimatedDeliveryCost: 12000,
        priceStatus: 'PENDING',
        createdAt: now.subtract(const Duration(minutes: 3)),
        notes: 'Si no hay color negro, consultar.',
      ),
      DeliveryTask(
        id: 'o_4101',
        code: '#4101',
        status: DeliveryTaskStatus.assigned,
        merchantName: 'Pizza Norte',
        customerName: 'Lucia Benitez',
        pickup: const DeliveryLocation(
          label: 'Retiro en local',
          address: 'Av. Espana 1430',
          instructions: 'Mostrador lateral',
          latitude: -25.2858,
          longitude: -57.5783,
        ),
        dropoff: const DeliveryLocation(
          label: 'Entrega a domicilio',
          address: 'Tte. Vera 826',
          instructions: 'Casa con porton gris',
          latitude: -25.2924,
          longitude: -57.5931,
        ),
        itemsCount: 3,
        currency: 'PYG',
        items: const <DeliveryItem>[
          DeliveryItem(
            productId: '1001',
            sku: 'PIZ-GRA',
            name: 'Pizza grande muzzarella',
            quantity: 2,
            unitPrice: 45000,
          ),
          DeliveryItem(
            productId: '1002',
            sku: 'BEB-15',
            name: 'Gaseosa 1,5 L',
            quantity: 1,
            unitPrice: 15000,
          ),
        ],
        finalTotal: 105000,
        distanceKm: 4.2,
        earningsAmount: 12000,
        createdAt: now.subtract(const Duration(minutes: 18)),
        estimatedPickupAt: now.add(const Duration(minutes: 6)),
        estimatedDeliveryAt: now.add(const Duration(minutes: 24)),
        version: 3,
        notes: 'Confirmar bebida antes de retirar.',
      ),
      DeliveryTask(
        id: 'o_4102',
        code: '#4102',
        status: DeliveryTaskStatus.assigned,
        merchantName: 'Mercado San Jose',
        customerName: 'Diego Amarilla',
        pickup: const DeliveryLocation(
          label: 'Retiro en local',
          address: 'Mcal. Lopez 2201',
          latitude: -25.2891,
          longitude: -57.5751,
        ),
        dropoff: const DeliveryLocation(
          label: 'Entrega a domicilio',
          address: 'Cap. Figari 910',
          instructions: 'Piso 3, dpto. B',
          latitude: -25.2995,
          longitude: -57.5868,
        ),
        itemsCount: 6,
        currency: 'PYG',
        distanceKm: 3.4,
        earningsAmount: 10000,
        createdAt: now.subtract(const Duration(minutes: 5)),
        estimatedPickupAt: now.add(const Duration(minutes: 12)),
        estimatedDeliveryAt: now.add(const Duration(minutes: 32)),
        version: 1,
      ),
      DeliveryTask(
        id: 'o_4103',
        code: '#4103',
        status: DeliveryTaskStatus.pickedUp,
        merchantName: 'Farmacia Central',
        customerName: 'Ana Caballero',
        pickup: const DeliveryLocation(
          label: 'Retiro en local',
          address: 'Palma 540',
          latitude: -25.2805,
          longitude: -57.6351,
        ),
        dropoff: const DeliveryLocation(
          label: 'Entrega a domicilio',
          address: 'Brasil 1245',
          latitude: -25.2879,
          longitude: -57.6211,
        ),
        itemsCount: 2,
        currency: 'PYG',
        distanceKm: 2.1,
        earningsAmount: 8500,
        createdAt: now.subtract(const Duration(minutes: 2)),
        estimatedPickupAt: now.add(const Duration(minutes: 9)),
        estimatedDeliveryAt: now.add(const Duration(minutes: 28)),
        version: 1,
      ),
      DeliveryTask(
        id: 'o_4098',
        code: '#4098',
        status: DeliveryTaskStatus.delivered,
        merchantName: 'Cafe Lapacho',
        customerName: 'Marcos Rojas',
        pickup: const DeliveryLocation(address: 'Eligio Ayala 1120'),
        dropoff: const DeliveryLocation(address: 'Azara 744'),
        itemsCount: 2,
        currency: 'PYG',
        distanceKm: 2.8,
        earningsAmount: 9000,
        createdAt: now.subtract(const Duration(hours: 2)),
        estimatedDeliveryAt: now.subtract(
          const Duration(hours: 1, minutes: 25),
        ),
        version: 4,
      ),
      DeliveryTask(
        id: 'o_4097',
        code: '#4097',
        status: DeliveryTaskStatus.canceled,
        merchantName: 'Heladeria Las Palmas',
        customerName: 'Sofia Duarte',
        pickup: const DeliveryLocation(address: 'San Martin 890'),
        dropoff: const DeliveryLocation(address: 'Denis Roa 1340'),
        itemsCount: 1,
        currency: 'PYG',
        distanceKm: 1.7,
        earningsAmount: 0,
        createdAt: now.subtract(const Duration(hours: 3)),
        version: 2,
        notes: 'Cancelado por el cliente antes del retiro.',
      ),
    ];
  }
}
