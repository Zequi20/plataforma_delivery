import 'package:flutter/material.dart';

import '../../../../core/ui/app_tokens.dart';
import '../../domain/entities/logistics_models.dart';

/// Visual language of the logistics module, shared in meaning with the merchant
/// portal: every state has text, color and icon, never color alone.
enum LogisticsTone {
  neutral,
  info,
  progress,
  success,
  danger,
  warning,
  sync,
  closed,
}

class _TonePalette {
  const _TonePalette(this.light, this.dark);

  final (Color, Color) light;
  final (Color, Color) dark;
}

const Map<LogisticsTone, _TonePalette> _palette = {
  LogisticsTone.neutral: _TonePalette(
    (Color(0xFFEEF1F5), Color(0xFF3F4B5B)),
    (Color(0xFF26303F), Color(0xFFCDD6E3)),
  ),
  LogisticsTone.info: _TonePalette(
    (Color(0xFFE5EFFF), Color(0xFF0B4FB3)),
    (Color(0xFF13325F), Color(0xFFB7D3FF)),
  ),
  LogisticsTone.progress: _TonePalette(
    (Color(0xFFD9E6FF), Color(0xFF06318A)),
    (Color(0xFF1B3D7A), Color(0xFFD6E4FF)),
  ),
  LogisticsTone.success: _TonePalette(
    (Color(0xFFDCF5E8), Color(0xFF11643A)),
    (Color(0xFF11402A), Color(0xFFA6EEC6)),
  ),
  LogisticsTone.danger: _TonePalette(
    (Color(0xFFFFE2DE), Color(0xFFA1170F)),
    (Color(0xFF5C1611), Color(0xFFFFC7BF)),
  ),
  LogisticsTone.warning: _TonePalette(
    (Color(0xFFFFEAD2), Color(0xFF8A4300)),
    (Color(0xFF5A3105), Color(0xFFFFD2A6)),
  ),
  LogisticsTone.sync: _TonePalette(
    (Color(0xFFFFF3C4), Color(0xFF6D5200)),
    (Color(0xFF4D3D00), Color(0xFFFFE58A)),
  ),
  LogisticsTone.closed: _TonePalette(
    (Color(0xFFDDE1E7), Color(0xFF222B36)),
    (Color(0xFF333B47), Color(0xFFE3E8EF)),
  ),
};

/// Background and foreground of a tone for the current brightness.
(Color, Color) toneColors(BuildContext context, LogisticsTone tone) {
  final palette = _palette[tone]!;
  return Theme.of(context).brightness == Brightness.dark
      ? palette.dark
      : palette.light;
}

/// Tone and icon of each shipment status (same taxonomy as the portal).
(LogisticsTone, IconData) shipmentStatusVisual(ShipmentStatus status) {
  return switch (status) {
    ShipmentStatus.pendingReceipt => (
      LogisticsTone.neutral,
      Icons.inventory_2_outlined,
    ),
    ShipmentStatus.received => (
      LogisticsTone.info,
      Icons.local_shipping_outlined,
    ),
    ShipmentStatus.missing => (LogisticsTone.danger, Icons.report_outlined),
    ShipmentStatus.delivered => (
      LogisticsTone.success,
      Icons.check_circle_outline,
    ),
    ShipmentStatus.failed => (LogisticsTone.danger, Icons.error_outline),
    ShipmentStatus.returnPending => (
      LogisticsTone.warning,
      Icons.keyboard_return,
    ),
  };
}

/// Below this a cash difference is minor (coins, rounding); above it, it needs
/// attention.
const int minorDifference = 1000;

LogisticsTone differenceTone(int difference) {
  if (difference == 0) return LogisticsTone.success;
  return difference.abs() <= minorDifference
      ? LogisticsTone.warning
      : LogisticsTone.danger;
}

IconData toneIcon(LogisticsTone tone) {
  return switch (tone) {
    LogisticsTone.neutral || LogisticsTone.info => Icons.info_outline,
    LogisticsTone.progress => Icons.route_outlined,
    LogisticsTone.success => Icons.check_circle_outline,
    LogisticsTone.danger => Icons.error_outline,
    LogisticsTone.warning => Icons.warning_amber_outlined,
    LogisticsTone.sync => Icons.cloud_upload_outlined,
    LogisticsTone.closed => Icons.lock_outline,
  };
}

