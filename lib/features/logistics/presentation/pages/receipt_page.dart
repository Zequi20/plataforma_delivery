import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../domain/entities/logistics_models.dart';
import '../viewmodels/logistics_route_viewmodel.dart';

/// The courier checks the packages handed over by the carrier. Whatever is
/// not checked is reported as missing.
class ReceiptPage extends ConsumerStatefulWidget {
  const ReceiptPage({super.key});

  @override
  ConsumerState<ReceiptPage> createState() => _ReceiptPageState();
}

class _ReceiptPageState extends ConsumerState<ReceiptPage> {
  Set<int>? _missing;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(logisticsRouteViewModelProvider).asData?.value;
    final route = state?.route;
    if (route == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final missing = _missing ??= <int>{};
    final shipments = route.shipments.toList();
    final bySender = <String, List<LogisticsShipment>>{};
    for (final shipment in shipments) {
      bySender
          .putIfAbsent(shipment.senderName ?? 'Sin remitente', () => [])
          .add(shipment);
    }
    final received = shipments.length - missing.length;
    final receivedPackages = shipments
        .where((shipment) => !missing.contains(shipment.id))
        .fold(0, (sum, shipment) => sum + shipment.packages);

    return Scaffold(
      appBar: AppBar(title: const Text('Recibir paquetes')),
      body: ListView(
        padding: AppInsets.listPage,
        children: [
          Text(
            'Destildá las guías que no te entregaron. Las demás quedan recibidas.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              TextButton(
                onPressed: () => setState(missing.clear),
                child: const Text('Marcar todas como recibidas'),
              ),
            ],
          ),
          for (final entry in bySender.entries) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                '${entry.key} · ${entry.value.length} guías',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            for (final shipment in entry.value)
              CheckboxListTile(
                key: ValueKey('receipt_${shipment.id}'),
                value: !missing.contains(shipment.id),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    missing.remove(shipment.id);
                  } else {
                    missing.add(shipment.id);
                  }
                }),
                title: Text('Guía ${shipment.trackingNumber}'),
                subtitle: Text(
                  '${shipment.packages} ${shipment.packages == 1 ? 'bulto' : 'bultos'}'
                  '${shipment.recipientName == null ? '' : ' · ${shipment.recipientName}'}',
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: AppInsets.bottomBarSafeArea,
          child: FilledButton(
            key: const ValueKey('confirm_receipt_button'),
            onPressed: state!.isBusy
                ? null
                : () async {
                    if (missing.isNotEmpty) {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Guías no recibidas'),
                          content: Text(
                            '${missing.length} ${missing.length == 1 ? 'guía queda' : 'guías quedan'} como no ${missing.length == 1 ? 'recibida' : 'recibidas'} y no se ${missing.length == 1 ? 'podrá' : 'podrán'} entregar.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(false),
                              child: const Text('Revisar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(true),
                              child: const Text('Confirmar'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                    }
                    await ref
                        .read(logisticsRouteViewModelProvider.notifier)
                        .confirmReceipt(missing.toList());
                    final latest = ref
                        .read(logisticsRouteViewModelProvider)
                        .asData
                        ?.value
                        .route;
                    if (context.mounted &&
                        latest?.status != RouteStatus.assigned) {
                      Navigator.of(context).pop();
                    }
                  },
            child: Text('Recibí $received guías ($receivedPackages bultos)'),
          ),
        ),
      ),
    );
  }
}
