import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/logistics_models.dart';
import '../viewmodels/logistics_route_viewmodel.dart';
import '../widgets/logistics_ui.dart';
import '../widgets/logistics_widgets.dart';
import '../widgets/pending_sync_sheet.dart';
import 'receipt_page.dart';
import 'route_close_page.dart';
import 'stop_detail_page.dart';

enum _StopFilter {
  pending('Pendientes'),
  done('Hechas'),
  all('Todas');

  const _StopFilter(this.label);

  final String label;
}

/// Delivered guides whose cash does not match what had to be collected.
List<LogisticsShipment> collectionDifferences(LogisticsRoute route) => route
    .shipments
    .where(
      (shipment) =>
          shipment.status == ShipmentStatus.delivered &&
          shipment.collectedAmount != shipment.amountToCollect,
    )
    .toList(growable: false);

RouteStop? nextPendingStop(LogisticsRoute route) {
  for (final stop in route.stops) {
    if (stop.shipments.any((shipment) => shipment.status.isAttemptable)) {
      return stop;
    }
  }
  return null;
}

/// "Recorrido" tab: the courier's carrier route (Fixy sheets).
class RouteSection extends ConsumerStatefulWidget {
  const RouteSection({super.key});

  @override
  ConsumerState<RouteSection> createState() => _RouteSectionState();
}

class _RouteSectionState extends ConsumerState<RouteSection> {
  _StopFilter _filter = _StopFilter.pending;
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(logisticsRouteViewModelProvider, (previous, next) {
      final value = next.asData?.value;
      if (value == null) return;
      final message = value.errorMessage ?? value.noticeMessage;
      if (message == null) return;
      AppToast.show(
        context,
        message: message,
        type: value.errorMessage != null
            ? AppToastType.error
            : AppToastType.success,
      );
      ref.read(logisticsRouteViewModelProvider.notifier).clearMessages();
    });

