import 'package:flutter/foundation.dart';

import 'courier_offer.dart';
import 'delivery_task.dart';

enum DeliveryUpdateKind {
  assigned,
  updated,
  priceConfirmed,
  itemsUpdated,
  deleted,
  synchronized,
  offerCreated,
  offerClosed,
}

@immutable
class DeliveryUpdate {
  const DeliveryUpdate({
    required this.kind,
    this.delivery,
    this.removedDeliveryId,
    this.offer,
    this.closedOfferId,
    this.offerStatus,
    this.serverNow,
    this.requiresRefresh = false,
  });

  const DeliveryUpdate.synchronized()
    : delivery = null,
      removedDeliveryId = null,
      offer = null,
      closedOfferId = null,
      offerStatus = null,
      serverNow = null,
      kind = DeliveryUpdateKind.synchronized,
      requiresRefresh = true;

  const DeliveryUpdate.deleted(String deliveryId)
    : delivery = null,
      removedDeliveryId = deliveryId,
      offer = null,
      closedOfferId = null,
      offerStatus = null,
      serverNow = null,
      kind = DeliveryUpdateKind.deleted,
      requiresRefresh = true;

  const DeliveryUpdate.offerCreated({
    required CourierOffer this.offer,
    required DateTime this.serverNow,
  }) : delivery = null,
       removedDeliveryId = null,
       closedOfferId = null,
       offerStatus = null,
       kind = DeliveryUpdateKind.offerCreated,
       requiresRefresh = true;

  const DeliveryUpdate.offerClosed({
    required String offerId,
    required String status,
    required DateTime this.serverNow,
  }) : delivery = null,
       removedDeliveryId = null,
       offer = null,
       closedOfferId = offerId,
       offerStatus = status,
       kind = DeliveryUpdateKind.offerClosed,
       requiresRefresh = status == 'ACCEPTED';

  final DeliveryTask? delivery;
  final String? removedDeliveryId;
  final CourierOffer? offer;
  final String? closedOfferId;
  final String? offerStatus;
  final DateTime? serverNow;
  final DeliveryUpdateKind kind;
  final bool requiresRefresh;
}
