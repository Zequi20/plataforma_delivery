import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/app_role.dart';
import 'package:y4pido_repartidor/features/auth/domain/entities/auth_session.dart';
import 'package:y4pido_repartidor/features/auth/domain/repositories/auth_repository.dart';
import 'package:y4pido_repartidor/features/auth/presentation/viewmodels/auth_viewmodel.dart';

void main() {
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
