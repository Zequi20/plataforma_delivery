import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/ui/routeqo_theme.dart';
import 'package:y4pido_repartidor/core/widgets/routeqo_brand.dart';

void main() {
  test('uses the routeqo commerce palette in light and dark themes', () {
    final light = RouteqoTheme.light();
    final dark = RouteqoTheme.dark();

    expect(light.colorScheme.primary, RouteqoColors.blue);
    expect(light.colorScheme.tertiary, RouteqoColors.lime);
    expect(light.scaffoldBackgroundColor, RouteqoColors.softPaper);
    expect(light.colorScheme.surface, RouteqoColors.paper);
    expect(light.colorScheme.onSurface, RouteqoColors.ink);
    expect(light.colorScheme.primaryContainer, RouteqoColors.softBlue);
    expect(light.colorScheme.outlineVariant, RouteqoColors.borderSoft);

    expect(dark.colorScheme.primary, RouteqoColors.blue);
    expect(dark.colorScheme.tertiary, RouteqoColors.lime);
    expect(dark.scaffoldBackgroundColor, RouteqoColors.ink);
    expect(dark.colorScheme.surface, RouteqoColors.darkSurface);
    expect(dark.colorScheme.onSurface, RouteqoColors.paper);
    expect(dark.colorScheme.outlineVariant, RouteqoColors.darkBorderSoft);
  });

  testWidgets('renders the routeqo brand mark and lockup', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: RouteqoTheme.light(),
        home: const Scaffold(
          body: Center(child: RouteqoBrandLockup(suffix: 'Repartidor')),
        ),
      ),
    );

    expect(find.byType(RouteqoBrandMark), findsOneWidget);
    expect(find.text('routeqo Repartidor'), findsOneWidget);
  });
}
