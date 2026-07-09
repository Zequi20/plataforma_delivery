import 'package:flutter/material.dart';

class AppGradientSurface extends StatelessWidget {
  const AppGradientSurface({
    super.key,
    required this.child,
    this.useSafeArea = true,
  });

  final Widget child;
  final bool useSafeArea;

  @override
  Widget build(BuildContext context) {
    final content = useSafeArea ? SafeArea(child: child) : child;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: content,
    );
  }
}
