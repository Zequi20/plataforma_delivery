import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../domain/entities/logistics_models.dart';
import '../viewmodels/logistics_route_viewmodel.dart';
import '../widgets/logistics_ui.dart';
import '../widgets/logistics_widgets.dart';
import 'route_section.dart';
import 'stop_detail_page.dart';

/// End of the day: how much cash to hand over, what goes back to the carrier
/// and which guides explain any difference. Closing freezes the settlement.
class RouteClosePage extends ConsumerStatefulWidget {
  const RouteClosePage({super.key});

  @override
  ConsumerState<RouteClosePage> createState() => _RouteClosePageState();
}

class _RouteClosePageState extends ConsumerState<RouteClosePage> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref
          .read(logisticsRouteViewModelProvider.notifier)
          .loadSettlementPreview(),
    );
  }

  /// Why the route cannot be closed now, or null.
  String? _blockedReason(RouteState state, LogisticsRoute route) {
    final pending = state.pending.length;
    if (pending > 0) {
      return 'No podés cerrar porque hay $pending ${pending == 1 ? 'operación' : 'operaciones'} sin sincronizar.';
    }
    if (route.status == RouteStatus.assigned) {
      return 'Primero confirmá la recepción de los paquetes.';
    }
    if (state.isBusy) return 'Esperá a que termine la operación en curso.';
    return null;
  }

  Future<void> _confirmClose(
    RouteSettlement settlement,
    LogisticsRoute route,
  ) async {
    final pendingGuides = route.pendingCount;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.lock_outline),
        title: const Text('¿Cerrar el recorrido?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '• Entregás ${formatGs(settlement.collectedAmount)} en efectivo.',
            ),
            if (settlement.differenceAmount != 0)
              Text(
                '• ${describeMoneyDifference(settlement.differenceAmount)} respecto de lo que corresponde por lo entregado.',
              ),
            Text(
              pendingGuides > 0
                  ? '• $pendingGuides ${pendingGuides == 1 ? 'guía sin resultado pasa' : 'guías sin resultado pasan'} a devolver.'
                  : '• Todas las guías tienen resultado.',
            ),
            // The preview already counts unattempted guides as returns.
            Text(
              '• Devolvés ${settlement.returnPendingCount} ${settlement.returnPendingCount == 1 ? 'guía' : 'guías'} a ${route.carrierName}.',
            ),
            const Text(
              '• La rendición final queda guardada y no se puede deshacer.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('close_route_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cerrar y rendir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(logisticsRouteViewModelProvider.notifier).closeRoute();
  }

  RouteStop? _stopOf(LogisticsRoute route, int shipmentId) {
    for (final stop in route.stops) {
      if (stop.shipments.any((shipment) => shipment.id == shipmentId)) {
        return stop;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(logisticsRouteViewModelProvider).asData?.value;
    final route = state?.route;
    final settlement = state?.settlement;
    final theme = Theme.of(context);
    final closed = route?.status == RouteStatus.closed;

    if (state == null || route == null || settlement == null) {
      return Scaffold(
        appBar: AppBar(title: Text(closed ? 'Rendición' : 'Cerrar recorrido')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final differences = collectionDifferences(route);
    final differenceToneValue = differenceTone(settlement.differenceAmount);
    final blocked = closed ? null : _blockedReason(state, route);

    return Scaffold(
      appBar: AppBar(title: Text(closed ? 'Rendición' : 'Cerrar recorrido')),
      body: ListView(
        padding: AppInsets.listPage,
        children: [
          ActionRequiredCard(
            tone: closed
                ? LogisticsTone.closed
                : settlement.differenceAmount == 0
                ? LogisticsTone.success
                : differenceToneValue,
            title: closed
                ? 'Recorrido cerrado: entregá ${formatGs(settlement.collectedAmount)} en efectivo.'
                : settlement.differenceAmount == 0
                ? 'Lo cobrado coincide con lo que corresponde por lo entregado.'
                : '${describeMoneyDifference(settlement.differenceAmount)} respecto de lo entregado.',
            detail: settlement.differenceAmount == 0
                ? null
                : 'Revisá las guías de abajo: se cobraron por otro monto.',
          ),
          const SizedBox(height: AppSpacing.md),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.9,
            children: [
              MetricTile(
                label: 'Efectivo a entregar',
                value: formatGs(settlement.collectedAmount),
                tone: LogisticsTone.neutral,
                icon: Icons.payments_outlined,
              ),
              MetricTile(
                label: 'A cobrar por lo entregado',
                value: formatGs(settlement.expectedAmount),
                tone: LogisticsTone.neutral,
                icon: Icons.receipt_long_outlined,
              ),
              MetricTile(
                label: 'Diferencia de cobro',
                value: describeMoneyDifference(settlement.differenceAmount),
                tone: differenceToneValue,
                icon: toneIcon(differenceToneValue),
              ),
              MetricTile(
                label: 'Entregadas',
                value: '${settlement.deliveredCount}',
                tone: LogisticsTone.success,
                icon: Icons.check_circle_outline,
              ),
              MetricTile(
                label: 'Para devolver',
                value: '${settlement.returnPendingCount}',
                tone: LogisticsTone.neutral,
                icon: Icons.keyboard_return,
              ),
              MetricTile(
                label: 'No recibidas',
                value: '${settlement.missingCount}',
                tone: settlement.missingCount > 0
                    ? LogisticsTone.warning
                    : LogisticsTone.neutral,
                icon: Icons.report_outlined,
              ),
            ],
          ),
          if (differences.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Guías cobradas por otro monto',
              style: theme.textTheme.titleSmall,
            ),
            for (final shipment in differences)
              ListTile(
                key: ValueKey('difference_${shipment.id}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  toneIcon(
                    differenceTone(
                      shipment.collectedAmount - shipment.amountToCollect,
                    ),
                  ),
                ),
                title: Text('Guía ${shipment.trackingNumber}'),
                subtitle: Text(
                  'Cobrado ${formatGs(shipment.collectedAmount)} de ${formatGs(shipment.amountToCollect)}',
                ),
                trailing: closed ? null : const Icon(Icons.chevron_right),
                onTap: closed
                    ? null
                    : () {
                        final stop = _stopOf(route, shipment.id);
                        if (stop == null) return;
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => StopDetailPage(stopId: stop.id),
                          ),
                        );
                      },
              ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            closed
                ? 'Vuelven a ${route.carrierName}'
                : 'Si cerrás ahora, vuelven a ${route.carrierName}',
            style: theme.textTheme.titleSmall,
          ),
          if (settlement.toReturn.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text('Nada para devolver.'),
            ),
          for (final line in settlement.toReturn)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.keyboard_return),
              title: Text('Guía ${line.trackingNumber}'),
              subtitle: Text(
                [
                  if (line.senderName != null) line.senderName!,
                  '${line.packages} bultos',
                  line.reason != null
                      ? state.reasonLabel(line.reason)
                      : 'sin intento',
                ].join(' · '),
              ),
            ),
          if (settlement.missing.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'No recibidas (no te las entregaron)',
              style: theme.textTheme.titleSmall,
            ),
            for (final line in settlement.missing)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.report_outlined),
                title: Text('Guía ${line.trackingNumber}'),
                subtitle: Text(line.senderName ?? ''),
              ),
          ],
        ],
      ),
      bottomNavigationBar: closed
          ? null
          : SafeArea(
              child: Padding(
                padding: AppInsets.bottomBarSafeArea,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: const ValueKey('close_route_button'),
                      style: fieldButtonStyle,
                      onPressed: blocked != null
                          ? null
                          : () => _confirmClose(settlement, route),
                      child: const Text('Cerrar recorrido'),
                    ),
                    if (blocked != null) BlockedReason(blocked),
                  ],
                ),
              ),
            ),
    );
  }
}
