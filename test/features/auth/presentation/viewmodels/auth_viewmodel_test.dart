import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/app_role.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/auth_session.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/app_user.dart';
import 'package:y4pido_repartidor/features/auth/domain/repositories/auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:y4pido_repartidor/features/notifications/data/notification_device_service.dart';

void main() {
  test('registers the device after a fresh courier login', () async {
    final registrar = _FakeRegistrar();
    final container = ProviderContainer(
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(_SuccessfulAuthRepository()),
        notificationDeviceServiceProvider.overrideWithValue(registrar),
      ],
    );
    addTearDown(container.dispose);

    container.read(authViewModelProvider);
    await Future<void>.delayed(Duration.zero);
    await container
        .read(authViewModelProvider.notifier)
        .login(
          email: 'courier@example.com',
          password: 'Password123!',
          role: AppRole.courier,
        );

    expect(registrar.registeredToken, 'access-fresh');
  });

  test('401 login errors use a clear incorrect credentials message', () async {
    final container = ProviderContainer(
      overrides: <Override>[
        authRepositoryProvider.overrideWithValue(
          const _UnauthorizedAuthRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);

    container.read(authViewModelProvider);
    await Future<void>.delayed(Duration.zero);
    await container
        .read(authViewModelProvider.notifier)
        .login(
          email: 'user@example.com',
          password: 'WrongPassword!',
          role: AppRole.courier,
        );

    final state = container.read(authViewModelProvider);
    expect(state.isAuthenticated, isFalse);
    expect(state.isSubmitting, isFalse);
    expect(state.errorMessage, 'Usuario o contraseña incorrectos.');
  });
}

class _FakeRegistrar implements NotificationDeviceRegistrar {
  String? registeredToken;
  @override
  Future<void> registerForSession(String accessToken) async =>
      registeredToken = accessToken;
  @override
  Future<void> unregisterForSession(String accessToken) async {}
  @override
  void clearLocalSession() {}
}

class _SuccessfulAuthRepository implements AuthRepository {
  final _session = const AuthSession(
    user: AppUser(email: 'courier@example.com', role: AppRole.courier),
    accessToken: 'access-fresh',
  );
  @override
  String? get accessToken => null;
  @override
  Stream<AuthSession?> get sessionChanges => const Stream<AuthSession?>.empty();
  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  }) async => _session;
  @override
  Future<void> logout() async {}
  @override
  Future<AuthSession?> refreshSession() async => null;
  @override
  Future<AuthSession?> restoreSession() async => null;
}

class _UnauthorizedAuthRepository implements AuthRepository {
  const _UnauthorizedAuthRepository();

  @override
  String? get accessToken => null;

  @override
  Stream<AuthSession?> get sessionChanges => const Stream<AuthSession?>.empty();

  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  }) async {
    final request = RequestOptions(path: '/auth/login');
    throw DioException.badResponse(
      statusCode: 401,
      requestOptions: request,
      response: Response<Object?>(
        requestOptions: request,
        statusCode: 401,
        data: const <String, Object?>{
          'title': 'Unauthorized',
          'detail': 'Invalid email or password',
          'status': 401,
        },
      ),
    );
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AuthSession?> refreshSession() async => null;

  @override
  Future<AuthSession?> restoreSession() async => null;
}
