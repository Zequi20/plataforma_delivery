import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/ui/routeqo_theme.dart';
import 'package:y4pido_repartidor/core/widgets/app_toast.dart';

void main() {
  for (final brightness in Brightness.values) {
    test('toast theme follows the $brightness color scheme', () {
      final colorScheme = ColorScheme.fromSeed(
        seedColor: RouteqoColors.blue,
        brightness: brightness,
      );
      final textTheme = ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
      ).textTheme;

      final toastTheme = AppToastTheme.build(
        colorScheme: colorScheme,
        textTheme: textTheme,
      );
      final shape = toastTheme.shape! as RoundedRectangleBorder;

      expect(toastTheme.backgroundColor, colorScheme.surface);
      expect(toastTheme.contentTextStyle?.color, colorScheme.onSurface);
      expect(toastTheme.actionTextColor, colorScheme.primary);
      expect(toastTheme.closeIconColor, colorScheme.onSurfaceVariant);
      expect(shape.side.color, colorScheme.outlineVariant);
      expect(toastTheme.showCloseIcon, isTrue);
    });

    testWidgets('success toast is readable in $brightness mode', (
      tester,
    ) async {
      final colorScheme = ColorScheme.fromSeed(
        seedColor: RouteqoColors.blue,
        brightness: brightness,
      );
      final baseTheme = ThemeData(useMaterial3: true, colorScheme: colorScheme);

      await tester.pumpWidget(
        MaterialApp(
          theme: baseTheme.copyWith(
            snackBarTheme: AppToastTheme.build(
              colorScheme: colorScheme,
              textTheme: baseTheme.textTheme,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => AppToast.show(
                  context,
                  message: 'Tu entrega fue completada.',
                  type: AppToastType.success,
                ),
                child: const Text('Mostrar'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mostrar'));
      await tester.pump();

      final title = tester.widget<Text>(find.text('¡Listo!'));
      final message = tester.widget<Text>(
        find.text('Tu entrega fue completada.'),
      );

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(title.style?.color, colorScheme.onSurface);
      expect(message.style?.color, colorScheme.onSurfaceVariant);
    });
  }
}
