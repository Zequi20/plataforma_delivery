import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_bottom_action_bar.dart';
import '../../../../core/widgets/app_pill.dart';
import '../../../../core/widgets/app_shimmer_placeholder.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../domain/entities/courier_dashboard_snapshot.dart';
import '../../domain/entities/delivery_location.dart';
import '../../domain/entities/delivery_task.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../viewmodels/courier_dashboard_viewmodel.dart';
import '../widgets/delivery_status_chip.dart';
import '../widgets/delivery_task_card.dart';

class CourierShellPage extends ConsumerStatefulWidget {
  const CourierShellPage({super.key});

  @override
  ConsumerState<CourierShellPage> createState() => _CourierShellPageState();
}

enum _CourierSection {
  deliveries(
    label: 'Entregas',
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard,
  ),
  available(
    label: 'Disponibles',
    icon: Icons.assignment_outlined,
    selectedIcon: Icons.assignment,
  ),
  earnings(
    label: 'Ganancias',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments,
  ),
  profile(
    label: 'Perfil',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  );

  const _CourierSection({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _CourierShellPageState extends ConsumerState<CourierShellPage> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<CourierDashboardState>>(
      courierDashboardViewModelProvider,
      (previous, next) {
        next.whenData((data) {
          final message = data.errorMessage ?? data.noticeMessage;
          if (message == null) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(message)));
            ref
                .read(courierDashboardViewModelProvider.notifier)
                .clearMessages();
          });
        });
      },
    );

    final dashboard = ref.watch(courierDashboardViewModelProvider);
    final user = ref.watch(authViewModelProvider.select((value) => value.user));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Portal repartidor'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () {
              ref.read(courierDashboardViewModelProvider.notifier).refresh();
            },
            icon: const Icon(Icons.refresh_outlined),
          ),
          IconButton(
            tooltip: 'Cerrar sesion',
            onPressed: () {
              ref.read(authViewModelProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: _CourierNavigationDrawer(
        selectedIndex: _selectedIndex,
        email: user?.email,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          Navigator.of(context).pop();
        },
      ),
      body: SafeArea(
        child: dashboard.when(
          loading: () => const _LoadingPage(),
          error: (error, stackTrace) => _ErrorPage(
            message: error.toString(),
            onRetry: () {
              ref.read(courierDashboardViewModelProvider.notifier).refresh();
            },
          ),
          data: (state) => RefreshIndicator(
            onRefresh: () {
              return ref
                  .read(courierDashboardViewModelProvider.notifier)
                  .refresh();
            },
            child: _pageFor(state),
          ),
        ),
      ),
    );
  }

  Widget _pageFor(CourierDashboardState state) {
    switch (_selectedIndex) {
      case 0:
        return _HomeTab(state: state, onOpenDetails: _showDeliveryDetails);
      case 1:
        return _AvailableDeliveriesTab(
          state: state,
          onOpenDetails: _showDeliveryDetails,
        );
      case 2:
        return _EarningsTab(state: state, onOpenDetails: _showDeliveryDetails);
      case 3:
        return _ProfileTab(state: state);
    }
    return _HomeTab(state: state, onOpenDetails: _showDeliveryDetails);
  }

  void _showDeliveryDetails(DeliveryTask delivery) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _DeliveryDetailsSheet(initialDelivery: delivery),
    );
  }
}

class _CourierNavigationDrawer extends StatelessWidget {
  const _CourierNavigationDrawer({
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.email,
  });

  final int selectedIndex;
  final String? email;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationDrawer(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      children: [
        _CourierDrawerHeader(email: email),
        for (final section in _CourierSection.values)
          NavigationDrawerDestination(
            icon: Icon(section.icon),
            selectedIcon: Icon(section.selectedIcon),
            label: Text(section.label),
          ),
      ],
    );
  }
}

class _CourierDrawerHeader extends StatelessWidget {
  const _CourierDrawerHeader({this.email});

  final String? email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.primary,
            child: const Icon(Icons.local_shipping_outlined),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Y4Pido Repartidor',
            style: theme.textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            email ?? 'Sesion activa',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

enum _DeliveryListFilter {
  all('Todas'),
  assigned('Asignadas'),
  onWay('En camino'),
  delivered('Entregadas'),
  cancelled('Canceladas');

  const _DeliveryListFilter(this.label);

  final String label;

