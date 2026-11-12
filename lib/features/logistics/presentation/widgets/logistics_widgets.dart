import 'package:flutter/material.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_pill.dart';
import '../../domain/entities/logistics_models.dart';
import 'logistics_ui.dart';

String formatGs(int amount) => CurrencyFormatter.formatGuarani(amount);

/// A cash difference in words, never with a bare sign. [difference] is
/// collected minus what had to be collected for the delivered guides.
String describeMoneyDifference(int difference) {
  if (difference == 0) return 'Sin diferencia';
  return difference < 0
      ? 'Faltan ${formatGs(-difference)}'
      : 'Sobran ${formatGs(difference)}';
}

/// Business dates come as "2026-11-12"; shown as "12/11/2026".
String formatBusinessDate(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  return match == null
      ? value
      : '${match.group(3)}/${match.group(2)}/${match.group(1)}';
}

class ShipmentStatusPill extends StatelessWidget {
  const ShipmentStatusPill({super.key, required this.shipment});

  final LogisticsShipment shipment;

  @override
  Widget build(BuildContext context) {
    final (tone, icon) = shipment.pendingSync
        ? (LogisticsTone.sync, Icons.cloud_upload_outlined)
        : shipmentStatusVisual(shipment.status);
    final (background, foreground) = toneColors(context, tone);
    return AppPill(
      color: background,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Text(
            shipment.pendingSync
                ? '${shipment.status.label} · sin enviar'
                : shipment.status.label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

class LogisticsMetric extends StatelessWidget {
  const LogisticsMetric({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: theme.textTheme.titleMedium),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class LogisticsBanner extends StatelessWidget {
  const LogisticsBanner({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isWarning = false,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = isWarning
        ? scheme.errorContainer
        : scheme.secondaryContainer;
    final foreground = isWarning
        ? scheme.onErrorContainer
        : scheme.onSecondaryContainer;
    return Card(
      color: background,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(icon, color: foreground),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(message, style: TextStyle(color: foreground)),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}

/// Result of the "Entregado" dialog.
class DeliveryInput {
  const DeliveryInput({required this.amount, this.note});

  final int amount;
  final String? note;
}

/// Asks how much cash was received; a different amount needs a note.
Future<DeliveryInput?> showDeliveryDialog(
  BuildContext context,
  LogisticsShipment shipment,
) {
  return showDialog<DeliveryInput>(
    context: context,
    builder: (context) => _DeliveryDialog(shipment: shipment),
  );
}

class _DeliveryDialog extends StatefulWidget {
  const _DeliveryDialog({required this.shipment});

  final LogisticsShipment shipment;

  @override
  State<_DeliveryDialog> createState() => _DeliveryDialogState();
}

class _DeliveryDialogState extends State<_DeliveryDialog> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.shipment.amountStillOwed.toString(),
  );
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int? get _parsedAmount =>
      int.tryParse(_amount.text.replaceAll(RegExp(r'[^0-9]'), ''));

  @override
  Widget build(BuildContext context) {
    final owed = widget.shipment.amountStillOwed;
    final collects = widget.shipment.amountToCollect > 0;
    final amount = _parsedAmount ?? 0;
    final differs = collects && amount != owed;
    final canSave =
        !collects ||
        (_parsedAmount != null && (!differs || _note.text.trim().isNotEmpty));

    return AlertDialog(
      title: Text('Entregar guía ${widget.shipment.trackingNumber}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (collects) ...[
              Text('A cobrar: ${formatGs(owed)}'),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey('delivery_amount_field'),
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Efectivo recibido (₲)',
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (differs) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  amount == 0
                      ? 'No te pagó: queda entregada con ${formatGs(owed)} por cobrar.'
                      : 'El monto no coincide: explicá por qué.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ] else
              const Text('Esta guía no tiene importe a cobrar.'),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const ValueKey('delivery_note_field'),
              controller: _note,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: differs ? 'Nota (obligatoria)' : 'Nota (opcional)',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('delivery_confirm_button'),
          onPressed: canSave
              ? () => Navigator.of(context).pop(
                  DeliveryInput(
                    amount: collects ? amount : 0,
                    note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                  ),
                )
              : null,
          child: const Text('Confirmar entrega'),
        ),
      ],
    );
  }
}

class FailureInput {
  const FailureInput({required this.reason, this.note});

  final String reason;
  final String? note;
}

Future<FailureInput?> showFailureDialog(
  BuildContext context,
  LogisticsShipment shipment,
  List<FailureReason> reasons,
) {
  return showDialog<FailureInput>(
    context: context,
    builder: (context) => _FailureDialog(shipment: shipment, reasons: reasons),
  );
}

class _FailureDialog extends StatefulWidget {
  const _FailureDialog({required this.shipment, required this.reasons});

  final LogisticsShipment shipment;
  final List<FailureReason> reasons;

  @override
  State<_FailureDialog> createState() => _FailureDialogState();
}

class _FailureDialogState extends State<_FailureDialog> {
  FailureReason? _reason;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final needsNote = _reason?.requiresNote ?? false;
    final canSave =
        _reason != null && (!needsNote || _note.text.trim().isNotEmpty);
    return AlertDialog(
      title: Text('No entregada: ${widget.shipment.trackingNumber}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RadioGroup<String>(
              groupValue: _reason?.code,
              onChanged: (code) => setState(() {
                _reason = widget.reasons.firstWhere(
                  (reason) => reason.code == code,
                );
              }),
              child: Column(
                children: [
                  for (final reason in widget.reasons)
                    RadioListTile<String>(
                      key: ValueKey('failure_reason_${reason.code}'),
                      contentPadding: EdgeInsets.zero,
                      value: reason.code,
                      title: Text(reason.label),
                      subtitle: reason.requiresNote
                          ? const Text('Requiere una nota')
                          : null,
                    ),
                ],
              ),
            ),
            TextField(
              key: const ValueKey('failure_note_field'),
              controller: _note,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: needsNote ? 'Nota (obligatoria)' : 'Nota (opcional)',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const ValueKey('failure_confirm_button'),
          onPressed: canSave
              ? () => Navigator.of(context).pop(
                  FailureInput(
                    reason: _reason!.code,
                    note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                  ),
                )
              : null,
          child: const Text('Registrar'),
        ),
      ],
    );
  }
}

Future<String?> showVoidCollectionDialog(
  BuildContext context,
  ShipmentCollection collection,
) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('Anular cobro de ${formatGs(collection.amount)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La guía vuelve a quedar con ${formatGs(collection.amount)} por '
              'cobrar. Después podés registrar el cobro correcto.',
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Motivo (obligatorio)',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: controller.text.trim().length >= 3
                ? () => Navigator.of(context).pop(controller.text.trim())
                : null,
            child: const Text('Anular'),
          ),
        ],
      ),
    ),
  ).whenComplete(controller.dispose);
}
