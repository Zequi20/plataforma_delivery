import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/business_datetime.dart';
import '../viewmodels/logistics_route_viewmodel.dart';
import 'logistics_ui.dart';
import 'logistics_widgets.dart';

/// Attempts saved on the phone that have not reached the server, with a manual
/// retry. They are also resent on their own every few seconds.
Future<void> showPendingSyncSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const PendingSyncSheet(),
  );
}

class PendingSyncSheet extends ConsumerWidget {
  const PendingSyncSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(logisticsRouteViewModelProvider).asData?.value;
    final pending = state?.pending ?? const [];
    final route = state?.route;
    final theme = Theme.of(context);
    final (background, foreground) = toneColors(
      context,
      state?.syncFailing ?? false ? LogisticsTone.sync : LogisticsTone.info,
    );
    final time = DateFormat('HH:mm');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Envíos pendientes', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Icon(
                      state?.syncFailing ?? false
                          ? Icons.cloud_off_outlined
                          : Icons.cloud_upload_outlined,
                      color: foreground,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        pending.isEmpty
                            ? 'Todo enviado. No hay operaciones pendientes.'
                            : '${state?.syncFailing ?? false ? 'Sin conexión ahora. ' : ''}'
                                  'Guardado en el dispositivo · Se enviará automáticamente. '
                                  'Podés seguir registrando entregas.',
                        style: TextStyle(color: foreground),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final attempt in pending)
                    Builder(
                      builder: (context) {
                        final shipment = route?.shipmentById(
                          attempt.shipmentId,
                        );
                        final request = attempt.request;
                        final amount = request.collectionAmount;
                        final result = request.delivered
                            ? 'Entregada${amount != null ? ' · cobro ${formatGs(amount)}' : ''}'
                            : 'No entregada · ${state?.reasonLabel(request.reason) ?? ''}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.cloud_upload_outlined),
                          title: Text(
                            'Guía ${shipment?.trackingNumber ?? attempt.shipmentId}',
                          ),
                          subtitle: Text(
                            '$result · ${time.format(toBusinessTime(request.occurredAt))}'
                            '${attempt.lastError == null ? '' : '\nÚltimo intento: ${attempt.lastError}'}',
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            if (pending.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                key: const ValueKey('retry_pending_button'),
                style: fieldButtonStyle,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar ahora'),
                onPressed: () => ref
                    .read(logisticsRouteViewModelProvider.notifier)
                    .retryPending(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
