import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../domain/entities/logistics_models.dart';
import '../viewmodels/logistics_route_viewmodel.dart';
import '../widgets/logistics_widgets.dart';

/// End of the day: what goes back to the carrier and how much cash to hand
/// over. Closing freezes the settlement.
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(logisticsRouteViewModelProvider).asData?.value;
    final route = state?.route;
    final settlement = state?.settlement;
    final theme = Theme.of(context);
    final closed = route?.status == RouteStatus.closed;

    return Scaffold(
      appBar: AppBar(title: Text(closed ? 'Rendición' : 'Cerrar recorrido')),
      body: route == null || settlement == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: AppInsets.listPage,
              children: [
                if (state!.pending.isNotEmpty) ...[
                  LogisticsBanner(
                    icon: Icons.cloud_upload_outlined,
                    isWarning: true,
                    message:
                        'Hay ${state.pending.length} entregas sin enviar. Conseguí señal antes de cerrar.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Wrap(
                      spacing: AppSpacing.xl,
                      runSpacing: AppSpacing.md,
                      children: [
                        LogisticsMetric(
                          label: 'Efectivo a rendir',
                          value: formatGs(settlement.collectedAmount),
                        ),
                        LogisticsMetric(
                          label: 'Esperado por entregas',
                          value: formatGs(settlement.expectedAmount),
                        ),
                        LogisticsMetric(
                          label: 'Diferencia',
                          value: formatGs(settlement.differenceAmount),
                        ),
                        LogisticsMetric(
                          label: 'Entregadas',
                          value: '${settlement.deliveredCount}',
                        ),
                        LogisticsMetric(
                          label: 'A devolver',
                          value: '${settlement.returnPendingCount}',
                        ),
                        LogisticsMetric(
                          label: 'Faltantes',
                          value: '${settlement.missingCount}',
                        ),
                      ],
                    ),
                  ),
                ),
                if (settlement.differenceAmount != 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'El efectivo no coincide con lo entregado. Revisá cobros parciales o pendientes antes de cerrar.',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(
                  closed ? 'Paquetes a devolver' : 'Volverían a la empresa',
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
                        if (line.reason != null) state.reasonLabel(line.reason),
                        if (line.reason == null) 'sin intento',
                      ].join(' · '),
                    ),
                  ),
                if (settlement.missing.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Faltantes', style: theme.textTheme.titleSmall),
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
      bottomNavigationBar: route == null || closed
          ? null
          : SafeArea(
              child: Padding(
                padding: AppInsets.bottomBarSafeArea,
                child: FilledButton(
                  key: const ValueKey('close_route_button'),
                  onPressed:
                      state!.isBusy ||
                          state.pending.isNotEmpty ||
                          route.status != RouteStatus.inProgress
                      ? null
                      : () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('¿Cerrar el recorrido?'),
                              content: Text(
                                'Lo no entregado (${settlement?.returnPendingCount ?? 0}) pasa a devolver '
                                'y la rendición queda fija. No se puede deshacer.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(false),
                                  child: const Text('Cancelar'),
                                ),
                                FilledButton(
                                  key: const ValueKey('close_route_confirm'),
                                  onPressed: () =>
                                      Navigator.of(context).pop(true),
                                  child: const Text('Cerrar'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;
                          await ref
                              .read(logisticsRouteViewModelProvider.notifier)
                              .closeRoute();
                        },
                  child: const Text('Cerrar recorrido'),
                ),
              ),
            ),
    );
  }
}
