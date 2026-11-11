import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../domain/entities/logistics_models.dart';
import '../viewmodels/logistics_route_viewmodel.dart';
import '../widgets/logistics_widgets.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final viewModel = ref.read(logisticsRouteViewModelProvider.notifier);
    final stops = route.stops.where(_matches).toList();

    return ListView(
      key: const ValueKey('route_section_list'),
      padding: AppInsets.listPage,
      children: [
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
                  '${route.businessDate} · ${route.status.label} · '
                  '${route.stops.length} paradas · ${route.packagesCount} bultos',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xl,
                  runSpacing: AppSpacing.md,
                  children: [
                    LogisticsMetric(
                      label: 'Pendientes',
                      value: '${route.pendingCount}',
                    ),
                    LogisticsMetric(
                      label: 'Entregadas',
                      value: '${route.deliveredCount}',
                    ),
                    LogisticsMetric(
                      label: 'No entregadas',
                      value: '${route.failedCount}',
                    ),
                    LogisticsMetric(
                      label: 'Cobrado / a rendir',
                      value:
                          '${formatGs(route.collectedAmount)} / ${formatGs(route.deliveredExpectedAmount)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.pending.isNotEmpty) ...[
          LogisticsBanner(
            key: const ValueKey('pending_sync_banner'),
            icon: Icons.cloud_upload_outlined,
            isWarning: true,
            message:
                '${state.pending.length} ${state.pending.length == 1 ? 'entrega' : 'entregas'} sin enviar. '
                'Se envían solas al recuperar señal.',
            actionLabel: 'Reintentar',
            onAction: viewModel.retryPending,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (route.status == RouteStatus.assigned) ...[
          LogisticsBanner(
            key: const ValueKey('receipt_banner'),
            icon: Icons.inventory_outlined,
            message:
                'Antes de salir, confirmá los ${route.shipments.length} paquetes que recibiste.',
            actionLabel: 'Confirmar',
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ReceiptPage()),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (route.status == RouteStatus.closed) ...[
          LogisticsBanner(
            icon: Icons.lock_outline,
            message: 'Recorrido cerrado. Revisá la rendición.',
            actionLabel: 'Ver',
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RouteClosePage()),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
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
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(child: Text('No hay paradas con este filtro.')),
          )
        else
          for (final stop in stops) ...[
            _StopCard(route: route, stop: stop),
            const SizedBox(height: AppSpacing.sm),
          ],
        if (route.status == RouteStatus.inProgress) ...[
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            key: const ValueKey('open_close_route_button'),
            icon: const Icon(Icons.assignment_turned_in_outlined),
            label: const Text('Terminar el día y cerrar recorrido'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RouteClosePage()),
            ),
          ),
        ],
      ],
    );
  }
}

class _StopCard extends StatelessWidget {
  const _StopCard({required this.route, required this.stop});

  final LogisticsRoute route;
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
        leading: CircleAvatar(child: Text('${stop.sequence}')),
        title: Text(
          stop.addressText ?? 'Sin dirección',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(names, maxLines: 1, overflow: TextOverflow.ellipsis),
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
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
