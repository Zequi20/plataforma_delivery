import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/dio_provider.dart';
import '../../../../core/network/problem_details.dart';
import '../../data/repositories/api_auth_repository.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../../notifications/data/notification_device_service.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repository = ApiAuthRepository(dio: ref.read(dioProvider));
  ref.onDispose(repository.dispose);
  return repository;
});

final authViewModelProvider = NotifierProvider<AuthViewModel, AuthState>(
  AuthViewModel.new,
);

@immutable
class AuthState {
  const AuthState({
    this.user,
    this.accessToken,
    this.isInitializing = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final AppUser? user;
  final String? accessToken;
  final bool isInitializing;
  final bool isSubmitting;
  final String? errorMessage;

  bool get isAuthenticated => user != null && accessToken != null;

  AuthState copyWith({
    AppUser? user,
    String? accessToken,
    bool? isInitializing,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    bool clearUser = false,
    bool clearToken = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      accessToken: clearToken ? null : (accessToken ?? this.accessToken),
      isInitializing: isInitializing ?? this.isInitializing,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthViewModel extends Notifier<AuthState> {
  bool _isSigningOut = false;

  @override
  AuthState build() {
    final repository = ref.read(authRepositoryProvider);
    final subscription = repository.sessionChanges.listen(_onSessionChanged);
    ref.onDispose(subscription.cancel);
    unawaited(_restoreSession(repository));
    return const AuthState(isInitializing: true);
  }

  Future<void> _restoreSession(AuthRepository repository) async {
    try {
      final session = await repository.restoreSession();
      if (session == null) {
        if (state.isInitializing) {
          state = const AuthState();
        }
        return;
      }
      _applySession(session);
    } on AuthSessionExpiredException {
      state = const AuthState(
        errorMessage: 'Tu sesión venció. Inicia sesión nuevamente.',
      );
    } catch (error) {
      debugPrint('No se pudo restaurar la sesión: ${error.runtimeType}');
      if (state.isInitializing) {
        state = const AuthState();
      }
    }
  }

  void _onSessionChanged(AuthSession? session) {
    if (_isSigningOut) return;
    if (session != null) {
      _applySession(session);
      return;
    }
    if (!state.isAuthenticated) return;

    ref.read(notificationDeviceServiceProvider).clearLocalSession();
    state = const AuthState(
      errorMessage: 'Tu sesión venció. Inicia sesión nuevamente.',
    );
  }

  void _applySession(AuthSession session) {
    final tokenChanged = state.accessToken != session.accessToken;
    state = AuthState(user: session.user, accessToken: session.accessToken);
    if (tokenChanged) {
      unawaited(
        ref
            .read(notificationDeviceServiceProvider)
            .registerForSession(session.accessToken),
      );
    }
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
        isInitializing: false,
        isSubmitting: false,
        clearError: true,
      );
    } catch (error) {
      final resolvedError = _resolveLoginError(error);
      state = state.copyWith(isSubmitting: false, errorMessage: resolvedError);
    }
  }

  Future<void> logout() async {
    if (_isSigningOut) return;

    _isSigningOut = true;
    final accessToken = state.accessToken;
    state = const AuthState();

    try {
      await Future.wait<void>([
        if (accessToken != null)
          ref
              .read(notificationDeviceServiceProvider)
              .unregisterForSession(accessToken),
        ref.read(authRepositoryProvider).logout(),
      ]);
    } finally {
      _isSigningOut = false;
    }
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(clearError: true);
  }

  String _resolveLoginError(Object error) {
    if (error is AuthRoleMismatchException) {
      return error.message;
    }
    if (error is AuthInvalidResponseException) {
      return error.message;
    }
    if (error is DioException) {
      final problem = error.problemDetails;
      final statusCode = resolveErrorStatusCode(error, details: problem);
      if (statusCode == null) {
        return 'No se pudo conectar con el servidor.';
      }

      if (statusCode == 400) {
        return problem?.message(preferViolation: true) ??
            'Los datos de inicio de sesión no son válidos.';
      }
      if (statusCode == 401) {
        return 'Usuario o contraseña incorrectos.';
      }
      if (statusCode == 403) {
        return 'Tu cuenta está inactiva o no tiene permisos para ingresar.';
      }
      if (statusCode == 429) {
        return 'Demasiados intentos. Intenta más tarde.';
      }
      if (statusCode >= 500) {
        return 'El servidor de autenticación no responde correctamente.';
      }

      return problem?.message() ??
          'No se pudo iniciar sesión. Intenta nuevamente.';
    }
    return 'No se pudo iniciar sesión. Intenta nuevamente.';
  }
}