/// Primary button style for field work: at least 48 dp tall.
final ButtonStyle fieldButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size(48, 48),
);
final ButtonStyle fieldOutlinedStyle = OutlinedButton.styleFrom(
  minimumSize: const Size(48, 48),
);

/// "Acción requerida": what to do now, with the action one tap away.
class ActionRequiredCard extends StatelessWidget {
  const ActionRequiredCard({
    super.key,
    required this.tone,
    required this.title,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.icon,
  });

  final LogisticsTone tone;
  final String title;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context, tone);
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'Acción requerida',
      child: Card(
        margin: EdgeInsets.zero,
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: foreground.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon ?? toneIcon(tone), color: foreground),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (detail != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            detail!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: foreground,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: fieldButtonStyle,
                    onPressed: onAction,
                    child: Text(actionLabel!),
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

/// "72 de 115 guías · 63%".
class RouteProgress extends StatelessWidget {
  const RouteProgress({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final percent = total == 0 ? 0 : (done * 100 / total).round();
    final theme = Theme.of(context);
    return Semantics(
      label: '$done de $total guías con resultado, $percent por ciento',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$done de $total guías · $percent%',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 10,
            ),
          ),
        ],
      ),
    );
  }
}

enum StageState { done, current, pending, blocked }

class Stage {
  const Stage(this.label, this.state, {this.hint});

  final String label;
  final StageState state;
  final String? hint;
}

/// Where the courier is in the route: receive, deliver and collect, close.
class StageStepper extends StatelessWidget {
  const StageStepper({super.key, required this.stages});

  final List<Stage> stages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < stages.length; index++) ...[
          if (index > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Builder(
              builder: (context) {
                final stage = stages[index];
                final (icon, tone) = switch (stage.state) {
                  StageState.done => (
                    Icons.check_circle,
                    LogisticsTone.success,
                  ),
                  StageState.current => (
                    Icons.radio_button_checked,
                    LogisticsTone.progress,
                  ),
                  StageState.pending => (
                    Icons.radio_button_unchecked,
                    LogisticsTone.neutral,
                  ),
                  StageState.blocked => (
                    Icons.lock_outline,
                    LogisticsTone.neutral,
                  ),
                };
                final (_, foreground) = toneColors(context, tone);
                final stateLabel = switch (stage.state) {
                  StageState.done => 'completado',
                  StageState.current => 'paso actual',
                  StageState.pending => 'pendiente',
                  StageState.blocked => 'bloqueado',
                };
                return Semantics(
                  label: '${index + 1}. ${stage.label}, $stateLabel',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: foreground, size: 20),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        stage.label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: stage.state == StageState.current
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (stage.hint != null)
                        Text(stage.hint!, style: theme.textTheme.bodySmall),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

/// A figure with its tone and icon; tappable when it leads to detail.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.tone,
    required this.icon,
    this.hint,
    this.onTap,
  });

  final String label;
  final String value;
  final LogisticsTone tone;
  final IconData icon;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = toneColors(context, tone);
    final theme = Theme.of(context);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: foreground),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                value,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: theme.textTheme.bodySmall?.copyWith(color: foreground),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Why an action is not available, right under it.
class BlockedReason extends StatelessWidget {
  const BlockedReason(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final (_, foreground) = toneColors(context, LogisticsTone.danger);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 16, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two-column grid whose rows grow with their content, so long hints or
/// large text scales never get clipped. Tiles in the same row share height.
class MetricGrid extends StatelessWidget {
  const MetricGrid({super.key, required this.children, this.columns = 2});

  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpacing.sm));
      final cells = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) cells.add(const SizedBox(width: AppSpacing.sm));
        final index = i + j;
        cells.add(
          Expanded(
            child: index < children.length
                ? children[index]
                : const SizedBox.shrink(),
          ),
        );
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cells,
          ),
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}
