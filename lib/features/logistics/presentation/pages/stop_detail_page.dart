import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/location/external_map_launcher.dart';
import '../../../../core/ui/app_tokens.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/logistics_models.dart';
import '../viewmodels/logistics_route_viewmodel.dart';
import '../widgets/logistics_ui.dart';
import '../widgets/logistics_widgets.dart';

/// One stop: where to go and, for each guide, delivered or not.
class StopDetailPage extends ConsumerWidget {
  const StopDetailPage({super.key, required this.stopId});

  final int stopId;

  Future<void> _openMaps(
    BuildContext context,
    WidgetRef ref,
    RouteStop stop,
  ) async {
    try {
      final opened = stop.hasCoordinates
          ? await ref
                .read(externalMapLauncherProvider)
                .openDirections(
                  destinationLatitude: stop.latitude!,
                  destinationLongitude: stop.longitude!,
                )
          : await ref
                .read(externalMapSearchLauncherProvider)
                .openSearch(query: stop.searchQuery);
      if (!opened && context.mounted) {
        AppToast.show(
          context,
          message: 'No pudimos abrir Google Maps.',
          type: AppToastType.error,
        );
      }
    } catch (_) {
      if (context.mounted) {
        AppToast.show(
          context,
          message: 'Esta parada no tiene dirección para buscar.',
          type: AppToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(logisticsRouteViewModelProvider).asData?.value;
    final route = state?.route;
    RouteStop? stop;
    for (final candidate in route?.stops ?? const <RouteStop>[]) {
      if (candidate.id == stopId) stop = candidate;
    }
    if (state == null || route == null || stop == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final current = stop;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('Parada ${current.sequence}')),
      body: ListView(
        padding: AppInsets.listPage,
        children: [
          Text(
            current.addressText ?? 'Sin dirección',
            style: theme.textTheme.titleMedium,
          ),
          if (current.locality != null)
            Text(current.locality!, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${current.shipments.length} ${current.shipments.length == 1 ? 'guía' : 'guías'} · '
            '${current.amountToCollect > 0 ? 'cobrar ${formatGs(current.shipments.where((shipment) => shipment.status.isPending).fold(0, (sum, shipment) => sum + shipment.amountStillOwed))} pendiente de ${formatGs(current.amountToCollect)}' : 'nada para cobrar'}',
            key: const ValueKey('stop_summary'),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            key: const ValueKey('open_maps_button'),
            style: fieldButtonStyle,
            icon: const Icon(Icons.navigation_outlined),
            label: Text(
              current.hasCoordinates
                  ? 'Ir con Google Maps'
                  : 'Buscar en Google Maps',
            ),
            onPressed: () => _openMaps(context, ref, current),
          ),
          if (!current.hasCoordinates)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                current.plusCode != null
                    ? 'Se busca por plus code ${current.plusCode}.'
                    : 'Sin coordenadas: se busca la dirección escrita.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          for (final shipment in current.shipments) ...[
            _ShipmentCard(
              shipment: shipment,
              routeStatus: route.status,
              state: state,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}

class _ShipmentCard extends ConsumerWidget {
  const _ShipmentCard({
    required this.shipment,
    required this.routeStatus,
    required this.state,
  });

  final LogisticsShipment shipment;
  final RouteStatus routeStatus;
  final RouteState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final viewModel = ref.read(logisticsRouteViewModelProvider.notifier);
    final canAct =
        routeStatus == RouteStatus.inProgress && shipment.status.isAttemptable;
    final lastAttempt = shipment.lastAttempt;
    final activeCollections = shipment.collections
        .where((collection) => !collection.voided && collection.id > 0)
        .toList();

    return Card(
      key: ValueKey('shipment_card_${shipment.id}'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Guía ${shipment.trackingNumber}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                ShipmentStatusPill(shipment: shipment),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              [
                shipment.recipientName ?? 'Sin nombre',
                if (shipment.senderName != null) shipment.senderName!,
                '${shipment.packages} ${shipment.packages == 1 ? 'bulto' : 'bultos'}',
              ].join(' · '),
            ),
            if (shipment.notes != null) Text(shipment.notes!),
            const SizedBox(height: AppSpacing.sm),
            Text(
              shipment.amountToCollect > 0
                  ? 'A cobrar ${formatGs(shipment.amountToCollect)} · cobrado ${formatGs(shipment.collectedAmount)}'
                  : 'Nada para cobrar',
              style: theme.textTheme.labelLarge,
            ),
            if (lastAttempt != null && !lastAttempt.delivered)
              Text(
                'Último intento: ${state.reasonLabel(lastAttempt.reason)}'
                '${lastAttempt.note == null ? '' : ' · ${lastAttempt.note}'}',
                style: theme.textTheme.bodySmall,
              ),
            if (shipment.recipientPhone != null)
              TextButton.icon(
                icon: const Icon(Icons.call_outlined),
                label: Text(shipment.recipientPhone!),
                onPressed: () => launchUrl(
                  Uri(scheme: 'tel', path: shipment.recipientPhone),
                ),
              ),
            if (canAct) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: ValueKey('fail_button_${shipment.id}'),
                      style: fieldOutlinedStyle,
                      onPressed: () async {
                        final input = await showFailureDialog(
                          context,
                          shipment,
                          state.reasons,
                        );
                        if (input == null) return;
                        await viewModel.fail(
                          shipment,
                          reason: input.reason,
                          note: input.note,
                        );
                      },
                      child: const Text('No se pudo entregar'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      key: ValueKey('deliver_button_${shipment.id}'),
                      style: fieldButtonStyle,
                      onPressed: () async {
                        final input = await showDeliveryDialog(
                          context,
                          shipment,
                        );
                        if (input == null) return;
                        await viewModel.deliver(
                          shipment,
                          collectedAmount: input.amount,
                          note: input.note,
                        );
                      },
                      child: const Text('Entregar'),
                    ),
                  ),
                ],
              ),
            ],
            if (routeStatus == RouteStatus.inProgress)
              for (final collection in activeCollections)
                TextButton.icon(
                  icon: const Icon(Icons.undo_outlined),
                  label: Text('Anular cobro de ${formatGs(collection.amount)}'),
                  onPressed: () async {
                    final reason = await showVoidCollectionDialog(
                      context,
                      collection,
                    );
                    if (reason == null) return;
                    await viewModel.voidCollection(
                      shipment,
                      collection,
                      reason,
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }
}
