import 'package:flutter/material.dart';

import '../ui/app_tokens.dart';

enum AppToastType { info, success, error }

abstract final class AppToastTheme {
  static SnackBarThemeData build({
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colorScheme.surface,
      actionTextColor: colorScheme.primary,
      disabledActionTextColor: colorScheme.onSurfaceVariant,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: colorScheme.onSurface,
      ),
      elevation: 8,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      showCloseIcon: true,
      closeIconColor: colorScheme.onSurfaceVariant,
      dismissDirection: DismissDirection.horizontal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.medium),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
    );
  }
}

abstract final class AppToast {
  static void show(
    BuildContext context, {
    required String message,
    String? title,
    AppToastType type = AppToastType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    final normalizedMessage = message.trim();
    final normalizedTitle = title?.trim() ?? '';
    if (normalizedMessage.isEmpty && normalizedTitle.isEmpty) return;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accentColor = _accentColor(colorScheme, type);
    final resolvedTitle = normalizedTitle.isNotEmpty
        ? normalizedTitle
        : _defaultTitle(type);
    final resolvedMessage = normalizedMessage.isNotEmpty
        ? normalizedMessage
        : 'Tienes una nueva actualización.';
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          content: Semantics(
            container: true,
            liveRegion: true,
            label: _semanticsLabel(resolvedTitle, resolvedMessage),
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_icon(type), size: 19, color: accentColor),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          resolvedTitle,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          resolvedMessage,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  static String _defaultTitle(AppToastType type) {
    return switch (type) {
      AppToastType.info => 'Novedad',
      AppToastType.success => '¡Listo!',
      AppToastType.error => 'Algo salió mal',
    };
  }

  static String _semanticsLabel(String title, String message) {
    final hasEndingPunctuation = RegExp(r'[.!?…]$').hasMatch(title);
    return '$title${hasEndingPunctuation ? ' ' : '. '}$message';
  }

  static IconData _icon(AppToastType type) {
    return switch (type) {
      AppToastType.info => Icons.notifications_none_rounded,
      AppToastType.success => Icons.check_rounded,
      AppToastType.error => Icons.priority_high_rounded,
    };
  }

  static Color _accentColor(ColorScheme colorScheme, AppToastType type) {
    return switch (type) {
      AppToastType.info => colorScheme.primary,
      AppToastType.success =>
        colorScheme.brightness == Brightness.dark
            ? AppColors.success.withValues(alpha: 0.72)
            : AppColors.success,
      AppToastType.error => colorScheme.error,
    };
  }
}
