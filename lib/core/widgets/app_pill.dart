import 'package:flutter/material.dart';

import '../ui/app_tokens.dart';

class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    required this.child,
    this.color,
    this.padding = AppInsets.pillCompact,
    this.borderColor,
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final backgroundColor = color ?? colorScheme.surfaceContainerHighest;
    final resolvedBorderColor =
        borderColor ?? (color == null ? colorScheme.outlineVariant : null);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: resolvedBorderColor == null
            ? null
            : Border.all(color: resolvedBorderColor),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class AppIconLabelPill extends StatelessWidget {
  const AppIconLabelPill({
    super.key,
    required this.icon,
    required this.label,
    this.padding = AppInsets.pillDefault,
    this.iconSize = 14,
    this.gap = 5,
    this.iconColor,
    this.textStyle,
    this.backgroundColor,
  });

  final IconData icon;
  final String label;
  final EdgeInsetsGeometry padding;
  final double iconSize;
  final double gap;
  final Color? iconColor;
  final TextStyle? textStyle;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolvedTextStyle =
        textStyle ??
        theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ) ??
        TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.onSurfaceVariant,
        );
    final resolvedIconColor =
        iconColor ??
        resolvedTextStyle.color ??
        theme.colorScheme.onSurfaceVariant;

    return AppPill(
      color: backgroundColor,
      padding: padding,
      borderColor: theme.colorScheme.outlineVariant,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: resolvedIconColor),
          SizedBox(width: gap),
          Text(label, style: resolvedTextStyle),
        ],
      ),
    );
  }
}
