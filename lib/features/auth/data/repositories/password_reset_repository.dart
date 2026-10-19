import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/network/dio_provider.dart';
import '../../../../core/network/problem_details.dart';

final passwordResetRepositoryProvider = Provider<PasswordResetRepository>(
  (ref) => PasswordResetRepository(dio: ref.read(dioProvider)),
);

/// Password reset with the 6-digit code that auth-svc emails to the account.
/// It needs no session, so it lives apart from `AuthRepository`.
class PasswordResetRepository {
  PasswordResetRepository({required Dio dio, this.baseUrl = AppEnv.authBaseUrl})
    : _dio = dio;

  static final Options _jsonOptions = Options(
    headers: const <String, String>{
      'Accept': apiAcceptHeader,
      'Content-Type': apiJsonMediaType,
    },
  );

  final Dio _dio;
  final String baseUrl;

  /// The backend answers 202 whether or not the email has an account, so the
  /// app cannot tell both cases apart and must not try to.
  Future<void> requestCode(String email) async {
    await _dio.post<Object?>(
      '$baseUrl/auth/password/reset/request',
      data: <String, Object?>{'email': email.trim()},
      options: _jsonOptions,
    );
  }

  /// Sets the new password. The backend also closes every open session.
  Future<void> confirm({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _dio.post<Object?>(
      '$baseUrl/auth/password/reset/confirm',
      data: <String, Object?>{
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
      options: _jsonOptions,
    );
  }
}
