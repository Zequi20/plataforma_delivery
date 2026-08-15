import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/app_role.dart';

class StoredAuthSession {
  const StoredAuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.role,
  });

  final String? accessToken;
  final String? refreshToken;
  final AppRole? role;

  bool get hasTokens {
    return (accessToken?.isNotEmpty ?? false) ||
        (refreshToken?.isNotEmpty ?? false);
  }
}

abstract interface class AuthSessionStorage {
  Future<StoredAuthSession> read();

  Future<void> save({
    required String accessToken,
    required String? refreshToken,
    required AppRole role,
  });

  Future<void> clear();
}

class SecureAuthSessionStorage implements AuthSessionStorage {
  SecureAuthSessionStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _accessTokenKey = 'auth_access_token';
  static const String _refreshTokenKey = 'auth_refresh_token';
  static const String _roleKey = 'auth_active_role';

  final FlutterSecureStorage _storage;

  @override
  Future<StoredAuthSession> read() async {
    final values = await Future.wait<String?>([
      _storage.read(key: _accessTokenKey),
      _storage.read(key: _refreshTokenKey),
      _storage.read(key: _roleKey),
    ]);

    return StoredAuthSession(
      accessToken: _normalize(values[0]),
      refreshToken: _normalize(values[1]),
      role: appRoleFromRaw(values[2]),
    );
  }

  @override
  Future<void> save({
    required String accessToken,
    required String? refreshToken,
    required AppRole role,
  }) async {
    final normalizedRefreshToken = _normalize(refreshToken);
    if (normalizedRefreshToken == null) {
      await _storage.delete(key: _refreshTokenKey);
    } else {
      await _storage.write(
        key: _refreshTokenKey,
        value: normalizedRefreshToken,
      );
    }
    await _storage.write(key: _roleKey, value: role.apiValue);
    await _storage.write(key: _accessTokenKey, value: accessToken);
  }

  @override
  Future<void> clear() async {
    await Future.wait<void>([
      _storage.delete(key: _accessTokenKey),
      _storage.delete(key: _refreshTokenKey),
      _storage.delete(key: _roleKey),
    ]);
  }

  String? _normalize(String? value) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    return normalized;
  }
}
