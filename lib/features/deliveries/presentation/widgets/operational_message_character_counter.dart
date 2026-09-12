import 'package:flutter/material.dart';

class OperationalMessageCharacterCounter extends StatelessWidget {
  const OperationalMessageCharacterCounter({
    super.key,
    required this.text,
    this.maxLength = 300,
  });

  final String text;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final count = text.length;
    final isOver = count > maxLength;
    final isNearLimit = count >= maxLength - 30 && !isOver;
    final color = isOver
        ? Theme.of(context).colorScheme.error
        : isNearLimit
        ? Theme.of(context).colorScheme.tertiary
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Semantics(
      label: '$count de $maxLength caracteres',
      value: isOver ? 'Límite superado' : '$count de $maxLength',
      child: Text(
        '$count/$maxLength',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
      ),
    );
  }
}
