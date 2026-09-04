import '../../domain/entities/delivery_task_status.dart';

class DeliveryStatusPresentation {
  const DeliveryStatusPresentation({
    required this.label,
    required this.title,
    required this.message,
  });

  final String label;
  final String title;
  final String message;
}

class DeliveryStatusPresenter {
  const DeliveryStatusPresenter._();

  static DeliveryStatusPresentation presentation(
    DeliveryTaskStatus status, {
    String? rawStatus,
  }) {
    if (rawStatus != null && !isKnownRawStatus(rawStatus)) {
      return unknownPresentation;
    }

    switch (status) {
      case DeliveryTaskStatus.placed:
        return const DeliveryStatusPresentation(
          label: 'Recibido',
          title: 'Hay un nuevo pedido',
          message:
              'Revisa los detalles del pedido para conocer los próximos pasos.',
        );
      case DeliveryTaskStatus.confirmed:
        return const DeliveryStatusPresentation(
          label: 'Listo para retiro en local',
          title: 'Pedido listo para retiro en local',
          message:
              'El pedido está listo en el comercio. Revisa los detalles antes de comenzar.',
        );
      case DeliveryTaskStatus.assigned:
        return const DeliveryStatusPresentation(
          label: 'Repartidor asignado',
          title: 'Nueva entrega asignada',
          message:
              'Tienes una nueva entrega. Revisa los detalles para comenzar.',
        );
      case DeliveryTaskStatus.pickedUp:
        return const DeliveryStatusPresentation(
          label: 'En camino',
          title: 'Entrega en curso',
          message:
              'El pedido ya fue retirado. Continúa hacia la dirección de entrega.',
        );
      case DeliveryTaskStatus.delivered:
        return const DeliveryStatusPresentation(
          label: 'Entregado',
          title: 'Entrega completada',
          message: 'El pedido fue entregado correctamente.',
        );
      case DeliveryTaskStatus.canceled:
        return const DeliveryStatusPresentation(
          label: 'Cancelado',
          title: 'Entrega cancelada',
          message:
              'Este pedido ya no debe entregarse. Revisa el detalle para más información.',
        );
    }
  }

  static DeliveryStatusPresentation presentationFromRaw(String? rawStatus) {
    final normalized = normalize(rawStatus);
    if (normalized == null || !isKnownRawStatus(normalized)) {
      return unknownPresentation;
    }
    return presentation(
      deliveryTaskStatusFromRaw(normalized),
      rawStatus: normalized,
    );
  }

  static String label(DeliveryTaskStatus status, {String? rawStatus}) {
    return presentation(status, rawStatus: rawStatus).label;
  }

  static bool isKnownRawStatus(String rawStatus) {
    return switch (normalize(rawStatus)) {
      'PENDING' ||
      'PLACED' ||
      'READY' ||
      'READY_FOR_PICKUP' ||
      'AVAILABLE' ||
      'CONFIRMED' ||
      'ASSIGNED' ||
      'ACCEPTED' ||
      'ORDER_ACCEPTED' ||
      'HEADING_TO_MERCHANT' ||
      'GOING_TO_MERCHANT' ||
      'ARRIVING_TO_MERCHANT' ||
      'PICKED_UP' ||
      'PICKEDUP' ||
      'IN_PROGRESS' ||
      'IN_TRANSIT' ||
      'HEADING_TO_CUSTOMER' ||
      'ON_THE_WAY' ||
      'OUT_FOR_DELIVERY' ||
      'DELIVERED' ||
      'COMPLETED' ||
      'CANCELLED' ||
      'CANCELED' ||
      'REJECTED' => true,
      _ => false,
    };
  }

  static String? normalize(String? rawStatus) {
    final raw = rawStatus?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw.toUpperCase().replaceAll(RegExp(r'[\s-]+'), '_');
  }

  static const DeliveryStatusPresentation
  unknownPresentation = DeliveryStatusPresentation(
    label: 'Con novedades',
    title: 'Hay novedades sobre una entrega',
    message:
        'Una entrega recibió una actualización. Revisa los detalles para obtener más información.',
  );
}
