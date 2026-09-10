import 'package:flutter/material.dart';

import '../../../../core/ui/app_copy.dart';
import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/estimated_delivery_formatter.dart';
import '../../../../core/widgets/app_pill.dart';
import '../../domain/entities/delivery_task.dart';
import 'delivery_status_chip.dart';

class DeliveryTaskCard extends StatelessWidget {
  const DeliveryTaskCard({
    super.key,
    required this.delivery,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.onOpenDetails,
    this.isBusy = false,
    this.compact = false,
  });

  final DeliveryTask delivery;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onOpenDetails;
  final bool isBusy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact && primaryActionLabel == null && onPrimaryAction == null) {
      return _CompactDeliveryTaskCard(
        delivery: delivery,
        onOpenDetails: onOpenDetails,
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final money = _formatDeliveryMoney(
      delivery.earningsAmount,
      delivery.currency,
    );
    final eta = delivery.estimatedDeliveryAt == null
        ? null
        : formatEstimatedDeliveryAt(delivery.estimatedDeliveryAt!);

    return Card(
      child: InkWell(
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        child: Padding(
          padding: AppInsets.cardCompact,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _MerchantAvatar(name: delivery.merchantName),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          delivery.merchantName,
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pedido ${delivery.code}',
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (onOpenDetails != null)
                    IconButton(
                      tooltip: 'Abrir detalle',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 36,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: onOpenDetails,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      delivery.dropoff.address,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  const AppIconLabelPill(
                    icon: Icons.delivery_dining_rounded,
                    label: AppCopy.homeDelivery,
                    padding: AppInsets.pillCompact,
                  ),
                  if (eta != null)
                    AppIconLabelPill(
                      icon: Icons.schedule_outlined,
                      label: eta,
                      padding: AppInsets.pillCompact,
                    ),
                  if (delivery.distanceKm != null)
                    AppIconLabelPill(
                      icon: Icons.route_outlined,
                      label: '${delivery.distanceKm!.toStringAsFixed(1)} km',
                      padding: AppInsets.pillCompact,
                    ),
                  DeliveryStatusChip(
                    status: delivery.status,
                    rawStatus: delivery.rawStatus,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      delivery.isCustom
                          ? 'Pedido libre'
                          : AppCopy.articleCount(delivery.itemsCount),
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (money != null) ...[
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      money,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ],
                ],
              ),
              if (primaryActionLabel != null && onPrimaryAction != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: isBusy ? null : onPrimaryAction,
                    child: isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(primaryActionLabel!),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactDeliveryTaskCard extends StatelessWidget {
  const _CompactDeliveryTaskCard({
    required this.delivery,
    required this.onOpenDetails,
  });

  final DeliveryTask delivery;
  final VoidCallback? onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final money = _formatDeliveryMoney(
      delivery.earningsAmount,
      delivery.currency,
    );
    final eta = delivery.estimatedDeliveryAt == null
        ? null
        : formatEstimatedDeliveryAt(delivery.estimatedDeliveryAt!);
    final distance = delivery.distanceKm == null
        ? null
        : '${delivery.distanceKm!.toStringAsFixed(1)} km';
    final secondaryMeta = eta ?? distance;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _MerchantAvatar(
                name: delivery.merchantName,
                size: 40,
                iconSize: 22,
                radius: 12,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            delivery.merchantName,
                            style: theme.textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          flex: 2,
                          child: DeliveryStatusChip(
                            status: delivery.status,
                            rawStatus: delivery.rawStatus,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Pedido ${delivery.code} - ${delivery.customerName}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            delivery.dropoff.address,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          flex: 2,
                          child: _CompactDeliveryMeta(
                            icon: delivery.isCustom
                                ? Icons.edit_note_outlined
                                : Icons.inventory_2_outlined,
                            label: delivery.isCustom
                                ? 'Pedido libre'
                                : AppCopy.articleCount(delivery.itemsCount),
                          ),
                        ),
                        if (secondaryMeta != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            flex: 2,
                            child: _CompactDeliveryMeta(
                              icon: eta == null
                                  ? Icons.route_outlined
                                  : Icons.schedule_outlined,
                              label: secondaryMeta,
                            ),
                          ),
                        ],
                        if (money != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            flex: 2,
                            child: _CompactDeliveryMeta(
                              icon: Icons.payments_outlined,
                              label: money,
                              color: scheme.primary,
                              emphasized: true,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (onOpenDetails != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactDeliveryMeta extends StatelessWidget {
  const _CompactDeliveryMeta({
    required this.icon,
    required this.label,
    this.color,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foregroundColor = color ?? theme.colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: foregroundColor),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foregroundColor,
              fontWeight: emphasized ? FontWeight.w700 : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _MerchantAvatar extends StatelessWidget {
  const _MerchantAvatar({
    required this.name,
    this.size = 48,
    this.iconSize = 26,
    this.radius = 14,
  });

  final String name;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: scheme.surfaceContainerHighest,
      ),
      child: Icon(
        _iconFor(name),
        color: scheme.onSurfaceVariant,
        size: iconSize,
      ),
    );
  }

  IconData _iconFor(String value) {
    final normalized = value.toLowerCase();
    if (normalized.contains('farmacia')) return Icons.local_pharmacy_outlined;
    if (normalized.contains('mercado')) return Icons.shopping_bag_outlined;
    if (normalized.contains('pizza') || normalized.contains('cafe')) {
      return Icons.restaurant_outlined;
    }
    return Icons.storefront_rounded;
  }
}

String? _formatDeliveryMoney(double? amount, String currency) {
  if (amount == null) return null;
  if (currency.toUpperCase() == 'PYG') {
    return CurrencyFormatter.formatGuarani(amount);
  }
  return '${currency.toUpperCase()} ${amount.toStringAsFixed(2)}';
}
