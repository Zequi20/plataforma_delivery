import '../entities/app_role.dart';
import '../entities/app_user.dart';
import '../entities/auth_session.dart';
import '../entities/profile_update.dart';

abstract class AuthRepository {
  String? get accessToken;

  Stream<AuthSession?> get sessionChanges;

  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  });

  Future<AuthSession?> restoreSession();

  Future<AuthSession?> refreshSession();

  /// Saves name and phone with `PATCH /auth/me`.
  Future<AppUser> updateProfile(ProfileUpdate update);

  Future<void> logout();
}

class AuthRoleMismatchException implements Exception {
  const AuthRoleMismatchException(this.message);

  final String message;
}

class AuthSessionExpiredException implements Exception {
  const AuthSessionExpiredException();
}

class AuthInvalidResponseException implements Exception {
  const AuthInvalidResponseException([
    this.message = 'El servidor devolvió una sesión incompleta.',
  ]);

  final String message;
}
