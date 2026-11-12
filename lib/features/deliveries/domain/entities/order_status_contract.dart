// GENERATED FILE. Source: Y4pido-api/packages/shared/src/order-status-contract.json
const int orderStatusContractVersion = 1;
const List<String> orderStatusValues = <String>[
  'PLACED',
  'CONFIRMED',
  'ASSIGNED',
  'PICKED_UP',
  'DELIVERED',
  'CANCELED',
];
const Map<String, String> orderStatusAliases = <String, String>{
  'PENDING': 'PLACED',
  'ORDER_CREATED': 'PLACED',
  'CREATED': 'PLACED',
  'READY': 'CONFIRMED',
  'AVAILABLE': 'CONFIRMED',
  'READY_FOR_PICKUP': 'CONFIRMED',
  'READY_FOR_DELIVERY': 'CONFIRMED',
  'PREPARING': 'CONFIRMED',
  'BEING_PREPARED': 'CONFIRMED',
  'ACCEPTED': 'ASSIGNED',
  'ORDER_ACCEPTED': 'ASSIGNED',
  'HEADING_TO_MERCHANT': 'ASSIGNED',
  'GOING_TO_MERCHANT': 'ASSIGNED',
  'ARRIVING_TO_MERCHANT': 'ASSIGNED',
  'PICKEDUP': 'PICKED_UP',
  'IN_TRANSIT': 'PICKED_UP',
  'ON_THE_WAY': 'PICKED_UP',
  'OUT_FOR_DELIVERY': 'PICKED_UP',
  'HEADING_TO_CUSTOMER': 'PICKED_UP',
  'DISPATCHED': 'PICKED_UP',
  'COMPLETED': 'DELIVERED',
  'DONE': 'DELIVERED',
  'FULFILLED': 'DELIVERED',
  'CANCELLED': 'CANCELED',
  'REJECTED': 'CANCELED',
  'DECLINED': 'CANCELED',
  'VOIDED': 'CANCELED',
};
const Map<String, List<String>> orderStatusWorkflows = <String, List<String>>{
  'DELIVERY': <String>[
    'PLACED',
    'CONFIRMED',
    'ASSIGNED',
    'PICKED_UP',
    'DELIVERED',
  ],
  'PICKUP': <String>['PLACED', 'CONFIRMED', 'DELIVERED'],
};
const Map<String, List<String>> orderStatusVisualTimelines =
    <String, List<String>>{
      'DELIVERY': <String>['ASSIGNED', 'PICKED_UP', 'DELIVERED'],
      'PICKUP': <String>['ASSIGNED', 'PICKED_UP', 'DELIVERED'],
      'SERVICE': <String>['ASSIGNED', 'PICKED_UP', 'DELIVERED'],
    };
const Map<String, Map<String, Map<String, String>>> orderStatusLabels =
    <String, Map<String, Map<String, String>>>{
      'customer': <String, Map<String, String>>{
        'DELIVERY': <String, String>{
          'PLACED': 'Recibido',
          'CONFIRMED': 'Buscando repartidor',
          'ASSIGNED': 'Repartidor asignado',
          'PICKED_UP': 'En camino',
          'DELIVERED': 'Entregado',
          'CANCELED': 'Cancelado',
        },
        'PICKUP': <String, String>{
          'PLACED': 'Recibido',
          'CONFIRMED': 'En preparación',
          'ASSIGNED': 'En preparación',
          'PICKED_UP': 'Listo para retirar',
          'DELIVERED': 'Retirado',
          'CANCELED': 'Cancelado',
        },
        'SERVICE': <String, String>{
          'PLACED': 'Recibido',
          'CONFIRMED': 'Confirmado',
          'ASSIGNED': 'Confirmado',
          'PICKED_UP': 'Confirmado',
          'DELIVERED': 'Realizado',
          'CANCELED': 'Cancelado',
        },
      },
      'merchant': <String, Map<String, String>>{
        'DELIVERY': <String, String>{
          'PLACED': 'Creado',
          'CONFIRMED': 'Confirmado',
          'ASSIGNED': 'Repartidor asignado',
          'PICKED_UP': 'En camino',
          'DELIVERED': 'Entregado',
          'CANCELED': 'Cancelado',
        },
        'PICKUP': <String, String>{
          'PLACED': 'Creado',
          'CONFIRMED': 'En preparación',
          'ASSIGNED': 'En preparación',
          'PICKED_UP': 'Retirado',
          'DELIVERED': 'Retirado',
          'CANCELED': 'Cancelado',
        },
        'SERVICE': <String, String>{
          'PLACED': 'Creado',
          'CONFIRMED': 'Confirmado',
          'ASSIGNED': 'Confirmado',
          'PICKED_UP': 'Confirmado',
          'DELIVERED': 'Realizado',
          'CANCELED': 'Cancelado',
        },
      },
      'courier': <String, Map<String, String>>{
        'DELIVERY': <String, String>{
          'PLACED': 'Recibido',
          'CONFIRMED': 'Listo para retirar en local',
          'ASSIGNED': 'Repartidor asignado',
          'PICKED_UP': 'En camino',
          'DELIVERED': 'Entregado',
          'CANCELED': 'Cancelado',
        },
        'PICKUP': <String, String>{
          'PLACED': 'Recibido',
          'CONFIRMED': 'Listo para retirar en local',
          'ASSIGNED': 'Repartidor asignado',
          'PICKED_UP': 'En camino',
          'DELIVERED': 'Entregado',
          'CANCELED': 'Cancelado',
        },
        'SERVICE': <String, String>{
          'PLACED': 'Recibido',
          'CONFIRMED': 'Listo para retirar en local',
          'ASSIGNED': 'Repartidor asignado',
          'PICKED_UP': 'En camino',
          'DELIVERED': 'Entregado',
          'CANCELED': 'Cancelado',
        },
      },
    };
const Set<String> orderStatusTerminalValues = <String>{'DELIVERED', 'CANCELED'};
const Set<String> orderStatusCourierTrackingValues = <String>{
  'ASSIGNED',
  'PICKED_UP',
};

String? normalizeCanonicalOrderStatus(String? rawValue) {
  final raw = rawValue?.trim();
  if (raw == null || raw.isEmpty) return null;
  final normalized = raw.toUpperCase().replaceAll(RegExp(r'[\s-]+'), '_');
  if (orderStatusValues.contains(normalized)) return normalized;
  return orderStatusAliases[normalized];
}

List<String> orderStatusVisualTimeline({required String fulfillmentType}) {
  final timeline = orderStatusVisualTimelines[fulfillmentType.toUpperCase()];
  return timeline ?? orderStatusVisualTimelines['DELIVERY']!;
}

String orderStatusContractLabel({
  required String status,
  required String audience,
  String fulfillmentType = 'DELIVERY',
}) {
  final canonical = normalizeCanonicalOrderStatus(status) ?? 'PLACED';
  return orderStatusLabels[audience]?[fulfillmentType
          .toUpperCase()]?[canonical] ??
      orderStatusLabels['customer']!['DELIVERY']!['PLACED']!;
}

// Keep a stable prefix so generated files are easy to identify in diffs.
const String orderStatusContractGeneratedFor = 'courier_app';