    final async = ref.watch(logisticsRouteViewModelProvider);
    final viewModel = ref.read(logisticsRouteViewModelProvider.notifier);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _Message(
        icon: Icons.cloud_off_outlined,
        title: 'No se pudo cargar tu recorrido',
        detail: error.toString(),
        actionLabel: 'Reintentar',
        onAction: () => ref.invalidate(logisticsRouteViewModelProvider),
      ),
      data: (state) {
        if (state.disabled) {
          return const _Message(
            icon: Icons.local_shipping_outlined,
            title: 'Recorridos no habilitados',
            detail: 'Tu empresa todavía no activó los recorridos de logística.',
          );
        }
        final route = state.route;
        if (route == null) {
          return RefreshIndicator(
            onRefresh: viewModel.refresh,
            child: ListView(
              padding: AppInsets.listPage,
              children: const [
                SizedBox(height: 80),
                _Message(
                  icon: Icons.inventory_2_outlined,
                  title: 'No tenés recorridos asignados',
                  detail:
                      'Cuando te asignen una planilla vas a recibir un aviso.',
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: viewModel.refresh,
          child: _RouteBody(
            state: state,
            route: route,
            filter: _filter,
            search: _search,
            onFilter: (filter) => setState(() => _filter = filter),
            onSearchChanged: () => setState(() {}),
          ),
        );
      },
    );
  }
}

class _RouteBody extends ConsumerWidget {
  const _RouteBody({
    required this.state,
    required this.route,
    required this.filter,
    required this.search,
    required this.onFilter,
    required this.onSearchChanged,
  });

  final RouteState state;
  final LogisticsRoute route;
  final _StopFilter filter;
  final TextEditingController search;
  final ValueChanged<_StopFilter> onFilter;
  final VoidCallback onSearchChanged;

  bool _matches(RouteStop stop) {
    final query = search.text.trim().toLowerCase();
    final byFilter = switch (filter) {
      _StopFilter.pending => stop.isPending,
      _StopFilter.done => !stop.isPending,
      _StopFilter.all => true,
    };
    if (!byFilter) return false;
    if (query.isEmpty) return true;
    return stop.shipments.any(
      (shipment) =>
          shipment.trackingNumber.toLowerCase().contains(query) ||
          (shipment.recipientName ?? '').toLowerCase().contains(query),
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  /// The one thing the courier should do now.
  Widget _primaryAction(BuildContext context) {
    if (route.status == RouteStatus.assigned) {
      return ActionRequiredCard(
        key: const ValueKey('receipt_banner'),
        tone: LogisticsTone.info,
        icon: Icons.inventory_2_outlined,
        title: 'Confirmá que tenés los paquetes antes de salir.',
        detail:
            '${route.shipments.length} guías · ${route.packagesCount} bultos de ${route.carrierName}.',
        actionLabel: 'Recibir paquetes',
        onAction: () => _push(context, const ReceiptPage()),
      );
    }
    if (state.pending.isNotEmpty) {
      final count = state.pending.length;
      return ActionRequiredCard(
        key: const ValueKey('pending_sync_banner'),
        tone: LogisticsTone.sync,
        title:
            'Tenés $count ${count == 1 ? 'entrega guardada' : 'entregas guardadas'} sin enviar.',
        detail: state.syncFailing
            ? 'Sin conexión ahora. Guardado en el dispositivo · Se enviará automáticamente. Podés seguir trabajando.'
            : 'Guardado en el dispositivo · Se enviará automáticamente.',
        actionLabel: 'Ver y reintentar',
        onAction: () => showPendingSyncSheet(context),
      );
    }
    if (route.status == RouteStatus.inProgress) {
      final next = nextPendingStop(route);
      if (next != null) {
        final pendingHere = next.shipments
            .where((shipment) => shipment.status.isAttemptable)
            .toList();
        final toCollect = pendingHere.fold(
          0,
          (sum, shipment) => sum + shipment.amountStillOwed,
        );
        return ActionRequiredCard(
          key: const ValueKey('next_stop_card'),
          tone: LogisticsTone.progress,
          icon: Icons.place_outlined,
          title:
              'Próxima parada ${next.sequence}: ${next.addressText ?? 'sin dirección'}',
          detail:
              '${pendingHere.length} ${pendingHere.length == 1 ? 'guía' : 'guías'}'
              '${toCollect > 0 ? ' · cobrar ${formatGs(toCollect)}' : ' · nada para cobrar'}',
          actionLabel: 'Ir a la parada',
          onAction: () => _push(context, StopDetailPage(stopId: next.id)),
        );
      }
      return ActionRequiredCard(
        key: const ValueKey('close_route_card'),
        tone: LogisticsTone.success,
        title: 'Terminaste las paradas.',
        detail:
            'Cerrá el recorrido: vas a entregar ${formatGs(route.collectedAmount)} en efectivo.',
        actionLabel: 'Cerrar y rendir',
        onAction: () => _push(context, const RouteClosePage()),
      );
    }
    return ActionRequiredCard(
      tone: LogisticsTone.closed,
      title: 'Recorrido cerrado.',
      detail:
          'Entregá ${formatGs(route.collectedAmount)} en efectivo y devolvé ${route.failedCount} ${route.failedCount == 1 ? 'paquete' : 'paquetes'} a ${route.carrierName}.',
      actionLabel: 'Ver rendición',
      onAction: () => _push(context, const RouteClosePage()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final stops = route.stops.where(_matches).toList();
    final done = route.shipments.length - route.pendingCount;
    final differences = collectionDifferences(route);
    final difference = route.collectedAmount - route.deliveredExpectedAmount;

    // Everything above the stops: action, summary, search and filters.
    final header = <Widget>[
      _primaryAction(context),
      if (differences.isNotEmpty && route.status != RouteStatus.closed) ...[
        const SizedBox(height: AppSpacing.sm),
        ActionRequiredCard(
          key: const ValueKey('difference_card'),
          tone: differenceTone(difference),
          title:
              '${describeMoneyDifference(difference)}: ${differences.length} ${differences.length == 1 ? 'guía cobrada' : 'guías cobradas'} por otro monto.',
          detail:
              'Cobraste ${formatGs(route.collectedAmount)} de ${formatGs(route.deliveredExpectedAmount)} a cobrar por lo entregado.',
          actionLabel: 'Revisar',
          onAction: () => _push(context, const RouteClosePage()),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${route.carrierName} · planilla ${route.sheetNumber}',
                style: theme.textTheme.titleMedium,
              ),
              Text(
                '${formatBusinessDate(route.businessDate)} · ${route.status.label} · '
                '${route.stops.length} paradas · ${route.packagesCount} bultos',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              StageStepper(
                stages: [
                  Stage(
                    'Recibir paquetes',
                    route.status == RouteStatus.assigned
                        ? StageState.current
                        : StageState.done,
                  ),
                  Stage('Entregar y cobrar', switch (route.status) {
                    RouteStatus.assigned => StageState.blocked,
                    RouteStatus.inProgress =>
                      route.pendingCount > 0
                          ? StageState.current
                          : StageState.done,
                    RouteStatus.closed => StageState.done,
                  }, hint: '$done/${route.shipments.length}'),
                  Stage('Cerrar y rendir', switch (route.status) {
                    RouteStatus.closed => StageState.done,
                    RouteStatus.inProgress =>
                      route.pendingCount == 0
                          ? StageState.current
                          : StageState.pending,
                    RouteStatus.assigned => StageState.blocked,
                  }),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              RouteProgress(done: done, total: route.shipments.length),
              const SizedBox(height: AppSpacing.md),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 2.1,
                children: [
                  MetricTile(
                    label: 'Pendientes',
                    value: '${route.pendingCount}',
                    tone: LogisticsTone.info,
                    icon: Icons.local_shipping_outlined,
                    hint: route.failedCount > 0
                        ? 'Incluye ${route.failedCount} para reintentar'
                        : null,
                    onTap: () => onFilter(_StopFilter.pending),
                  ),
                  MetricTile(
                    label: 'Entregadas',
                    value: '${route.deliveredCount}',
                    tone: LogisticsTone.success,
                    icon: Icons.check_circle_outline,
                    onTap: () => onFilter(_StopFilter.done),
                  ),
                  MetricTile(
                    label: 'No entregadas',
                    value: '${route.failedCount}',
                    tone: LogisticsTone.neutral,
                    hint: 'Se pueden reintentar',
                    icon: Icons.error_outline,
                    onTap: () => onFilter(_StopFilter.done),
                  ),
                  MetricTile(
                    label: 'Cobrado',
                    value: formatGs(route.collectedAmount),
                    tone: differences.isEmpty
                        ? LogisticsTone.neutral
                        : differenceTone(difference),
                    icon: Icons.payments_outlined,
                    hint:
                        'de ${formatGs(route.deliveredExpectedAmount)} a cobrar por lo entregado',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: search,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Buscar por guía o destinatario',
        ),
        onChanged: (_) => onSearchChanged(),
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        children: [
          for (final option in _StopFilter.values)
            ChoiceChip(
              label: Text(option.label),
              selected: option == filter,
              onSelected: (_) => onFilter(option),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      if (stops.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: Center(
            child: Text(
              filter == _StopFilter.pending && route.pendingCount == 0
                  ? 'No quedan paradas pendientes.'
                  : 'No hay paradas con este filtro.',
            ),
          ),
        ),
    ];
    final footer = <Widget>[
      if (route.status == RouteStatus.inProgress) ...[
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          key: const ValueKey('open_close_route_button'),
          style: fieldOutlinedStyle,
          icon: const Icon(Icons.assignment_turned_in_outlined),
          label: const Text('Terminar el día y cerrar recorrido'),
          onPressed: () => _push(context, const RouteClosePage()),
        ),
      ],
    ];

    // A sheet can have more than a hundred stops: build only the ones that
    // scroll into view instead of paging, which is awkward with one hand on
    // the street; the search finds any guide.
    return ListView.builder(
      key: const ValueKey('route_section_list'),
      padding: AppInsets.listPage,
      itemCount: header.length + stops.length + footer.length,
      itemBuilder: (context, index) {
        if (index < header.length) return header[index];
        final stopIndex = index - header.length;
        if (stopIndex < stops.length) {
          final stop = stops[stopIndex];
          return Padding(
            key: ValueKey('stop_item_${stop.id}'),
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _StopCard(stop: stop),
          );
        }
        return footer[stopIndex - stops.length];
      },
    );
  }
}

class _StopCard extends StatelessWidget {
  const _StopCard({required this.stop});

  final RouteStop stop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = stop.shipments
        .map((shipment) => shipment.recipientName ?? shipment.trackingNumber)
        .toSet()
        .join(', ');
    return Card(
      key: ValueKey('stop_card_${stop.id}'),
      margin: EdgeInsets.zero,
      child: ListTile(
        minVerticalPadding: AppSpacing.md,
        leading: CircleAvatar(child: Text('${stop.sequence}')),
        title: Text(
          stop.addressText ?? 'Sin dirección',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${stop.shipments.length} ${stop.shipments.length == 1 ? 'guía' : 'guías'} · $names',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final shipment in stop.shipments)
                  ShipmentStatusPill(shipment: shipment),
              ],
            ),
          ],
        ),
        trailing: Text(
          formatGs(stop.amountToCollect),
          style: theme.textTheme.labelLarge,
        ),
        isThreeLine: true,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StopDetailPage(stopId: stop.id),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.detail,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(detail, textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                style: fieldButtonStyle,
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
