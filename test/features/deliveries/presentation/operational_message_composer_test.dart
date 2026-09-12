import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/entities/operational_message.dart';
import 'package:y4pido_repartidor/features/deliveries/domain/repositories/deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/operational_message_composer_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/widgets/operational_message_composer_card.dart';

void main() {
  test('validates a custom message before making a request', () async {
    final repository = FakeDeliveriesRepository(artificialDelay: Duration.zero);
    final container = ProviderContainer(
      overrides: [deliveriesRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final provider = operationalMessageComposerProvider('o_4101');
    final notifier = container.read(provider.notifier);

    notifier.selectType(OperationalMessageType.other);
    final sent = await notifier.send();

    expect(sent, isFalse);
    expect(
      container.read(provider).failure?.failure,
      OperationalMessageFailure.validation,
    );
    expect(repository.sentOperationalMessages, isEmpty);
  });

  test('sends only once while the first request is in flight', () async {
    final repository = FakeDeliveriesRepository(
      artificialDelay: const Duration(milliseconds: 20),
    );
    final container = ProviderContainer(
      overrides: [deliveriesRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final provider = operationalMessageComposerProvider('o_4101');
    final notifier = container.read(provider.notifier);
    notifier.selectType(OperationalMessageType.arriving);

    final results = await Future.wait<bool>([notifier.send(), notifier.send()]);

    expect(results.where((result) => result).length, 1);
    expect(repository.sentOperationalMessages, hasLength(1));
    expect(
      container.read(provider).sendStatus,
      OperationalMessageSendStatus.success,
    );
  });

  testWidgets('shows the selector, custom field, confirmation and success', (
    tester,
  ) async {
    final repository = FakeDeliveriesRepository(artificialDelay: Duration.zero);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [deliveriesRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OperationalMessageComposerCard(orderId: 'o_4101'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(
      find.byKey(const ValueKey('operational_message_type_OTHER')),
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('operational_message_text_field')),
      'Estoy en la entrada lateral.',
    );
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey('operational_message_send_button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('¿Enviar este mensaje?'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('operational_message_confirm_button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('operational_message_success')),
      findsOneWidget,
    );
    expect(
      repository.sentOperationalMessages.single.text,
      'Estoy en la entrada lateral.',
    );
  });
}
