import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/dio_provider.dart';
import '../../../../core/network/problem_details.dart';
import '../../data/repositories/api_auth_repository.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../../notifications/data/notification_device_service.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return ApiAuthRepository(dio: ref.read(dioProvider));
});

final authViewModelProvider = NotifierProvider<AuthViewModel, AuthState>(
  AuthViewModel.new,
);

@immutable
class AuthState {
  const AuthState({
    this.user,
    this.accessToken,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AppUser? user;
  final String? accessToken;
  final bool isSubmitting;
  final String? errorMessage;

  bool get isAuthenticated => user != null && accessToken != null;

  AuthState copyWith({
    AppUser? user,
    String? accessToken,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    bool clearUser = false,
    bool clearToken = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      accessToken: clearToken ? null : (accessToken ?? this.accessToken),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthViewModel extends Notifier<AuthState> {
  @override
  AuthState build() {
    return const AuthState();
  }

  Future<void> login({
    required String email,
    required String password,
    required AppRole role,
  }) async {
    if (state.isSubmitting) return;

    state = state.copyWith(isSubmitting: true, clearError: true);

    final repo = ref.read(authRepositoryProvider);
    try {
      final session = await repo.login(
        email: email,
        password: password,
        requestedRole: role,
      );
      if (session == null) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'Usuario o contraseña inválidos.',
        );
        return;
      }

      state = state.copyWith(
        user: session.user,
        accessToken: session.accessToken,
        isSubmitting: false,
        clearError: true,
      );
      unawaited(
        ref
            .read(notificationDeviceServiceProvider)
            .registerForSession(session.accessToken),
      );
    } catch (error) {
      final resolvedError = _resolveLoginError(error);
      if (error is DioException) {
        debugPrint(
          'Login HTTP error -> status: ${error.response?.statusCode}, data: ${error.response?.data}',
        );
      }
      state = state.copyWith(isSubmitting: false, errorMessage: resolvedError);
    }
  }

  Future<void> logout() async {
    final accessToken = state.accessToken;
    if (accessToken != null) {
      await ref
          .read(notificationDeviceServiceProvider)
          .unregisterForSession(accessToken);
    }
    await ref.read(authRepositoryProvider).logout();
    state = const AuthState();
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(clearError: true);
  }

  String _resolveLoginError(Object error) {
    if (error is AuthRoleMismatchException) {
      return error.message;
    }
    if (error is DioException) {
      final problem = error.problemDetails;
      final statusCode = resolveErrorStatusCode(error, details: problem);
      final problemMessage = problem?.message(
        preferViolation: statusCode == 400,
      );
      if (statusCode == null) {
        return problemMessage ?? 'No se pudo conectar con el servidor.';
      }

      if (problemMessage != null) {
        return problemMessage;
      }

      if (statusCode == 400) {
        return 'Los datos de inicio de sesión no son válidos.';
      }
      if (statusCode == 401) {
        return 'Usuario o contraseña inválidos.';
      }
      if (statusCode == 403) {
        return 'No tienes permisos para iniciar sesión.';
      }
      if (statusCode == 429) {
        return 'Demasiados intentos. Intenta más tarde.';
      }
      if (statusCode >= 500) {
        return 'El servidor de autenticación no responde correctamente.';
      }

      return 'No se pudo iniciar sesión. Intenta nuevamente.';
    }
    return 'No se pudo iniciar sesión. Intenta nuevamente.';
  }
}
