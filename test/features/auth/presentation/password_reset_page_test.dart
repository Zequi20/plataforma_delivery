import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/password_reset_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/pages/password_reset_page.dart';

void main() {
  Future<_RecordingPasswordResetRepository> pumpPage(
    WidgetTester tester, {
    List<bool?>? results,
    DioException? confirmError,
  }) async {
    final repository = _RecordingPasswordResetRepository(
      confirmError: confirmError,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          passwordResetRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  final result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => const PasswordResetPage(
                        initialEmail: ' user@example.com ',
                      ),
                    ),
                  );
                  results?.add(result);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return repository;
  }

  Future<void> requestCode(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const ValueKey('password_reset_request_button')),
    );
    await tester.pumpAndSettle();
  }

  Future<void> fillCodeForm(
    WidgetTester tester, {
    String code = '123456',
  }) async {
    await tester.enterText(
      find.byKey(const ValueKey('password_reset_code')),
      code,
    );
    await tester.enterText(
      find.byKey(const ValueKey('password_reset_new_password')),
      'nueva-clave-1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('password_reset_repeat_password')),
      'nueva-clave-1',
    );
    // Focusing a field scrolls the form; let it settle before tapping.
    await tester.pumpAndSettle();
    final confirmButton = find.byKey(
      const ValueKey('password_reset_confirm_button'),
    );
    await tester.ensureVisible(confirmButton);
    await tester.pumpAndSettle();
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();
  }

  testWidgets('requests a code for the prefilled email and asks for it', (
    tester,
  ) async {
    final repository = await pumpPage(tester);

    await requestCode(tester);

    expect(repository.requestedEmails, ['user@example.com']);
    expect(find.byKey(const ValueKey('password_reset_notice')), findsOneWidget);
    expect(find.byKey(const ValueKey('password_reset_code')), findsOneWidget);
  });

  testWidgets('changes the password and pops true', (tester) async {
    final results = <bool?>[];
    final repository = await pumpPage(tester, results: results);

    await requestCode(tester);
    await fillCodeForm(tester);

    expect(repository.confirmed, [
      ('user@example.com', '123456', 'nueva-clave-1'),
    ]);
    expect(results, [true]);
    expect(find.byType(PasswordResetPage), findsNothing);
  });

  testWidgets('explains an incorrect code and stays on the page', (
    tester,
  ) async {
    final results = <bool?>[];
    await pumpPage(
      tester,
      results: results,
      confirmError: _problem(400, 'Invalid code'),
    );

    await requestCode(tester);
    await fillCodeForm(tester);

    expect(
      find.text('El código no es correcto. Revísalo e intenta de nuevo.'),
      findsOneWidget,
    );
    expect(results, isEmpty);
  });

  testWidgets('rejects codes that are not 6 digits before calling the API', (
    tester,
  ) async {
    final repository = await pumpPage(tester);

    await requestCode(tester);
    await fillCodeForm(tester, code: '123');

    expect(find.text('Ingresa los 6 dígitos del código.'), findsOneWidget);
    expect(repository.confirmed, isEmpty);
  });
}

DioException _problem(int status, String title) {
  final requestOptions = RequestOptions(path: '/auth/password/reset/confirm');
  return DioException(
    requestOptions: requestOptions,
    type: DioExceptionType.badResponse,
    response: Response<Object?>(
      requestOptions: requestOptions,
      statusCode: status,
      data: <String, Object?>{'status': status, 'title': title},
    ),
  );
}

class _RecordingPasswordResetRepository extends PasswordResetRepository {
  _RecordingPasswordResetRepository({this.confirmError}) : super(dio: Dio());

  final DioException? confirmError;
  final List<String> requestedEmails = <String>[];
  final List<(String, String, String)> confirmed = <(String, String, String)>[];

  @override
  Future<void> requestCode(String email) async {
    requestedEmails.add(email.trim());
  }

  @override
  Future<void> confirm({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final error = confirmError;
    if (error != null) throw error;
    confirmed.add((email.trim(), code, newPassword));
  }
}
