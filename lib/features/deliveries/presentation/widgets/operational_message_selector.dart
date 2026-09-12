import 'package:flutter/material.dart';

import '../../domain/entities/operational_message.dart';

class OperationalMessageSelector extends StatelessWidget {
  const OperationalMessageSelector({
    super.key,
    required this.selectedType,
    required this.onChanged,
    this.enabled = true,
  });

  final OperationalMessageType? selectedType;
  final ValueChanged<OperationalMessageType> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Mensajes predefinidos',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in OperationalMessageType.values)
            ChoiceChip(
              key: ValueKey('operational_message_type_${type.apiValue}'),
              label: Text(type.label),
              selected: selectedType == type,
              onSelected: enabled ? (_) => onChanged(type) : null,
            ),
        ],
      ),
    );
  }
}
