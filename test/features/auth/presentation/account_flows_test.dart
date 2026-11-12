import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/app/y4pido_repartidor_app.dart';
import 'package:y4pido_repartidor/core/location/device_location_service.dart';
import 'package:y4pido_repartidor/features/auth/data/repositories/fake_auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/app_role.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/auth_session.dart';
import 'package:y4pido_repartidor/features/auth/presentation/pages/account_deletion_page.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/deliveries/data/repositories/fake_deliveries_repository.dart';
import 'package:y4pido_repartidor/features/deliveries/presentation/viewmodels/courier_dashboard_viewmodel.dart';
import 'package:y4pido_repartidor/features/notifications/data/notification_device_service.dart';
import '../../../helpers/logistics_overrides.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    FakeAuthRepository authRepository = const FakeAuthRepository(
      artificialDelay: Duration.zero,
    ),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...noLogisticsRouteOverrides(),
          authRepositoryProvider.overrideWithValue(authRepository),
          notificationDeviceServiceProvider.overrideWithValue(_NoopRegistrar()),
          deliveriesRepositoryProvider.overrideWithValue(
            FakeDeliveriesRepository(artificialDelay: Duration.zero),
          ),
          deviceLocationServiceProvider.overrideWithValue(
            const _FakeDeviceLocationService(),
          ),
        ],
        child: const Y4PidoRepartidorApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> login(WidgetTester tester, {String password = 'abc'}) async {
    await tester.enterText(
      find.byKey(const ValueKey('login_email')),
      'courier@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('login_password')),
      password,
    );
    await tester.tap(find.byKey(const ValueKey('login_button')));
    await tester.pumpAndSettle();
  }

  Future<void> openAccount(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Cuenta'),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Cuenta is a lazy ListView: tiles below the fold are not built until the
  // list scrolls to them.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('account_page')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('login accepts passwords shorter than 8 characters', (
    tester,
  ) async {
    await pumpApp(tester);

    await login(tester, password: 'abc');

    expect(find.text('¡Hola, Courier!'), findsOneWidget);
  });

  testWidgets('invalid credentials show an inline message, not a dialog', (
    tester,
  ) async {
    await pumpApp(tester, authRepository: const _RejectingAuthRepository());

    await login(tester, password: 'wrong');

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const ValueKey('login_error')), findsOneWidget);
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
  });

  testWidgets('Cuenta replaces Notificaciones and Perfil in the bottom bar', (
    tester,
  ) async {
    await pumpApp(tester);
    await login(tester);

    final navigationBar = find.byType(NavigationBar);
    expect(
      find.descendant(of: navigationBar, matching: find.text('Cuenta')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navigationBar, matching: find.text('Notificaciones')),
      findsNothing,
    );
    expect(find.byTooltip('Cerrar sesión'), findsNothing);
  });

  testWidgets('logout from Cuenta asks for confirmation', (tester) async {
    await pumpApp(tester);
    await login(tester);
    await openAccount(tester);

    final logoutTile = find.byKey(const ValueKey('account_logout_tile'));
    await tapVisible(tester, logoutTile);
    expect(find.text('¿Cerrar sesión?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account_page')), findsOneWidget);

    await tapVisible(tester, logoutTile);
    await tester.tap(find.byKey(const ValueKey('confirm_logout_button')));
    await tester.pumpAndSettle();

    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('editing the profile updates Cuenta and the greeting', (
    tester,
  ) async {
    await pumpApp(tester);
    await login(tester);
    await openAccount(tester);

    expect(find.text('Agregar'), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('account_phone_tile')));
    expect(find.text('Tus datos'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('profile_name')),
      'Ana Gómez',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile_phone')),
      '0981 123456',
    );
    await tester.tap(find.byKey(const ValueKey('profile_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('Tus datos'), findsNothing);
    expect(find.text('Ana Gómez'), findsWidgets);
    expect(find.text('0981123456'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Entregas'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('¡Hola, Ana!'), findsOneWidget);
  });

  testWidgets('profile form rejects an invalid phone before saving', (
    tester,
  ) async {
    await pumpApp(tester);
    await login(tester);
    await openAccount(tester);
    await tapVisible(tester, find.byKey(const ValueKey('account_phone_tile')));

    await tester.enterText(find.byKey(const ValueKey('profile_phone')), '12');
    await tester.tap(find.byKey(const ValueKey('profile_save_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Ingresa un teléfono válido, por ejemplo 0981 123456.'),
      findsOneWidget,
    );
    expect(find.text('Tus datos'), findsOneWidget);
  });

  testWidgets('account deletion stays hidden until its URL is configured', (
    tester,
  ) async {
    await pumpApp(tester);
    await login(tester);
    await openAccount(tester);

    expect(find.byKey(const ValueKey('account_delete_button')), findsNothing);
  });

  testWidgets('deletion page explains that operations removes the account', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AccountDeletionPage()));

    expect(find.text('Solicitar la baja de tu cuenta'), findsOneWidget);
    expect(find.textContaining('equipo de operaciones'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('request_account_deletion_button')),
      findsOneWidget,
    );
  });
}

class _RejectingAuthRepository extends FakeAuthRepository {
  const _RejectingAuthRepository() : super(artificialDelay: Duration.zero);

  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  }) async => null;
}

class _FakeDeviceLocationService implements DeviceLocationService {
  const _FakeDeviceLocationService();

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    return DeviceLocationResult(
      latitude: -25.286460,
      longitude: -57.647000,
      accuracyMeters: 8,
      capturedAt: DateTime(2026, 1, 1, 10),
    );
  }
}

class _NoopRegistrar implements NotificationDeviceRegistrar {
  @override
  Future<void> registerForSession(String accessToken) async {}

  @override
  Future<void> unregisterForSession(String accessToken) async {}

  @override
  void clearLocalSession() {}
}
