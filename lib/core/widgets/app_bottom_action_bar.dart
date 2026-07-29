import 'package:flutter/material.dart';

import '../ui/app_tokens.dart';

class AppBottomActionBar extends StatelessWidget {
  const AppBottomActionBar({
    super.key,
    required this.leading,
    required this.trailing,
  });

  final Widget leading;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: SafeArea(
        top: false,
        minimum: AppInsets.bottomBarSafeArea,
        child: Material(
          color: colorScheme.surface,
          elevation: 1,
          shadowColor: colorScheme.shadow.withValues(alpha: 0.12),
          surfaceTintColor: colorScheme.surfaceTint,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.bottomBar),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: AppInsets.bottomBarContent,
            child: Row(
              children: [
                Expanded(child: leading),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
