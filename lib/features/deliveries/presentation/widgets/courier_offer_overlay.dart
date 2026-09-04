import 'package:flutter/material.dart';

import '../../../../core/ui/app_copy.dart';
import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/courier_offer.dart';
import '../../domain/entities/delivery_task.dart';
import 'delivery_order_items_card.dart';

class CourierOfferOverlay extends StatelessWidget {
  const CourierOfferOverlay({
    super.key,
    required this.offer,
    required this.remainingSeconds,
    required this.isResponding,
    required this.onAccept,
    required this.onReject,
  });

  final CourierOffer offer;
  final int remainingSeconds;
  final bool isResponding;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totalSeconds = offer.responseWindow.inSeconds.clamp(1, 3600);
    final progress = (remainingSeconds / totalSeconds).clamp(0.0, 1.0);
    final order = offer.order;

    return Material(
      key: const ValueKey('courier_offer_overlay'),
      color: scheme.surface.withValues(alpha: 0.98),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: AppInsets.listPage,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nuevo pedido disponible',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Revisa el recorrido antes de responder.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Semantics(
                        liveRegion: true,
                        label: '$remainingSeconds segundos restantes',
                        child: SizedBox.square(
                          dimension: 64,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: progress,
                                strokeWidth: 6,
                                backgroundColor: scheme.surfaceContainerHighest,
                              ),
                              Text(
                                '$remainingSeconds',
                                key: const ValueKey(
                                  'courier_offer_remaining_seconds',
                                ),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: remainingSeconds <= 5
                                      ? scheme.error
                                      : scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Card(
                    child: Padding(
                      padding: AppInsets.card,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${order.code} · ${order.merchantName}',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              if (offer.merchantFavorite)
                                const Chip(label: Text('Favorito')),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _RoutePoint(
                            icon: Icons.storefront_outlined,
                            label: order.isCustom
                                ? 'Lugar de compra'
                                : AppCopy.pickup,
                            value: order.pickup.address,
                          ),
                          const Padding(
                            padding: EdgeInsets.only(left: 11),
                            child: SizedBox(
                              height: 22,
                              child: VerticalDivider(width: 1),
                            ),
                          ),
                          _RoutePoint(
                            icon: Icons.location_on_outlined,
                            label: order.isCustom
                                ? 'Lugar de entrega'
                                : AppCopy.homeDelivery,
                            value: order.dropoff.address,
                          ),
                          const Divider(height: 32),
                          Wrap(
                            spacing: AppSpacing.xl,
                            runSpacing: AppSpacing.sm,
                            children: [
                              _OfferFact(
                                label: 'Artículos',
                                value: '${order.itemsCount}',
                              ),
                              if (order.distanceKm != null)
                                _OfferFact(
                                  label: 'Distancia',
                                  value:
                                      '${order.distanceKm!.toStringAsFixed(1)} km',
                                ),
                              if (order.earningsAmount != null)
                                _OfferFact(
                                  label: 'Ganancia',
                                  value: CurrencyFormatter.formatGuarani(
                                    order.earningsAmount!,
                                  ),
                                ),
                              if (order.isCustom &&
                                  order.estimatedDeliveryCost != null)
                                _OfferFact(
                                  label: 'Costo de entrega estimado',
                                  value: CurrencyFormatter.formatGuarani(
                                    order.estimatedDeliveryCost!,
                                  ),
                                ),
                              if (order.isCustom)
                                _OfferFact(
                                  label: 'Total del pedido',
                                  value: _customOrderTotal(order),
                                ),
                            ],
                          ),
                          if (order.isCustom &&
                              order.productDescription?.trim().isNotEmpty ==
                                  true) ...[
                            const Divider(height: 32),
                            Text('Encargo', style: theme.textTheme.labelMedium),
                            const SizedBox(height: AppSpacing.xs),
                            Text(order.productDescription!),
                          ],
                          if (order.notes?.trim().isNotEmpty == true) ...[
                            const Divider(height: 32),
                            Text('Notas', style: theme.textTheme.labelMedium),
                            const SizedBox(height: AppSpacing.xs),
                            Text(order.notes!),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!order.isCustom) ...[
                    const SizedBox(height: AppSpacing.lg),
                    DeliveryOrderItemsCard(
                      delivery: order,
                      cardKey: const ValueKey('courier_offer_order_items_card'),
                      totalKey: const ValueKey('courier_offer_order_total'),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('reject_courier_offer_button'),
                          onPressed: isResponding ? null : onReject,
                          child: const Text('Rechazar'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('accept_courier_offer_button'),
                          onPressed: isResponding ? null : onAccept,
                          child: isResponding
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Aceptar pedido'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Si no respondes a tiempo, el pedido se ofrecerá automáticamente al siguiente repartidor.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _customOrderTotal(DeliveryTask order) {
    if (!order.isPriceConfirmed) return 'Pendiente de confirmación';
    final total = order.finalTotal;
    if (total == null) return 'No disponible';
    return CurrencyFormatter.formatGuarani(total);
  }
}

class _RoutePoint extends StatelessWidget {
  const _RoutePoint({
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 2),
              Text(value, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

class _OfferFact extends StatelessWidget {
  const _OfferFact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelMedium),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}