  bool matches(DeliveryTask delivery) {
    switch (this) {
      case _DeliveryListFilter.all:
        return true;
      case _DeliveryListFilter.assigned:
        return delivery.status == DeliveryTaskStatus.available ||
            delivery.status == DeliveryTaskStatus.assigned;
      case _DeliveryListFilter.onWay:
        return delivery.status == DeliveryTaskStatus.headingToMerchant ||
            delivery.status == DeliveryTaskStatus.pickedUp ||
            delivery.status == DeliveryTaskStatus.headingToCustomer;
      case _DeliveryListFilter.delivered:
        return delivery.status == DeliveryTaskStatus.delivered;
      case _DeliveryListFilter.cancelled:
        return delivery.status == DeliveryTaskStatus.cancelled;
    }
  }
}

class _HomeTab extends ConsumerStatefulWidget {
  const _HomeTab({required this.state, required this.onOpenDetails});

  final CourierDashboardState state;
  final ValueChanged<DeliveryTask> onOpenDetails;

  @override
  ConsumerState<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<_HomeTab> {
  late final TextEditingController _searchController;
  String _searchQuery = '';
  _DeliveryListFilter _selectedFilter = _DeliveryListFilter.all;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController()..addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final value = _searchController.text;
    if (value == _searchQuery) return;
    setState(() => _searchQuery = value);
  }

  void _clearSearch() {
    _searchController.clear();
  }

  void _selectFilter(_DeliveryListFilter filter) {
    if (filter == _selectedFilter) return;
    setState(() => _selectedFilter = filter);
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.state.snapshot;
    final user = ref.watch(authViewModelProvider.select((value) => value.user));
    final deliveries = _filterDeliveries(_allDeliveries(snapshot));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      children: [
        _PortalWelcomeBlock(snapshot: snapshot, email: user?.email),
        const SizedBox(height: AppSpacing.lg),
        _PortalMetricsCard(snapshot: snapshot),
        const SizedBox(height: AppSpacing.md),
        _DeliverySearchInput(
          controller: _searchController,
          hasQuery: _searchQuery.trim().isNotEmpty,
          onClear: _clearSearch,
        ),
        const SizedBox(height: AppSpacing.md),
        _DeliveryFilterChips(
          selectedFilter: _selectedFilter,
          onSelected: _selectFilter,
        ),
        const SizedBox(height: AppSpacing.lg),
        _DeliveryListHeader(count: deliveries.length),
        const SizedBox(height: AppSpacing.sm),
        if (deliveries.isEmpty)
          _InlineEmptyState(
            icon: Icons.search_off_outlined,
            title: 'No hay entregas para mostrar',
            subtitle: _searchQuery.trim().isEmpty
                ? 'Prueba otro estado de entrega.'
                : 'No encontramos coincidencias con tu busqueda.',
          )
        else
          for (final delivery in deliveries) ...[
            DeliveryTaskCard(
              key: ValueKey('delivery_${delivery.id}'),
              delivery: delivery,
              onOpenDetails: () => widget.onOpenDetails(delivery),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
      ],
    );
  }

  List<DeliveryTask> _filterDeliveries(List<DeliveryTask> deliveries) {
    final query = _searchQuery.trim().toLowerCase();
    return deliveries
        .where((delivery) {
          if (!_selectedFilter.matches(delivery)) return false;
          if (query.isEmpty) return true;
          final searchable = <String>[
            delivery.code,
            delivery.merchantName,
            delivery.customerName,
            delivery.pickup.address,
            delivery.dropoff.address,
            delivery.status.label,
          ].join(' ').toLowerCase();
          return searchable.contains(query);
        })
        .toList(growable: false);
  }

  List<DeliveryTask> _allDeliveries(CourierDashboardSnapshot snapshot) {
    return <DeliveryTask>[
      ...snapshot.assignedDeliveries,
      ...snapshot.availableDeliveries,
      ...snapshot.completedDeliveries,
      ...snapshot.cancelledDeliveries,
    ];
  }
}

class _PortalWelcomeBlock extends StatelessWidget {
  const _PortalWelcomeBlock({required this.snapshot, this.email});

