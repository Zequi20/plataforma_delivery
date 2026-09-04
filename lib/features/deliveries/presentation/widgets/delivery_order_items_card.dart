import 'package:flutter/material.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/delivery_item.dart';
import '../../domain/entities/delivery_task.dart';

class DeliveryOrderItemsCard extends StatelessWidget {
  const DeliveryOrderItemsCard({
    super.key,
    required this.delivery,
    this.cardKey = const ValueKey('delivery_order_items_card'),
    this.totalKey = const ValueKey('delivery_order_total'),
  });

  final DeliveryTask delivery;
  final Key cardKey;
  final Key totalKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = delivery.items;
    final total = delivery.finalTotal;

    return Card(
      key: cardKey,
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.receipt_long_outlined, color: scheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Productos del pedido',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (items.isEmpty)
              Text(
                'No hay productos detallados en este pedido.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              for (var index = 0; index < items.length; index++) ...[
                _OrderItemRow(item: items[index], currency: delivery.currency),
                if (index != items.length - 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                    child: Divider(height: 1, color: scheme.outlineVariant),
                  ),
              ],
            Padding(
              padding: EdgeInsets.only(top: items.isEmpty ? 12 : 16),
              child: Divider(height: 1, color: scheme.outlineVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total del pedido',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  total == null
                      ? 'No disponible'
                      : _formatMoney(total, delivery.currency),
                  key: totalKey,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: total == null ? scheme.onSurfaceVariant : null,
                    fontWeight: FontWeight.w700,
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

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({required this.item, required this.currency});

  final DeliveryItem item;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sku = item.sku?.trim();
    final subtotal = item.unitPrice * item.quantity;
    final formattedUnitPrice = _formatMoney(item.unitPrice, currency);
    final formattedSubtotal = _formatMoney(subtotal, currency);
    final semanticParts = <String>[
      item.name,
      if (sku != null && sku.isNotEmpty) 'SKU $sku',
      'cantidad ${item.quantity}',
      'precio unitario $formattedUnitPrice',
      'subtotal $formattedSubtotal',
    ];

    return Semantics(
      label: semanticParts.join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.name,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            children: [
              _OrderItemAmount(
                label: 'Cantidad',
                value: '${item.quantity}',
                emphasized: true,
              ),
              _OrderItemAmount(
                label: 'Precio unitario',
                value: formattedUnitPrice,
              ),
              _OrderItemAmount(label: 'Subtotal', value: formattedSubtotal),
            ],
          ),
          if (sku != null && sku.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'SKU: $sku',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderItemAmount extends StatelessWidget {
  const _OrderItemAmount({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: emphasized
              ? theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)
              : theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}

String _formatMoney(num amount, String currency) {
  if (currency.toUpperCase() == 'PYG') {
    return CurrencyFormatter.formatGuarani(amount);
  }
  return '${currency.toUpperCase()} ${amount.toStringAsFixed(2)}';
}
