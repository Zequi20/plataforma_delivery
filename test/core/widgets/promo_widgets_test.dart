import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/core/ui/promo_models.dart';
import 'package:y4pido_repartidor/core/widgets/promo_widgets.dart';

void main() {
  testWidgets('empty promotions collapse without reserving space', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            PromoBanner(promo: PromoData(id: 'empty')),
            PromoHeroCard(promo: PromoData(id: 'disabled', enabled: false)),
          ],
        ),
      ),
    );

    expect(tester.getSize(find.byType(PromoBanner)), Size.zero);
    expect(tester.getSize(find.byType(PromoHeroCard)), Size.zero);
  });

  testWidgets('content promotion renders its title', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PromoHeroCard(
          promo: PromoData(id: 'offer', title: 'Oferta del día'),
        ),
      ),
    );

    expect(find.text('Oferta del día'), findsOneWidget);
  });
}
