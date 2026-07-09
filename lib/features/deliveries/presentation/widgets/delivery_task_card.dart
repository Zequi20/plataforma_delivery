import 'package:flutter/material.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final money = _formatMoney(delivery.earningsAmount, delivery.currency);
    final eta = _formatEta(delivery.estimatedDropoffAt);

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
                    label: 'Delivery',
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
                  DeliveryStatusChip(status: delivery.status),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${delivery.itemsCount} items',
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

  String? _formatEta(DateTime? target) {
    if (target == null) return null;
    final minutes = target.difference(DateTime.now()).inMinutes;
    if (minutes <= 0) return null;
    return '~$minutes min';
  }

  String? _formatMoney(double? amount, String currency) {
    if (amount == null) return null;
    if (currency.toUpperCase() == 'PYG') {
      return CurrencyFormatter.formatGuarani(amount);
    }
    return '${currency.toUpperCase()} ${amount.toStringAsFixed(2)}';
  }
}

class _MerchantAvatar extends StatelessWidget {
  const _MerchantAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: scheme.surfaceContainerHighest,
      ),
      child: Icon(_iconFor(name), color: scheme.onSurfaceVariant, size: 26),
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
