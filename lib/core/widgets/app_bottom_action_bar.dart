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

    return SafeArea(
      top: false,
      minimum: AppInsets.bottomBarSafeArea,
      child: Material(
        color: AppColors.bottomBarBackground,
        elevation: 1,
        shadowColor: AppColors.bottomBarShadow,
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
    );
  }
}
