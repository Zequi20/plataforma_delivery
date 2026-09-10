import 'package:flutter/material.dart';

import '../../../../core/widgets/app_pill.dart';
import '../../domain/entities/delivery_task_status.dart';
import '../utils/delivery_status_presenter.dart';

class DeliveryStatusChip extends StatelessWidget {
  const DeliveryStatusChip({super.key, required this.status, this.rawStatus});

  final DeliveryTaskStatus status;
  final String? rawStatus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = _colorsFor(scheme);
    return AppPill(
      color: colors.background,
      borderColor: colors.border,
      child: Text(
        DeliveryStatusPresenter.label(status, rawStatus: rawStatus),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: colors.foreground,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  _StatusColors _colorsFor(ColorScheme scheme) {
    if (rawStatus != null &&
        !DeliveryStatusPresenter.isKnownRawStatus(rawStatus!)) {
      return _StatusColors(
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurfaceVariant,
        border: scheme.outlineVariant,
      );
    }
    switch (status) {
      case DeliveryTaskStatus.placed:
      case DeliveryTaskStatus.confirmed:
        return _StatusColors(
          background: scheme.secondaryContainer,
          foreground: scheme.onSecondaryContainer,
          border: scheme.secondary.withValues(alpha: 0.22),
        );
      case DeliveryTaskStatus.assigned:
      case DeliveryTaskStatus.pickedUp:
        return _StatusColors(
          background: scheme.primaryContainer,
          foreground: scheme.onPrimaryContainer,
          border: scheme.primary.withValues(alpha: 0.22),
        );
      case DeliveryTaskStatus.delivered:
        return _StatusColors(
          background: scheme.tertiaryContainer,
          foreground: scheme.onTertiaryContainer,
          border: scheme.tertiary.withValues(alpha: 0.22),
        );
      case DeliveryTaskStatus.canceled:
        return _StatusColors(
          background: scheme.errorContainer,
          foreground: scheme.onErrorContainer,
          border: scheme.error.withValues(alpha: 0.22),
        );
    }
  }
}

class _StatusColors {
  const _StatusColors({
    required this.background,
    required this.foreground,
    required this.border,
  });

  final Color background;
  final Color foreground;
  final Color border;
}
