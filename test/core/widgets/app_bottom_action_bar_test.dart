import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/widgets/app_bottom_action_bar.dart';

void main() {
  testWidgets('stays visible above the keyboard', (tester) async {
    const keyboardHeight = 280.0;

    await tester.pumpWidget(_buildApp(keyboardHeight: keyboardHeight));
    await tester.pumpAndSettle();

    final animatedPadding = tester.widget<AnimatedPadding>(
      find.descendant(
        of: find.byType(AppBottomActionBar),
        matching: find.byType(AnimatedPadding),
      ),
    );
    final barSafeArea = find.descendant(
      of: find.byType(AppBottomActionBar),
      matching: find.byType(SafeArea),
    );
    final screenHeight = tester.getSize(find.byType(Scaffold)).height;

    expect(
      animatedPadding.padding,
      const EdgeInsets.only(bottom: keyboardHeight),
    );
    expect(
      tester.getBottomLeft(barSafeArea).dy,
      lessThanOrEqualTo(screenHeight - keyboardHeight),
    );
  });
}

Widget _buildApp({required double keyboardHeight}) {
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(viewInsets: EdgeInsets.only(bottom: keyboardHeight)),
      child: child!,
    ),
    home: const Scaffold(
      bottomNavigationBar: AppBottomActionBar(
        leading: Text('Próximo paso'),
        trailing: FilledButton(onPressed: null, child: Text('Iniciar entrega')),
      ),
    ),
  );
}
