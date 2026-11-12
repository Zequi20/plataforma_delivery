import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/location/device_location_service.dart';
import '../../../../core/location/external_map_launcher.dart';
import '../../../../core/ui/app_copy.dart';
import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/business_datetime.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/estimated_delivery_formatter.dart';
import '../../../../core/utils/user_facing_text.dart';
import '../../../../core/widgets/app_bottom_action_bar.dart';
import '../../../../core/widgets/app_pill.dart';
import '../../../../core/widgets/app_shimmer_placeholder.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/pages/account_deletion_page.dart';
import '../../../auth/presentation/pages/profile_form_page.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../auth/presentation/widgets/account_links.dart';
import '../../../notifications/domain/entities/app_notification.dart';
import '../../../logistics/presentation/pages/route_section.dart';
import '../../../logistics/presentation/viewmodels/logistics_route_viewmodel.dart';
import '../../../logistics/presentation/widgets/pending_sync_sheet.dart';
import '../../../notifications/presentation/viewmodels/notification_center_viewmodel.dart';
import '../../domain/entities/courier_dashboard_snapshot.dart';
import '../../domain/entities/delivery_location.dart';
import '../../domain/entities/delivery_task.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../../domain/entities/order_status_contract.dart';
import '../utils/delivery_status_presenter.dart';
import '../viewmodels/courier_dashboard_viewmodel.dart';
import '../widgets/courier_delivery_map.dart';
import '../widgets/courier_offer_overlay.dart';
import '../widgets/delivery_order_items_card.dart';
import '../widgets/delivery_status_chip.dart';
import '../widgets/delivery_task_card.dart';
import '../widgets/operational_message_composer_card.dart';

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
  route(
    label: 'Recorrido',
    icon: Icons.route_outlined,
    selectedIcon: Icons.route,
  ),
  earnings(
    label: 'Historial',
    icon: Icons.history_outlined,
    selectedIcon: Icons.history_rounded,
  ),
  account(
    label: 'Cuenta',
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

/// "Recorrido" (carrier route sheets) only exists while logistics is enabled.
final List<_CourierSection> _visibleSections = [
  for (final section in _CourierSection.values)
    if (section != _CourierSection.route || AppEnv.logisticsEnabled) section,
];

class _CourierShellPageState extends ConsumerState<CourierShellPage> {
  int _selectedIndex = 0;

  _CourierSection get _selectedSection => _visibleSections[_selectedIndex];

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<CourierDashboardState>>(
      courierDashboardViewModelProvider,
      (previous, next) {
        next.whenData((data) {
          final errorMessage = data.errorMessage;
          final message = errorMessage ?? data.noticeMessage;
          if (message == null) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            AppToast.show(
              context,
              message: message,
              type: errorMessage == null
                  ? AppToastType.success
                  : AppToastType.error,
            );
            ref
                .read(courierDashboardViewModelProvider.notifier)
                .clearMessages();
          });
        });
      },
    );

    final dashboard = ref.watch(courierDashboardViewModelProvider);
    final dashboardState = dashboard.valueOrNull;
    final user = ref.watch(authViewModelProvider.select((value) => value.user));
    // Watched here so the badge, the sync status and the automatic resend of
    // saved deliveries keep working while another tab is open.
    final attention = AppEnv.logisticsEnabled
        ? ref.watch(logisticsAttentionProvider)
        : const LogisticsAttention();

    return Scaffold(
      appBar: AppBar(
        title: const Text('El Ponce driver'),
        actions: [
          if (attention.pendingSync > 0)
            _SyncStatusButton(attention: attention),
          // Notifications live in the bell; "Cerrar sesión" moved to Cuenta,
          // where it asks for confirmation.
          _NotificationsPreviewButton(onViewAll: _openAllNotifications),
          const SizedBox(width: 8),
        ],
      ),
      drawer: _CourierNavigationDrawer(
        selectedIndex: _selectedIndex,
        email: user?.email,
        onDestinationSelected: (index) {
          _selectSection(index);
          Navigator.of(context).pop();
        },
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _selectedSection == _CourierSection.route
                  ? const RouteSection()
                  : dashboard.when(
                      loading: () => const _LoadingPage(),
                      error: (error, stackTrace) => _ErrorPage(
                        message: error.toString(),
                        onRetry: () {
                          ref
                              .read(courierDashboardViewModelProvider.notifier)
                              .refresh();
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
            if (dashboardState?.currentOffer != null)
              Positioned.fill(
                child: CourierOfferOverlay(
                  offer: dashboardState!.currentOffer!,
                  remainingSeconds: dashboardState.offerRemainingSeconds,
                  isResponding: dashboardState.isRespondingToOffer,
                  onAccept: () {
                    ref
                        .read(courierDashboardViewModelProvider.notifier)
                        .acceptCurrentOffer();
                  },
                  onReject: () {
                    ref
                        .read(courierDashboardViewModelProvider.notifier)
                        .rejectCurrentOffer();
                  },
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectSection,
        destinations: [
          for (final section in _visibleSections)
            NavigationDestination(
              icon: _sectionIcon(section, section.icon, attention),
              selectedIcon: _sectionIcon(
                section,
                section.selectedIcon,
                attention,
              ),
              label: section.label,
              tooltip: section == _CourierSection.route && attention.hasTask
                  ? attention.pendingSync > 0
                        ? 'Recorrido: ${attention.pendingSync} sin enviar'
                        : 'Recorrido: confirmá la recepción'
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _sectionIcon(
    _CourierSection section,
    IconData icon,
    LogisticsAttention attention,
  ) {
    if (section != _CourierSection.route || !attention.hasTask) {
      return Icon(icon);
    }
    // Unsent deliveries show how many; a pending receipt is a plain dot (the
    // route screen explains it), never a bare "!".
    return attention.pendingSync > 0
        ? Badge(
            key: const ValueKey('route_tab_badge'),
            label: Text('${attention.pendingSync}'),
            child: Icon(icon),
          )
        : Badge(key: const ValueKey('route_tab_badge'), child: Icon(icon));
  }

  Widget _pageFor(CourierDashboardState state) {
    switch (_selectedSection) {
      case _CourierSection.deliveries:
        return _HomeTab(state: state, onOpenDetails: _showDeliveryDetails);
      case _CourierSection.route:
        return const RouteSection();
      case _CourierSection.earnings:
        return _EarningsTab(state: state, onOpenDetails: _showDeliveryDetails);
      case _CourierSection.account:
        return _AccountTab(state: state);
    }
  }

  void _selectSection(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  void _openAllNotifications() {
    ref.read(notificationCenterProvider.notifier).markAllAsRead();
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _NotificationsPage()));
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

class _NotificationsPreviewButton extends ConsumerWidget {
  const _NotificationsPreviewButton({required this.onViewAll});

  static const int previewLimit = 5;

  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(
      notificationCenterProvider.select(
        (notifications) =>
            notifications.where((notification) => !notification.isRead).length,
      ),
    );

    return IconButton(
      key: const ValueKey('notifications_preview_button'),
      tooltip: 'Notificaciones',
      onPressed: () => _showPreview(context, ref),
      icon: Badge(
        key: const ValueKey('notifications_badge'),
        isLabelVisible: unreadCount > 0,
        label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }

  Future<void> _showPreview(BuildContext context, WidgetRef ref) async {
    final visibleIds = ref
        .read(notificationCenterProvider)
        .take(previewLimit)
        .map((notification) => notification.id);
    ref.read(notificationCenterProvider.notifier).markAsRead(visibleIds);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final notifications = ref
                .watch(notificationCenterProvider)
                .take(previewLimit)
                .toList(growable: false);
            return _NotificationPreviewSheet(
              notifications: notifications,
              onClose: () => Navigator.of(sheetContext).pop(),
              onViewAll: () {
                Navigator.of(sheetContext).pop();
                onViewAll();
              },
            );
          },
        );
      },
    );
  }
}

class _NotificationPreviewSheet extends StatelessWidget {
  const _NotificationPreviewSheet({
    required this.notifications,
    required this.onClose,
    required this.onViewAll,
  });

  final List<AppNotification> notifications;
  final VoidCallback onClose;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final desiredHeight = notifications.isEmpty
        ? 250.0
        : 150.0 + (notifications.length * 96);
    final height = desiredHeight.clamp(0.0, screenHeight * 0.78).toDouble();

    return SafeArea(
      top: false,
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Notificaciones',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(color: scheme.outlineVariant),
            Expanded(
              child: notifications.isEmpty
                  ? Center(
                      child: Padding(
                        padding: AppInsets.messageHorizontal,
                        child: Text(
                          'Aún no hay notificaciones.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      key: const ValueKey('notification_preview_list'),
                      itemCount: notifications.length,
                      separatorBuilder: (_, _) =>
                          Divider(indent: 76, color: scheme.outlineVariant),
                      itemBuilder: (context, index) {
                        final notification = notifications[index];
                        return _NotificationsPreviewItem(
                          key: ValueKey(
                            'notification_preview_item_${notification.id}',
                          ),
                          notification: notification,
                        );
                      },
                    ),
            ),
            Divider(color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  key: const ValueKey('view_all_notifications_button'),
                  onPressed: onViewAll,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Ver todas las notificaciones'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationsPreviewItem extends StatelessWidget {
  const _NotificationsPreviewItem({super.key, required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.primary,
            child: Icon(_notificationIcon(notification.source), size: 19),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notification.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  notification.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _relativeNotificationTime(notification.receivedAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _relativeNotificationTime(DateTime date) {
  final difference = DateTime.now().toUtc().difference(date.toUtc());
  if (difference.isNegative || difference.inMinutes < 1) return 'Ahora';
  if (difference.inMinutes < 60) return 'Hace ${difference.inMinutes} min';
  if (difference.inHours < 24) return 'Hace ${difference.inHours} h';
  return 'Hace ${difference.inDays} d';
}

IconData _notificationIcon(String? source) {
  final normalizedSource = source?.toLowerCase() ?? '';
  if (normalizedSource.contains('order') ||
      normalizedSource.contains('pedido')) {
    return Icons.receipt_long_outlined;
  }
  if (normalizedSource.contains('deliver') ||
      normalizedSource.contains('courier') ||
      normalizedSource.contains('repart')) {
    return Icons.local_shipping_outlined;
  }
  return Icons.notifications_none_outlined;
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
        for (final section in _visibleSections)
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
            'El Ponce driver',
            style: theme.textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            email ?? 'Sesión activa',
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
        return delivery.status == DeliveryTaskStatus.assigned;
      case _DeliveryListFilter.onWay:
        return delivery.status == DeliveryTaskStatus.pickedUp;
      case _DeliveryListFilter.delivered:
        return delivery.status == DeliveryTaskStatus.delivered;
      case _DeliveryListFilter.cancelled:
        return delivery.status == DeliveryTaskStatus.canceled;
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
    final hasQuery = _searchQuery.trim().isNotEmpty;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _DeliveryWorkbenchHeaderDelegate(
            snapshot: snapshot,
            firstName: user?.firstName,
            controller: _searchController,
            hasQuery: hasQuery,
            onClear: _clearSearch,
            selectedFilter: _selectedFilter,
            onSelected: _selectFilter,
          ),
        ),
        SliverPadding(
          padding: AppInsets.listPage.copyWith(top: AppSpacing.lg, bottom: 0),
          sliver: SliverToBoxAdapter(
            child: _DeliveryListHeader(count: deliveries.length),
          ),
        ),
        if (deliveries.isEmpty)
          SliverPadding(
            padding: AppInsets.listPage.copyWith(top: AppSpacing.sm),
            sliver: SliverToBoxAdapter(
              child: _InlineEmptyState(
                icon: Icons.search_off_outlined,
                title: 'No hay entregas para mostrar',
                subtitle: hasQuery
                    ? 'No encontramos coincidencias con tu búsqueda.'
                    : 'Prueba otro estado de entrega.',
              ),
            ),
          )
        else
          SliverPadding(
            padding: AppInsets.listPage.copyWith(top: AppSpacing.sm),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index.isOdd) {
                  return const SizedBox(height: AppSpacing.md);
                }

                final delivery = deliveries[index ~/ 2];
                return DeliveryTaskCard(
                  key: ValueKey('delivery_${delivery.id}'),
                  delivery: delivery,
                  compact: true,
                  onOpenDetails: () => widget.onOpenDetails(delivery),
                );
              }, childCount: deliveries.length * 2 - 1),
            ),
          ),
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
            DeliveryStatusPresenter.label(
              delivery.status,
              rawStatus: delivery.rawStatus,
            ),
          ].join(' ').toLowerCase();
          return searchable.contains(query);
        })
        .toList(growable: false);
  }

  List<DeliveryTask> _allDeliveries(CourierDashboardSnapshot snapshot) {
    return <DeliveryTask>[
      ...snapshot.assignedDeliveries,
      ...snapshot.completedDeliveries,
      ...snapshot.cancelledDeliveries,
    ];
  }
}

class _DeliveryWorkbenchHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _DeliveryWorkbenchHeaderDelegate({
    required this.snapshot,
    required this.controller,
    required this.hasQuery,
    required this.onClear,
    required this.selectedFilter,
    required this.onSelected,
    this.firstName,
  });

  static const double _collapsedExtent = 164;
  static const double _expandedExtent = 234;
  static const double _collapsedSummaryHeight = 42;
  static const double _expandedSummaryHeight = 112;

  final CourierDashboardSnapshot snapshot;
  final String? firstName;
  final TextEditingController controller;
  final bool hasQuery;
  final VoidCallback onClear;
  final _DeliveryListFilter selectedFilter;
  final ValueChanged<_DeliveryListFilter> onSelected;

  @override
  double get minExtent => _collapsedExtent;

  @override
  double get maxExtent => _expandedExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    final collapseProgress = (shrinkOffset / (maxExtent - minExtent))
        .clamp(0.0, 1.0)
        .toDouble();
    final summaryHeight = _lerpDouble(
      _expandedSummaryHeight,
      _collapsedSummaryHeight,
      collapseProgress,
    );

    return Material(
      color: theme.scaffoldBackgroundColor,
      elevation: overlapsContent || collapseProgress > 0 ? 2 : 0,
      shadowColor: theme.colorScheme.shadow.withValues(alpha: 0.12),
      surfaceTintColor: Colors.transparent,
      child: SizedBox.expand(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: summaryHeight,
                child: _CourierOverviewSummary(
                  snapshot: snapshot,
                  firstName: firstName,
                  collapseProgress: collapseProgress,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 48,
                child: _DeliverySearchInput(
                  controller: controller,
                  hasQuery: hasQuery,
                  onClear: onClear,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 38,
                child: _DeliveryFilterChips(
                  selectedFilter: selectedFilter,
                  onSelected: onSelected,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_DeliveryWorkbenchHeaderDelegate oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.firstName != firstName ||
        oldDelegate.controller != controller ||
        oldDelegate.hasQuery != hasQuery ||
        oldDelegate.selectedFilter != selectedFilter;
  }
}

class _CourierOverviewSummary extends StatelessWidget {
  const _CourierOverviewSummary({
    required this.snapshot,
    required this.collapseProgress,
    this.firstName,
  });

  final CourierDashboardSnapshot snapshot;
  final String? firstName;
  final double collapseProgress;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < 96) {
          return _CompactCourierSummary(snapshot: snapshot);
        }

        return _ExpandedCourierSummary(
          snapshot: snapshot,
          firstName: firstName,
          collapseProgress: collapseProgress,
        );
      },
    );
  }
}

class _ExpandedCourierSummary extends StatelessWidget {
  const _ExpandedCourierSummary({
    required this.snapshot,
    required this.collapseProgress,
    this.firstName,
  });

  final CourierDashboardSnapshot snapshot;
  final String? firstName;
  final double collapseProgress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shift = snapshot.shift;
    final pendingDistance = _pendingDistance(snapshot);
    final greetingOpacity = (1 - collapseProgress * 1.4)
        .clamp(0.0, 1.0)
        .toDouble();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Opacity(
                    opacity: greetingOpacity,
                    child: Text(
                      // Profile name, or a neutral greeting without one.
                      firstName == null ? '¡Hola!' : '¡Hola, $firstName!',
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _AvailabilityPill(isOnline: shift.isOnline),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final metrics = <_SummaryMetricData>[
                    _SummaryMetricData(
                      icon: Icons.local_shipping_outlined,
                      label: 'Activas',
                      value: snapshot.assignedDeliveries.length.toString(),
                    ),
                    _SummaryMetricData(
                      icon: Icons.task_alt_outlined,
                      label: 'Entregadas',
                      value: snapshot.completedDeliveries.length.toString(),
                    ),
                    _SummaryMetricData(
                      icon: Icons.payments_outlined,
                      label: 'Ganancias',
                      value: _formatMoney(shift.todayEarnings, shift.currency),
                    ),
                    if (constraints.maxWidth >= 520)
                      _SummaryMetricData(
                        icon: Icons.route_outlined,
                        label: 'Distancia',
                        value: pendingDistance == 0
                            ? '-'
                            : '${pendingDistance.toStringAsFixed(1)} km',
                      ),
                  ];

                  return Row(
                    children: [
                      for (var index = 0; index < metrics.length; index++) ...[
                        if (index > 0) const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _SummaryMetricTile(metric: metrics[index]),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactCourierSummary extends StatelessWidget {
  const _CompactCourierSummary({required this.snapshot});

  final CourierDashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shift = snapshot.shift;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            _AvailabilityPill(isOnline: shift.isOnline),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final showEarnings = constraints.maxWidth >= 190;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _CompactSummaryMetric(
                        label: 'Activas',
                        value: snapshot.assignedDeliveries.length.toString(),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _CompactSummaryMetric(
                        label: 'Entregadas',
                        value: snapshot.completedDeliveries.length.toString(),
                      ),
                      if (showEarnings) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: _CompactSummaryMetric(
                            label: 'Hoy',
                            value: _formatMoney(
                              shift.todayEarnings,
                              shift.currency,
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvailabilityPill extends StatelessWidget {
  const _AvailabilityPill({required this.isOnline});

  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppIconLabelPill(
      icon: isOnline ? Icons.radio_button_checked : Icons.pause_circle_outline,
      label: isOnline ? 'Disponible' : 'Pausado',
      iconColor: isOnline ? scheme.tertiary : scheme.error,
      padding: AppInsets.pillCompact,
    );
  }
}

class _SummaryMetricData {
  const _SummaryMetricData({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({required this.metric});

  final _SummaryMetricData metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadii.small),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            Icon(metric.icon, size: 17, color: scheme.primary),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metric.value,
                    style: theme.textTheme.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    metric.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSummaryMetric extends StatelessWidget {
  const _CompactSummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(width: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 92),
          child: Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

double _pendingDistance(CourierDashboardSnapshot snapshot) {
  return snapshot.assignedDeliveries.fold<double>(
    0,
    (total, delivery) => total + (delivery.distanceKm ?? 0),
  );
}

double _lerpDouble(double start, double end, double progress) {
  return start + (end - start) * progress;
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
                  hintText: 'Buscar por comercio, cliente, dirección o pedido',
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
                tooltip: 'Limpiar búsqueda',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                padding: EdgeInsets.zero,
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
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              showCheckmark: false,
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

/// Full list opened from "Ver todas" in the bell preview.
class _NotificationsPage extends ConsumerWidget {
  const _NotificationsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationCenterProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Notificaciones')),
      body: SafeArea(
        child: ListView(
          key: const ValueKey('notifications_list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppInsets.listPage,
          children: [
            Text(
              'Aquí recibirás novedades sobre tus entregas asignadas.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Todas las notificaciones',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                AppPill(
                  padding: AppInsets.pillCompact,
                  child: Text(
                    '${notifications.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (notifications.isEmpty)
              const _InlineEmptyState(
                icon: Icons.notifications_none_outlined,
                title: 'Sin notificaciones',
                subtitle: 'Los avisos de nuevas asignaciones aparecerán aquí.',
              )
            else
              for (final notification in notifications) ...[
                _NotificationCard(
                  key: ValueKey('notification_item_${notification.id}'),
                  notification: notification,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({super.key, required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: AppInsets.card,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.primary,
              child: Icon(_notificationIcon(notification.source)),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (notification.body.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      notification.body,
                      style: theme.textTheme.bodyMedium,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _relativeNotificationTime(notification.receivedAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!notification.isRead) ...[
              const SizedBox(width: AppSpacing.sm),
              Semantics(
                label: 'No leída',
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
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
            title: 'Aún no hay entregas cobradas',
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

class _AccountTab extends ConsumerWidget {
  const _AccountTab({required this.state});

  final CourierDashboardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(authViewModelProvider.select((value) => value.user));
    final shift = state.snapshot.shift;
    final location = state.lastLocation;

    return ListView(
      key: const ValueKey('account_page'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: AppInsets.listPage,
      children: [
        Card(
          child: Padding(
            padding: AppInsets.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (user != null) _AccountHeader(user: user),
                const SizedBox(height: 16),
                _InfoRow(
                  label: 'Zona',
                  value: UserFacingText.orFallback(
                    shift.currentZone,
                    fallback: 'Sin zona asignada',
                  ),
                ),
                _InfoRow(
                  label: 'Estado',
                  value: shift.isOnline ? 'Disponible' : 'Pausado',
                ),
              ],
            ),
          ),
        ),
        if (user != null) ...[
          const SizedBox(height: 12),
          _AccountProfileCard(
            user: user,
            onEdit: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileFormPage()),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: AppInsets.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ubicación', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  location == null
                      ? 'Sin actualización reciente.'
                      : 'Ubicación actualizada para tus entregas.',
                  style: theme.textTheme.bodyMedium,
                ),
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
                    label: const Text('Actualizar ubicación'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (isPrivacyPolicyConfigured) ...[
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Política de privacidad'),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => openPrivacyPolicy(context),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                key: const ValueKey('account_logout_tile'),
                leading: const Icon(Icons.logout_outlined),
                title: const Text('Cerrar sesión'),
                onTap: () => _confirmLogout(context, ref),
              ),
            ],
          ),
        ),
        if (isAccountDeletionConfigured) ...[
          const SizedBox(height: AppSpacing.xl),
          TextButton.icon(
            key: const ValueKey('account_delete_button'),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AccountDeletionPage(),
              ),
            ),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Eliminar mi cuenta'),
          ),
        ],
      ],
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Dejarás de recibir ofertas de entrega hasta que vuelvas a iniciar '
          'sesión.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const ValueKey('confirm_logout_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(authViewModelProvider.notifier).logout();
  }
}

class _AccountHeader extends StatelessWidget {
  const _AccountHeader({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = user.nickname?.trim();
    final hasName = name != null && name.isNotEmpty;
    final initial = (hasName ? name : user.email).characters.first
        .toUpperCase();

    return Row(
      children: [
        CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.primary,
          child: Text(initial, style: theme.textTheme.titleMedium),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasName ? name : 'Perfil repartidor',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                user.email,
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

class _AccountProfileCard extends StatelessWidget {
  const _AccountProfileCard({required this.user, required this.onEdit});

  final AppUser user;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            key: const ValueKey('account_name_tile'),
            leading: const Icon(Icons.person_outline_rounded),
            title: const Text('Nombre'),
            subtitle: Text(_valueOrPlaceholder(user.nickname)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onEdit,
          ),
          const Divider(height: 1),
          ListTile(
            key: const ValueKey('account_phone_tile'),
            leading: const Icon(Icons.phone_outlined),
            title: const Text('Teléfono'),
            subtitle: Text(_valueOrPlaceholder(user.phone)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onEdit,
          ),
        ],
      ),
    );
  }

  String _valueOrPlaceholder(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? 'Agregar' : text;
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
                        '${(shift.acceptanceRate! * 100).toStringAsFixed(0)}% de aceptación',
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
    final mapLocationState = ref.watch(courierMapLocationProvider);
    final delivery =
        _findDelivery(state?.snapshot, initialDelivery.id) ?? initialDelivery;
    final courierLocation = _latestLocation(
      state?.lastLocation,
      mapLocationState.valueOrNull,
    );
    final action = _DeliverySheetAction.forStatus(
      delivery.status,
      rawStatus: delivery.rawStatus,
    );
    final isBusy = state?.isUpdating ?? false;
    final requiresPriceConfirmation =
        delivery.isCustom &&
        delivery.status == DeliveryTaskStatus.assigned &&
        !delivery.isPriceConfirmed;
    final height = MediaQuery.sizeOf(context).height * 0.88;

    return SizedBox(
      height: height,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          top: false,
          child: ListView(
            key: const ValueKey('delivery_details_list'),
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
                  DeliveryStatusChip(
                    status: delivery.status,
                    rawStatus: delivery.rawStatus,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _CurrentStatusCard(delivery: delivery),
              const SizedBox(height: AppSpacing.md),
              _EstimatedDeliveryCard(
                delivery: delivery,
                isBusy: isBusy,
                onEdit: delivery.isActive
                    ? () => _showEstimatedDeliveryPicker(context, ref, delivery)
                    : null,
              ),
              if (!delivery.isCustom) ...[
                const SizedBox(height: AppSpacing.md),
                DeliveryOrderItemsCard(delivery: delivery),
              ],
              const SizedBox(height: AppSpacing.md),
              _DeliveryMapCard(
                delivery: delivery,
                courierLocation: courierLocation,
                isCourierLocationLoading:
                    courierLocation == null && mapLocationState.isLoading,
                courierLocationError: courierLocation == null
                    ? mapLocationState.error
                    : null,
                onRetryCourierLocation: () {
                  ref.invalidate(courierMapLocationProvider);
                },
                onOpenGoogleMaps: () {
                  _openGoogleMaps(
                    context,
                    ref,
                    delivery: delivery,
                    courierLocation: courierLocation,
                  );
                },
              ),
              if (delivery.isCustom) ...[
                const SizedBox(height: AppSpacing.md),
                _CustomDeliveryCard(
                  delivery: delivery,
                  isBusy: isBusy,
                  onConfirmPrice: () =>
                      _showPriceDialog(context, ref, delivery),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _RouteDetailsCard(delivery: delivery),
              const SizedBox(height: AppSpacing.md),
              _TimelineCard(status: delivery.status),
              const SizedBox(height: AppSpacing.md),
              _OrderSummaryCard(delivery: delivery),
              const SizedBox(height: AppSpacing.md),
              _DeliveryNotesCard(delivery: delivery),
              if (delivery.status == DeliveryTaskStatus.assigned ||
                  delivery.status == DeliveryTaskStatus.pickedUp) ...[
                const SizedBox(height: AppSpacing.md),
                OperationalMessageComposerCard(orderId: delivery.id),
              ],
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
                requiresPriceConfirmation
                    ? 'Confirma el precio antes del retiro en local'
                    : action.nextStepLabel,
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
              onPressed:
                  !action.isEnabled || isBusy || requiresPriceConfirmation
                  ? null
                  : () {
                      final notifier = ref.read(
                        courierDashboardViewModelProvider.notifier,
                      );
                      notifier.advanceDelivery(delivery);
                    },
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
              ),
              child: isBusy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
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

  Future<void> _showPriceDialog(
    BuildContext context,
    WidgetRef ref,
    DeliveryTask delivery,
  ) async {
    final total = await showDialog<double>(
      context: context,
      builder: (dialogContext) => _CustomDeliveryPriceDialog(
        currency: delivery.currency,
        initialTotal: delivery.finalTotal,
      ),
    );
    if (total == null || !context.mounted) return;
    await ref
        .read(courierDashboardViewModelProvider.notifier)
        .confirmCustomPrice(delivery, total);
  }

  Future<void> _showEstimatedDeliveryPicker(
    BuildContext context,
    WidgetRef ref,
    DeliveryTask delivery,
  ) async {
    final now = toBusinessTime(DateTime.now());
    final currentEstimate = delivery.estimatedDeliveryAt == null
        ? null
        : toBusinessTime(delivery.estimatedDeliveryAt!);
    final initial = currentEstimate != null && currentEstimate.isAfter(now)
        ? currentEstimate
        : now.add(const Duration(minutes: 30));
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
      helpText: 'Fecha estimada de entrega',
    );
    if (selectedDate == null || !context.mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Hora estimada de entrega',
    );
    if (selectedTime == null || !context.mounted) return;

    final selected = businessTimeToUtc(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
    if (!selected.isAfter(DateTime.now().toUtc())) {
      AppToast.show(
        context,
        message: 'Selecciona una fecha y hora futuras.',
        type: AppToastType.error,
      );
      return;
    }
    await ref
        .read(courierDashboardViewModelProvider.notifier)
        .updateEstimatedDelivery(delivery, selected);
  }

  Future<void> _openGoogleMaps(
    BuildContext context,
    WidgetRef ref, {
    required DeliveryTask delivery,
    required DeviceLocationResult? courierLocation,
  }) async {
    final originLatitude = delivery.isCustom
        ? delivery.pickup.latitude
        : courierLocation?.latitude;
    final originLongitude = delivery.isCustom
        ? delivery.pickup.longitude
        : courierLocation?.longitude;
    final destinationLatitude = delivery.dropoff.latitude;
    final destinationLongitude = delivery.dropoff.longitude;
    final hasValidDestination = _areValidCoordinates(
      destinationLatitude,
      destinationLongitude,
    );
    final hasValidCustomOrigin = _areValidCoordinates(
      originLatitude,
      originLongitude,
    );
    if (!hasValidDestination || (delivery.isCustom && !hasValidCustomOrigin)) {
      AppToast.show(
        context,
        message: delivery.isCustom
            ? 'Este pedido no tiene coordenadas válidas para el lugar de compra y el lugar de entrega.'
            : 'Este pedido no tiene coordenadas válidas para abrir la ruta.',
        type: AppToastType.error,
      );
      return;
    }

    try {
      final wasOpened = await ref
          .read(externalMapLauncherProvider)
          .openDirections(
            originLatitude: originLatitude,
            originLongitude: originLongitude,
            destinationLatitude: destinationLatitude!,
            destinationLongitude: destinationLongitude!,
          );
      if (!wasOpened && context.mounted) {
        AppToast.show(
          context,
          message: 'No pudimos abrir Google Maps en este dispositivo.',
          type: AppToastType.error,
        );
      }
    } catch (_) {
      if (!context.mounted) return;
      AppToast.show(
        context,
        message: 'No pudimos abrir Google Maps en este dispositivo.',
        type: AppToastType.error,
      );
    }
  }
}

class _EstimatedDeliveryCard extends StatelessWidget {
  const _EstimatedDeliveryCard({
    required this.delivery,
    required this.isBusy,
    required this.onEdit,
  });

  final DeliveryTask delivery;
  final bool isBusy;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estimate = delivery.estimatedDeliveryAt;
    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Row(
          children: [
            Icon(
              Icons.event_available_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Entrega estimada del pedido',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    estimate == null
                        ? 'Sin hora estimada'
                        : formatEstimatedDeliveryAt(estimate),
                    key: const ValueKey('estimated_delivery_value'),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            if (onEdit != null)
              IconButton(
                key: const ValueKey('edit_estimated_delivery_button'),
                tooltip: 'Cambiar fecha y hora estimadas',
                onPressed: isBusy ? null : onEdit,
                icon: const Icon(Icons.edit_calendar_outlined),
              ),
          ],
        ),
      ),
    );
  }
}

class _CustomDeliveryPriceDialog extends StatefulWidget {
  const _CustomDeliveryPriceDialog({
    required this.currency,
    required this.initialTotal,
  });

  final String currency;
  final double? initialTotal;

  @override
  State<_CustomDeliveryPriceDialog> createState() =>
      _CustomDeliveryPriceDialogState();
}

class _CustomDeliveryPriceDialogState
    extends State<_CustomDeliveryPriceDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialTotal?.toStringAsFixed(0) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirmar precio final'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const ValueKey('custom_delivery_final_price'),
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                'Precio total (${CurrencyFormatter.displayName(widget.currency)})',
            helperText: 'Incluye el producto y los cargos acordados.',
          ),
          validator: (value) {
            final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
            if (parsed == null || parsed <= 0) {
              return 'Ingresa un importe válido.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('confirm_custom_delivery_price'),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.of(
              context,
            ).pop(double.parse(_controller.text.replaceAll(',', '.')));
          },
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}

class _CustomDeliveryCard extends StatelessWidget {
  const _CustomDeliveryCard({
    required this.delivery,
    required this.isBusy,
    required this.onConfirmPrice,
  });

  final DeliveryTask delivery;
  final bool isBusy;
  final VoidCallback onConfirmPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estimate = delivery.estimatedDeliveryCost;
    final finalTotal = delivery.finalTotal;
    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.edit_note_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text('Pedido libre', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              delivery.productDescription ?? 'Sin descripción del producto.',
              style: theme.textTheme.bodyLarge,
            ),
            if (delivery.contactPhone != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Contacto: ${delivery.contactPhone}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (estimate != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Costo de entrega estimado: ${_formatMoney(estimate, delivery.currency)}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              delivery.isPriceConfirmed && finalTotal != null
                  ? 'Precio confirmado: ${_formatMoney(finalTotal, delivery.currency)}'
                  : 'Precio final pendiente de confirmación',
              style: theme.textTheme.titleSmall?.copyWith(
                color: delivery.isPriceConfirmed
                    ? theme.colorScheme.tertiary
                    : theme.colorScheme.primary,
              ),
            ),
            if (!delivery.isPriceConfirmed &&
                delivery.status == DeliveryTaskStatus.assigned) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                key: const ValueKey('open_custom_delivery_price_dialog'),
                onPressed: isBusy ? null : onConfirmPrice,
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Confirmar precio'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CurrentStatusCard extends StatelessWidget {
  const _CurrentStatusCard({required this.delivery});

  final DeliveryTask delivery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final presentation = DeliveryStatusPresenter.presentation(
      delivery.status,
      rawStatus: delivery.rawStatus,
    );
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
                    presentation.message,
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            DeliveryStatusChip(
              status: delivery.status,
              rawStatus: delivery.rawStatus,
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryMapCard extends StatelessWidget {
  const _DeliveryMapCard({
    required this.delivery,
    required this.courierLocation,
    required this.isCourierLocationLoading,
    required this.courierLocationError,
    required this.onRetryCourierLocation,
    required this.onOpenGoogleMaps,
  });

  final DeliveryTask delivery;
  final DeviceLocationResult? courierLocation;
  final bool isCourierLocationLoading;
  final Object? courierLocationError;
  final VoidCallback onRetryCourierLocation;
  final VoidCallback onOpenGoogleMaps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasPickupLocation = _areValidCoordinates(
      delivery.pickup.latitude,
      delivery.pickup.longitude,
    );
    final hasDropoffLocation = _areValidCoordinates(
      delivery.dropoff.latitude,
      delivery.dropoff.longitude,
    );
    final hasCourierLocation =
        courierLocation != null &&
        _areValidCoordinates(
          courierLocation!.latitude,
          courierLocation!.longitude,
        );
    final hasOriginLocation = delivery.isCustom
        ? hasPickupLocation
        : hasCourierLocation;
    final hasAnyMapLocation = hasOriginLocation || hasDropoffLocation;
    final canOpenGoogleMaps = delivery.isCustom
        ? hasPickupLocation && hasDropoffLocation
        : hasDropoffLocation;

    return Card(
      key: const ValueKey('delivery_map_card'),
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.map_outlined, color: scheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Text('Mapa de entrega', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (hasAnyMapLocation) ...[
              CourierDeliveryMap(
                courierLocation: courierLocation,
                pickupLocation: delivery.pickup,
                dropoffLocation: delivery.dropoff,
                isCustom: delivery.isCustom,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.sm,
                children: [
                  if (hasOriginLocation)
                    _MapLegendItem(
                      icon: delivery.isCustom
                          ? Icons.looks_one_outlined
                          : Icons.delivery_dining_rounded,
                      color: scheme.primary,
                      label: delivery.isCustom
                          ? 'Lugar de compra'
                          : 'Tu ubicación',
                    ),
                  if (hasDropoffLocation)
                    _MapLegendItem(
                      icon: delivery.isCustom
                          ? Icons.looks_two_outlined
                          : Icons.person_pin_circle_rounded,
                      color: scheme.tertiary,
                      label: delivery.isCustom ? 'Lugar de entrega' : 'Cliente',
                    ),
                ],
              ),
            ] else
              Text(
                'No hay coordenadas disponibles para mostrar el mapa.',
                style: theme.textTheme.bodyMedium,
              ),
            if (!delivery.isCustom && isCourierLocationLoading) ...[
              const SizedBox(height: AppSpacing.md),
              const Row(
                children: [
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text('Obteniendo tu ubicación...')),
                ],
              ),
            ] else if (!delivery.isCustom && courierLocationError != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _locationErrorMessage(courierLocationError!),
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                key: const ValueKey('courier_map_location_retry_button'),
                onPressed: onRetryCourierLocation,
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('Reintentar ubicación'),
              ),
            ],
            if (delivery.isCustom &&
                (!hasPickupLocation || !hasDropoffLocation)) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'El pedido debe incluir coordenadas válidas para el lugar de compra y el lugar de entrega.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ] else if (!delivery.isCustom && !hasDropoffLocation) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'El pedido no incluye las coordenadas del cliente.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('open_google_maps_button'),
                onPressed: canOpenGoogleMaps ? onOpenGoogleMaps : null,
                icon: const Icon(Icons.directions_outlined),
                label: Text(
                  delivery.isCustom
                      ? 'Ver ruta en Google Maps'
                      : 'Abrir con Google Maps',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapLegendItem extends StatelessWidget {
  const _MapLegendItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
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
              role: delivery.isCustom ? 'Lugar de compra' : AppCopy.pickup,
              location: delivery.pickup,
            ),
            const SizedBox(height: AppSpacing.md),
            _RoutePoint(
              icon: Icons.person_pin_circle_outlined,
              title: delivery.customerName,
              role: delivery.isCustom ? 'Lugar de entrega' : 'Cliente',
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
    final steps = <String>[
      DeliveryStatusPresenter.label(DeliveryTaskStatus.assigned),
      DeliveryStatusPresenter.label(DeliveryTaskStatus.pickedUp),
      DeliveryStatusPresenter.label(DeliveryTaskStatus.delivered),
    ];
    final progressIndex = _timelineProgressIndex(status);
    final currentIndex = _timelineCurrentIndex(status);

    return Card(
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Seguimiento', style: Theme.of(context).textTheme.titleSmall),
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
                  icon: delivery.isCustom
                      ? Icons.edit_note_outlined
                      : Icons.inventory_2_outlined,
                  label: delivery.isCustom
                      ? 'Pedido libre'
                      : AppCopy.articleCount(delivery.itemsCount),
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
            Text(
              'Notas del cliente o comercio',
              style: theme.textTheme.titleSmall,
            ),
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
    required this.isEnabled,
  });

  final String leadingLabel;
  final String nextStepLabel;
  final String buttonLabel;
  final bool isEnabled;

  static _DeliverySheetAction forStatus(
    DeliveryTaskStatus status, {
    String? rawStatus,
  }) {
    if (rawStatus != null &&
        !DeliveryStatusPresenter.isKnownRawStatus(rawStatus)) {
      return const _DeliverySheetAction(
        leadingLabel: 'Actualización',
        nextStepLabel: 'Revisa los detalles de la entrega',
        buttonLabel: 'Sin acciones disponibles',
        isEnabled: false,
      );
    }
    switch (status) {
      case DeliveryTaskStatus.placed:
        return const _DeliverySheetAction(
          leadingLabel: 'Estado',
          nextStepLabel: 'Pedido realizado',
          buttonLabel: 'Pendiente de asignación',
          isEnabled: false,
        );
      case DeliveryTaskStatus.confirmed:
        return const _DeliverySheetAction(
          leadingLabel: 'Estado',
          nextStepLabel: 'Pedido confirmado',
          buttonLabel: 'Pendiente de asignación',
          isEnabled: false,
        );
      case DeliveryTaskStatus.assigned:
        return const _DeliverySheetAction(
          leadingLabel: 'Próximo paso',
          nextStepLabel: 'Confirmar retiro en local e iniciar el recorrido',
          buttonLabel: 'Iniciar entrega',
          isEnabled: true,
        );
      case DeliveryTaskStatus.pickedUp:
        return const _DeliverySheetAction(
          leadingLabel: 'Próximo paso',
          nextStepLabel: 'Confirmación del cliente',
          buttonLabel: 'Confirmar entrega',
          isEnabled: true,
        );
      case DeliveryTaskStatus.delivered:
        return const _DeliverySheetAction(
          leadingLabel: 'Estado',
          nextStepLabel: 'Entrega completada',
          buttonLabel: 'Entregada',
          isEnabled: false,
        );
      case DeliveryTaskStatus.canceled:
        return const _DeliverySheetAction(
          leadingLabel: 'Estado',
          nextStepLabel: 'Entrega cancelada',
          buttonLabel: 'Cancelada',
          isEnabled: false,
        );
    }
  }
}

DeliveryTask? _findDelivery(CourierDashboardSnapshot? snapshot, String id) {
  if (snapshot == null) return null;
  for (final delivery in <DeliveryTask>[
    ...snapshot.assignedDeliveries,
    ...snapshot.completedDeliveries,
    ...snapshot.cancelledDeliveries,
  ]) {
    if (delivery.id == id) return delivery;
  }
  return null;
}

int _timelineProgressIndex(DeliveryTaskStatus status) {
  return orderStatusVisualTimeline(
    fulfillmentType: 'DELIVERY',
  ).indexOf(status.apiValue);
}

int _timelineCurrentIndex(DeliveryTaskStatus status) {
  if (status == DeliveryTaskStatus.canceled) return -1;
  final progressIndex = _timelineProgressIndex(status);
  return progressIndex < 0 ? 0 : progressIndex;
}

String _coordinatesLabel(DeliveryLocation location) {
  final latitude = location.latitude;
  final longitude = location.longitude;
  if (latitude == null || longitude == null) return 'Sin coordenadas';
  return '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

DeviceLocationResult? _latestLocation(
  DeviceLocationResult? first,
  DeviceLocationResult? second,
) {
  if (first == null) return second;
  if (second == null) return first;
  return second.capturedAt.isAfter(first.capturedAt) ? second : first;
}

bool _areValidCoordinates(double? latitude, double? longitude) {
  return latitude != null &&
      longitude != null &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

String _locationErrorMessage(Object error) {
  if (error is DeviceLocationException) return error.message;
  return 'No pudimos obtener tu ubicación actual.';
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

/// Top bar status of deliveries saved on the phone: how many are waiting and
/// whether there is signal. Opens the list with a manual retry.
class _SyncStatusButton extends StatelessWidget {
  const _SyncStatusButton({required this.attention});

  final LogisticsAttention attention;

  @override
  Widget build(BuildContext context) {
    final count = attention.pendingSync;
    final label = attention.syncFailing ? 'Sin conexión' : 'Enviando';
    return Semantics(
      liveRegion: true,
      label:
          '$label. $count ${count == 1 ? 'entrega guardada' : 'entregas guardadas'} sin enviar',
      excludeSemantics: true,
      child: TextButton.icon(
        key: const ValueKey('sync_status_button'),
        onPressed: () => showPendingSyncSheet(context),
        icon: Icon(
          attention.syncFailing
              ? Icons.cloud_off_outlined
              : Icons.cloud_upload_outlined,
        ),
        label: Text('$count sin enviar'),
      ),
    );
  }
}