  final CourierDashboardSnapshot snapshot;
  final String? email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shift = snapshot.shift;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hola, ${_nameFromEmail(email)}',
                style: theme.textTheme.headlineMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppIconLabelPill(
              icon: shift.isOnline
                  ? Icons.radio_button_checked
                  : Icons.pause_circle_outline,
              label: shift.isOnline ? 'Disponible' : 'Pausado',
              iconColor: shift.isOnline ? scheme.tertiary : scheme.error,
              padding: AppInsets.pillCompact,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Estas son tus entregas asignadas',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PortalMetricsCard extends StatelessWidget {
  const _PortalMetricsCard({required this.snapshot});

  final CourierDashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final shift = snapshot.shift;
    final pendingDistance = <DeliveryTask>[
      ...snapshot.assignedDeliveries,
      ...snapshot.availableDeliveries,
    ].fold<double>(0, (total, delivery) => total + (delivery.distanceKm ?? 0));

    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 520 ? 4 : 2;
            return GridView.count(
              crossAxisCount: columns,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: columns == 4 ? 1.85 : 2.4,
              children: [
                _MetricSummaryItem(
                  icon: Icons.local_shipping_outlined,
                  label: 'Activas',
                  value: snapshot.assignedDeliveries.length.toString(),
                ),
                _MetricSummaryItem(
                  icon: Icons.check_circle_outline,
                  label: 'Completadas hoy',
                  value: shift.todayDeliveries.toString(),
                ),
                _MetricSummaryItem(
                  icon: Icons.route_outlined,
                  label: 'Distancia aprox.',
                  value: pendingDistance == 0
                      ? '-'
                      : '${pendingDistance.toStringAsFixed(1)} km',
                ),
                _MetricSummaryItem(
                  icon: Icons.payments_outlined,
                  label: 'Ganancias',
                  value: _formatMoney(shift.todayEarnings, shift.currency),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MetricSummaryItem extends StatelessWidget {
  const _MetricSummaryItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: scheme.primary),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: theme.textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DeliverySearchInput extends StatelessWidget {
  const _DeliverySearchInput({
    required this.controller,
    required this.hasQuery,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasQuery;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.medium),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Icon(
              Icons.search_outlined,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                key: const ValueKey('delivery_search_input'),
                controller: controller,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar por comercio, cliente, direccion o pedido',
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
                style: theme.textTheme.bodyLarge,
              ),
            ),
            if (hasQuery)
              IconButton(
                key: const ValueKey('delivery_search_clear_button'),
                tooltip: 'Limpiar busqueda',
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryFilterChips extends StatelessWidget {
  const _DeliveryFilterChips({
    required this.selectedFilter,
    required this.onSelected,
  });

  final _DeliveryListFilter selectedFilter;
  final ValueChanged<_DeliveryListFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (
            var index = 0;
            index < _DeliveryListFilter.values.length;
            index++
          ) ...[
            if (index > 0) const SizedBox(width: AppSpacing.sm),
            ChoiceChip(
              key: ValueKey(
                'delivery_filter_${_DeliveryListFilter.values[index].name}',
              ),
              label: Text(_DeliveryListFilter.values[index].label),
              selected: selectedFilter == _DeliveryListFilter.values[index],
              onSelected: (selected) {
                if (!selected) return;
                onSelected(_DeliveryListFilter.values[index]);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _DeliveryListHeader extends StatelessWidget {
  const _DeliveryListHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text('Entregas', style: theme.textTheme.titleMedium)),
        AppPill(
          padding: AppInsets.pillCompact,
          child: Text(
            '$count',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _AvailableDeliveriesTab extends StatelessWidget {
  const _AvailableDeliveriesTab({
    required this.state,
    required this.onOpenDetails,
  });

  final CourierDashboardState state;
  final ValueChanged<DeliveryTask> onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final deliveries = state.snapshot.availableDeliveries;

    if (deliveries.isEmpty) {
      return const _EmptyListPage(
        icon: Icons.assignment_turned_in_outlined,
        title: 'Sin entregas disponibles',
        subtitle: 'Las nuevas asignaciones apareceran aqui.',
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      itemBuilder: (context, index) {
        final delivery = deliveries[index];
        return DeliveryTaskCard(
          key: ValueKey('available_delivery_${delivery.id}'),
          delivery: delivery,
          onOpenDetails: () => onOpenDetails(delivery),
        );
      },
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemCount: deliveries.length,
    );
  }
}

class _EarningsTab extends StatelessWidget {
  const _EarningsTab({required this.state, required this.onOpenDetails});

  final CourierDashboardState state;
  final ValueChanged<DeliveryTask> onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final snapshot = state.snapshot;
    final completed = snapshot.completedDeliveries;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      children: [
        _EarningsSummary(snapshot: snapshot),
        const SizedBox(height: 16),
        Text(
          'Entregas completadas',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        if (completed.isEmpty)
          const _InlineEmptyState(
            icon: Icons.payments_outlined,
            title: 'Aun no hay entregas cobradas',
          )
        else
          for (final delivery in completed) ...[
            DeliveryTaskCard(
              key: ValueKey('completed_delivery_${delivery.id}'),
              delivery: delivery,
              compact: true,
              onOpenDetails: () => onOpenDetails(delivery),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _ProfileTab extends ConsumerWidget {
  const _ProfileTab({required this.state});

  final CourierDashboardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(authViewModelProvider.select((value) => value.user));
    final shift = state.snapshot.shift;
    final location = state.lastLocation;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      children: [
        Card(
          child: Padding(
            padding: AppInsets.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: theme.colorScheme.primary,
                      child: const Icon(Icons.person_outline),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Perfil repartidor',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? 'repartidor@y4pido.local',
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _InfoRow(
                  label: 'Courier ID',
                  value: user?.courierId ?? 'Pendiente',
                ),
                _InfoRow(label: 'Zona', value: shift.currentZone ?? 'Sin zona'),
                _InfoRow(
                  label: 'Estado',
                  value: shift.isOnline ? 'Disponible' : 'Pausado',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: AppInsets.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ubicacion', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  location == null
                      ? 'Sin captura reciente.'
                      : '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
                  style: theme.textTheme.bodyMedium,
                ),
                if (location?.accuracyMeters != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Precision ${location!.accuracyMeters!.toStringAsFixed(0)} m',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: state.isUpdating
                        ? null
                        : () {
                            ref
                                .read(
                                  courierDashboardViewModelProvider.notifier,
                                )
                                .captureLocation();
                          },
                    icon: const Icon(Icons.my_location_outlined),
                    label: const Text('Capturar ubicacion'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => ref.read(authViewModelProvider.notifier).logout(),
          icon: const Icon(Icons.logout_outlined),
          label: const Text('Cerrar sesion'),
        ),
      ],
    );
  }
}

class _EarningsSummary extends StatelessWidget {
  const _EarningsSummary({required this.snapshot});

  final CourierDashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shift = snapshot.shift;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ganancias de hoy', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              _formatMoney(shift.todayEarnings, shift.currency),
              style: theme.textTheme.headlineLarge,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppIconLabelPill(
                  icon: Icons.local_shipping_outlined,
                  label: '${shift.todayDeliveries} entregas',
                ),
                if (shift.acceptanceRate != null)
                  AppIconLabelPill(
                    icon: Icons.trending_up_outlined,
                    label:
                        '${(shift.acceptanceRate! * 100).toStringAsFixed(0)}% aceptacion',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryDetailsSheet extends ConsumerWidget {
  const _DeliveryDetailsSheet({required this.initialDelivery});

  final DeliveryTask initialDelivery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(courierDashboardViewModelProvider).valueOrNull;
    final delivery =
        _findDelivery(state?.snapshot, initialDelivery.id) ?? initialDelivery;
    final action = _DeliverySheetAction.forStatus(delivery.status);
    final isBusy = state?.isUpdating ?? false;
    final height = MediaQuery.sizeOf(context).height * 0.88;

    return SizedBox(
      height: height,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pedido ${delivery.code}',
                      style: theme.textTheme.headlineSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  DeliveryStatusChip(status: delivery.status),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _CurrentStatusCard(delivery: delivery, action: action),
              const SizedBox(height: AppSpacing.md),
              _RouteDetailsCard(delivery: delivery),
              const SizedBox(height: AppSpacing.md),
              _TimelineCard(status: delivery.status),
              const SizedBox(height: AppSpacing.md),
              _OrderSummaryCard(delivery: delivery),
              const SizedBox(height: AppSpacing.md),
              _DeliveryNotesCard(delivery: delivery),
            ],
          ),
        ),
        bottomNavigationBar: AppBottomActionBar(
          leading: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(action.leadingLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(
                action.nextStepLabel,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: FilledButton(
              key: const ValueKey('delivery_detail_primary_action'),
              onPressed: !action.isEnabled || isBusy
                  ? null
                  : () {
                      final notifier = ref.read(
                        courierDashboardViewModelProvider.notifier,
                      );
                      if (action.acceptsDelivery) {
                        notifier.acceptDelivery(delivery);
                        return;
                      }
                      notifier.advanceDelivery(delivery);
                    },
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
              ),
              child: isBusy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      action.buttonLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurrentStatusCard extends StatelessWidget {
  const _CurrentStatusCard({required this.delivery, required this.action});

  final DeliveryTask delivery;
  final _DeliverySheetAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Estado actual', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    action.nextStepLabel,
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            DeliveryStatusChip(status: delivery.status),
          ],
        ),
      ),
    );
  }
}

class _RouteDetailsCard extends StatelessWidget {
  const _RouteDetailsCard({required this.delivery});

  final DeliveryTask delivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ruta', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            _RoutePoint(
              icon: Icons.storefront_outlined,
              title: delivery.merchantName,
              role: 'Comercio',
              location: delivery.pickup,
            ),
            const SizedBox(height: AppSpacing.md),
            _RoutePoint(
              icon: Icons.person_pin_circle_outlined,
              title: delivery.customerName,
              role: 'Cliente',
              location: delivery.dropoff,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutePoint extends StatelessWidget {
  const _RoutePoint({
    required this.icon,
    required this.title,
    required this.role,
    required this.location,
  });

  final IconData icon;
  final String title;
  final String role;
  final DeliveryLocation location;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppPill(
                    padding: AppInsets.pillCompact,
                    child: Text(role, style: theme.textTheme.labelMedium),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                location.address,
                style: theme.textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _coordinatesLabel(location),
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (location.instructions != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  location.instructions!,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.status});

  final DeliveryTaskStatus status;

  @override
  Widget build(BuildContext context) {
    final steps = const <String>[
      'Asignado',
      'Retirado',
      'En camino',
      'Entregado',
    ];
    final progressIndex = _timelineProgressIndex(status);
    final currentIndex = _timelineCurrentIndex(status);

    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Timeline', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            for (var index = 0; index < steps.length; index++)
              _TimelineStep(
                label: steps[index],
                isLast: index == steps.length - 1,
                isDone: index <= progressIndex,
                isCurrent: index == currentIndex,
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.isLast,
    required this.isDone,
    required this.isCurrent,
  });

  final String label;
  final bool isLast;
  final bool isDone;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = isDone || isCurrent ? scheme.primary : scheme.outline;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(
              isDone
                  ? Icons.check_circle_rounded
                  : isCurrent
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: color,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 28,
                margin: const EdgeInsets.symmetric(vertical: 2),
                color: color.withValues(alpha: isDone ? 0.6 : 0.24),
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 1, bottom: isLast ? 0 : 18),
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isDone || isCurrent
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant,
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _OrderSummaryCard extends StatelessWidget {
  const _OrderSummaryCard({required this.delivery});

  final DeliveryTask delivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Resumen del pedido', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                AppIconLabelPill(
                  icon: Icons.inventory_2_outlined,
                  label: '${delivery.itemsCount} items',
                ),
                if (delivery.distanceKm != null)
                  AppIconLabelPill(
                    icon: Icons.route_outlined,
                    label: '${delivery.distanceKm!.toStringAsFixed(1)} km',
                  ),
                if (delivery.earningsAmount != null)
                  AppIconLabelPill(
                    icon: Icons.payments_outlined,
                    label: _formatMoney(
                      delivery.earningsAmount!,
                      delivery.currency,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryNotesCard extends StatelessWidget {
  const _DeliveryNotesCard({required this.delivery});

  final DeliveryTask delivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = delivery.notes?.trim();
    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Notas cliente/comercio', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(
              notes == null || notes.isEmpty ? 'Sin notas adicionales.' : notes,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliverySheetAction {
  const _DeliverySheetAction({
    required this.leadingLabel,
    required this.nextStepLabel,
    required this.buttonLabel,
    required this.acceptsDelivery,
    required this.isEnabled,
  });

  final String leadingLabel;
  final String nextStepLabel;
  final String buttonLabel;
  final bool acceptsDelivery;
  final bool isEnabled;

  static _DeliverySheetAction forStatus(DeliveryTaskStatus status) {
    switch (status) {
      case DeliveryTaskStatus.available:
        return const _DeliverySheetAction(
          leadingLabel: 'Próximo paso',
          nextStepLabel: 'Aceptar entrega',
          buttonLabel: 'Aceptar entrega',
          acceptsDelivery: true,
          isEnabled: true,
        );
      case DeliveryTaskStatus.assigned:
      case DeliveryTaskStatus.headingToMerchant:
        return const _DeliverySheetAction(
          leadingLabel: 'Próximo paso',
          nextStepLabel: 'Retiro en comercio',
          buttonLabel: 'Marcar como retirado',
          acceptsDelivery: false,
          isEnabled: true,
        );
      case DeliveryTaskStatus.pickedUp:
        return const _DeliverySheetAction(
          leadingLabel: 'Próximo paso',
          nextStepLabel: 'Salir hacia el cliente',
          buttonLabel: 'Iniciar entrega',
          acceptsDelivery: false,
          isEnabled: true,
        );
      case DeliveryTaskStatus.headingToCustomer:
        return const _DeliverySheetAction(
          leadingLabel: 'Próximo paso',
          nextStepLabel: 'Confirmación del cliente',
          buttonLabel: 'Confirmar entrega',
          acceptsDelivery: false,
          isEnabled: true,
        );
      case DeliveryTaskStatus.delivered:
        return const _DeliverySheetAction(
          leadingLabel: 'Estado',
          nextStepLabel: 'Entrega completada',
          buttonLabel: 'Entregada',
          acceptsDelivery: false,
          isEnabled: false,
        );
      case DeliveryTaskStatus.cancelled:
        return const _DeliverySheetAction(
          leadingLabel: 'Estado',
          nextStepLabel: 'Entrega cancelada',
          buttonLabel: 'Cancelada',
          acceptsDelivery: false,
          isEnabled: false,
        );
    }
  }
}

DeliveryTask? _findDelivery(CourierDashboardSnapshot? snapshot, String id) {
  if (snapshot == null) return null;
  for (final delivery in <DeliveryTask>[
    ...snapshot.assignedDeliveries,
    ...snapshot.availableDeliveries,
    ...snapshot.completedDeliveries,
    ...snapshot.cancelledDeliveries,
  ]) {
    if (delivery.id == id) return delivery;
  }
  return null;
}

int _timelineProgressIndex(DeliveryTaskStatus status) {
  switch (status) {
    case DeliveryTaskStatus.available:
      return -1;
    case DeliveryTaskStatus.assigned:
    case DeliveryTaskStatus.headingToMerchant:
      return 0;
    case DeliveryTaskStatus.pickedUp:
      return 1;
    case DeliveryTaskStatus.headingToCustomer:
      return 2;
    case DeliveryTaskStatus.delivered:
      return 3;
    case DeliveryTaskStatus.cancelled:
      return -1;
  }
}

int _timelineCurrentIndex(DeliveryTaskStatus status) {
  switch (status) {
    case DeliveryTaskStatus.available:
      return 0;
    case DeliveryTaskStatus.assigned:
    case DeliveryTaskStatus.headingToMerchant:
      return 1;
    case DeliveryTaskStatus.pickedUp:
      return 2;
    case DeliveryTaskStatus.headingToCustomer:
      return 3;
    case DeliveryTaskStatus.delivered:
      return 3;
    case DeliveryTaskStatus.cancelled:
      return -1;
  }
}

String _coordinatesLabel(DeliveryLocation location) {
  final latitude = location.latitude;
  final longitude = location.longitude;
  if (latitude == null || longitude == null) return 'Sin coordenadas';
  return '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

String _nameFromEmail(String? email) {
  final value = email?.trim();
  if (value == null || value.isEmpty) return 'repartidor';
  final prefix = value.split('@').first;
  final normalized = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9]'), ' ').trim();
  if (normalized.isEmpty) return 'repartidor';
  final first = normalized.split(' ').first;
  if (first.isEmpty) return 'repartidor';
  return first[0].toUpperCase() + first.substring(1).toLowerCase();
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      itemBuilder: (context, index) => AppShimmerPlaceholder(
        width: double.infinity,
        height: index == 0 ? 150 : 190,
        borderRadius: BorderRadius.circular(AppRadii.medium),
      ),
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemCount: 4,
    );
  }
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      children: [
        const SizedBox(height: 80),
        Icon(
          Icons.cloud_off_outlined,
          size: 42,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 12),
        Text(
          'No se pudieron cargar las entregas',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_outlined),
            label: const Text('Reintentar'),
          ),
        ),
      ],
    );
  }
}

class _EmptyListPage extends StatelessWidget {
  const _EmptyListPage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      children: [
        const SizedBox(height: 100),
        _InlineEmptyState(icon: icon, title: title, subtitle: subtitle),
      ],
    );
  }
}

class _InlineEmptyState extends StatelessWidget {
  const _InlineEmptyState({
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, size: 34, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatMoney(num amount, String currency) {
  if (currency.toUpperCase() == 'PYG') {
    return CurrencyFormatter.formatGuarani(amount);
  }
  return '${currency.toUpperCase()} ${amount.toStringAsFixed(2)}';
}
