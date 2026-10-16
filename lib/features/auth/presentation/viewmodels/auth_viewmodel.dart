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
import '../../domain/entities/profile_update.dart';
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

const String _sessionExpiredMessage =
    'Tu sesión venció. Inicia sesión nuevamente.';
const String _invalidCredentialsMessage = 'Correo o contraseña incorrectos.';
const String _connectionErrorMessage =
    'No pudimos conectarnos. Revisa tu conexión e intenta nuevamente.';
const String _tooManyAttemptsMessage =
    'Demasiados intentos. Espera un momento y vuelve a intentar.';
const String _accountDisabledMessage =
    'Tu cuenta está desactivada. Comunícate con operaciones para ayudarte.';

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

/// Error raised by account actions that the screen shows next to the action.
class AuthActionException implements Exception {
  const AuthActionException(this.message);

  final String message;

  @override
  String toString() => message;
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
      state = const AuthState(errorMessage: _sessionExpiredMessage);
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
    state = const AuthState(errorMessage: _sessionExpiredMessage);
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
          errorMessage: _invalidCredentialsMessage,
        );
        return;
      }

      _applySession(session);
    } catch (error) {
      final resolvedError = _resolveLoginError(error);
      state = state.copyWith(isSubmitting: false, errorMessage: resolvedError);
    }
  }

  /// Saves name and phone. Throws [AuthActionException] on failure.
  Future<void> updateProfile(ProfileUpdate update) async {
    if (update.isEmpty) return;

    final AppUser user;
    try {
      user = await ref.read(authRepositoryProvider).updateProfile(update);
    } catch (error) {
      throw AuthActionException(_resolveProfileError(error));
    }
    if (!state.isAuthenticated) return;
    state = state.copyWith(user: user);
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
        return _connectionErrorMessage;
      }

      if (statusCode == 400) {
        return _validationMessage(problem) ??
            'Revisa el correo y la contraseña.';
      }
      if (statusCode == 401) {
        return _invalidCredentialsMessage;
      }
      if (statusCode == 403) {
        if (_hasTitle(problem, 'Account disabled')) {
          return _accountDisabledMessage;
        }
        return 'Tu cuenta está inactiva o no tiene permisos para ingresar.';
      }
      if (statusCode == 429) {
        return _tooManyAttemptsMessage;
      }
      if (statusCode >= 500) {
        return 'El servidor de autenticación no responde correctamente.';
      }

      return 'No se pudo iniciar sesión. Intenta nuevamente.';
    }
    return 'No se pudo iniciar sesión. Intenta nuevamente.';
  }

  String _resolveProfileError(Object error) {
    if (error is AuthSessionExpiredException) return _sessionExpiredMessage;
    if (error is! DioException) {
      return 'No pudimos guardar tus datos. Intenta nuevamente.';
    }

    final problem = error.problemDetails;
    final statusCode = resolveErrorStatusCode(error, details: problem);
    if (statusCode == null) return _connectionErrorMessage;
    if (statusCode == 400) {
      return _validationMessage(problem) ??
          switch (_problemField(problem)) {
            'nickname' => 'El nombre debe tener entre 1 y 255 caracteres.',
            'phone' => 'El teléfono debe tener entre 5 y 20 caracteres.',
            _ => 'Revisa los datos ingresados.',
          };
    }
    if (statusCode == 401) return _sessionExpiredMessage;
    if (statusCode == 429) return _tooManyAttemptsMessage;
    return 'No pudimos guardar tus datos. Intenta nuevamente.';
  }

  bool _hasTitle(ProblemDetails? problem, String title) {
    return problem?.title?.trim().toLowerCase() == title.toLowerCase();
  }

  /// Validation errors (400) carry a `message` that is already in Spanish.
  String? _validationMessage(ProblemDetails? problem) {
    final message = problem?.extensions['message'];
    if (message is String && message.trim().isNotEmpty) return message.trim();
    return problem?.firstViolationMessage;
  }

  String? _problemField(ProblemDetails? problem) {
    final field = problem?.extensions['field'];
    if (field is String && field.trim().isNotEmpty) return field.trim();

    final invalidParams = problem?.extensions['invalid-params'];
    if (invalidParams is List && invalidParams.isNotEmpty) {
      final first = invalidParams.first;
      if (first is Map) {
        final name = first['name'] ?? first['field'];
        if (name is String && name.trim().isNotEmpty) return name.trim();
      }
    }
    for (final violation in problem?.violations ?? const <ProblemViolation>[]) {
      final path = violation.path?.trim();
      if (path != null && path.isNotEmpty) return path;
    }
    return null;
  }
}
