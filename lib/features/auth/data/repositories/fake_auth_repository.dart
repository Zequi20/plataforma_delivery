import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/profile_update.dart';
import '../../domain/repositories/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  const FakeAuthRepository({
    this.artificialDelay = const Duration(milliseconds: 350),
  });

  final Duration artificialDelay;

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
    await Future<void>.delayed(artificialDelay);

    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return null;
    }

    return AuthSession(
      user: AppUser(
        email: normalizedEmail,
        role: requestedRole,
        nickname: 'Courier Demo',
        availableRoles: <AppRole>[requestedRole],
        courierId: requestedRole == AppRole.courier ? 'courier_demo' : null,
      ),
      accessToken: 'fake-access-token',
    );
  }

  @override
  Future<AppUser> updateProfile(ProfileUpdate update) async {
    await Future<void>.delayed(artificialDelay);
    return AppUser(
      email: 'courier@example.com',
      role: AppRole.courier,
      nickname: update.nickname,
      phone: update.phone,
      availableRoles: const <AppRole>[AppRole.courier],
      courierId: 'courier_demo',
    );
  }

  @override
  Future<void> logout() async {
    return;
  }

  @override
  Future<AuthSession?> refreshSession() async => null;

  @override
  Future<AuthSession?> restoreSession() async => null;
}
