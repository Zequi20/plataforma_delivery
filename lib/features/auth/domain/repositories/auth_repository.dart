import '../entities/app_role.dart';
import '../entities/auth_session.dart';

abstract class AuthRepository {
  String? get accessToken;

  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  });

  Future<void> logout();
}

class AuthRoleMismatchException implements Exception {
  const AuthRoleMismatchException(this.message);

  final String message;
}
