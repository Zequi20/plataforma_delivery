import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../domain/entities/operational_message.dart';
import '../viewmodels/operational_message_composer_viewmodel.dart';
import 'operational_message_character_counter.dart';
import 'operational_message_selector.dart';

class OperationalMessageComposerCard extends ConsumerWidget {
  const OperationalMessageComposerCard({
    super.key,
    required this.orderId,
    this.enabled = true,
  });

  final String orderId;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(operationalMessageComposerProvider(orderId));
    final notifier = ref.read(
      operationalMessageComposerProvider(orderId).notifier,
    );
    final selectedType = state.selectedType;
    final isEnabled = enabled && !state.isSending;

    return Card(
      key: const ValueKey('operational_message_composer_card'),
      child: Padding(
        padding: AppInsets.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Avisar al cliente',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Envía una actualización vinculada exclusivamente a este pedido.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            OperationalMessageSelector(
              selectedType: selectedType,
              enabled: isEnabled,
              onChanged: notifier.selectType,
            ),
            if (selectedType == OperationalMessageType.other) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey('operational_message_text_field'),
                enabled: isEnabled,
                maxLength: 300,
                minLines: 2,
                maxLines: 4,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Escribe el mensaje',
                  hintText: 'Cuéntale al cliente qué ocurre',
                  alignLabelWithHint: true,
                ),
                onChanged: notifier.updateText,
                buildCounter:
                    (
                      context, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) {
                      return OperationalMessageCharacterCounter(
                        text: state.text,
                        maxLength: maxLength ?? 300,
                      );
                    },
              ),
            ],
            if (state.failure != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                liveRegion: true,
                child: Text(
                  state.failure!.message,
                  key: const ValueKey('operational_message_error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            if (state.sendStatus == OperationalMessageSendStatus.success) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                liveRegion: true,
                child: Text(
                  'Mensaje enviado al cliente.',
                  key: const ValueKey('operational_message_success'),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('operational_message_send_button'),
                onPressed: state.canSubmit && isEnabled
                    ? () => _confirmAndSend(context, notifier, state)
                    : null,
                icon: state.isSending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(state.isSending ? 'Enviando…' : 'Enviar mensaje'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmAndSend(
    BuildContext context,
    OperationalMessageComposerViewModel notifier,
    OperationalMessageComposerState state,
  ) async {
    final type = state.selectedType;
    if (type == null) return;
    final text = type.requiresText ? state.text.trim() : type.label;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Enviar este mensaje?'),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('operational_message_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await notifier.send();
  }
}
