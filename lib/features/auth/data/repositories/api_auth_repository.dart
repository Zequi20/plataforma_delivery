import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/network/problem_details.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({required Dio dio, this.baseUrl = AppEnv.authBaseUrl})
    : _dio = dio;

  final Dio _dio;
  final String baseUrl;

  String? _accessToken;
  String? _refreshToken;

  @override
  String? get accessToken => _accessToken;

  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  }) async {
    debugPrint('BASE URL: $baseUrl');
    final loginUrl = '$baseUrl/auth/login';
    final payload = {'email': email.trim(), 'password': password};
    final response = await _postLogin(loginUrl: loginUrl, payload: payload);
    final data = _asMap(response.data);
    if (data == null) return null;

    final tokens = _asMap(data['tokens']);
    final accessToken =
        _readString(tokens, const ['accessToken', 'access_token', 'token']) ??
        _readString(data, const ['accessToken', 'access_token', 'token']);
    if (accessToken == null || accessToken.isEmpty) return null;

    final refreshToken =
        _readString(tokens, const ['refreshToken', 'refresh_token']) ??
        _readString(data, const ['refreshToken', 'refresh_token']);
    final userData = _asMap(data['user']);
    final jwtClaims = _decodeJwtPayload(accessToken);
    final availableRoles = _resolveAvailableRoles(
      data: data,
      userData: userData,
      jwtClaims: jwtClaims,
    );
    if (availableRoles.isNotEmpty && !availableRoles.contains(requestedRole)) {
      throw AuthRoleMismatchException(
        'Tu cuenta no tiene acceso al portal de ${requestedRole.label.toLowerCase()}.',
      );
    }

    final activeRole = availableRoles.contains(requestedRole)
        ? requestedRole
        : _resolvePrimaryRole(
                data: data,
                userData: userData,
                jwtClaims: jwtClaims,
              ) ??
              requestedRole;
    final permissions = _resolvePermissions(
      data: data,
      userData: userData,
      jwtClaims: jwtClaims,
    );
    final userEmail =
        _readString(userData, const ['email']) ??
        _readString(data, const ['email']);
    final resolvedEmail = (userEmail != null && userEmail.isNotEmpty)
        ? userEmail
        : email.trim();

    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _dio.options.headers['Authorization'] = 'Bearer $accessToken';

    return AuthSession(
      user: AppUser(
        email: resolvedEmail,
        role: activeRole,
        availableRoles: availableRoles.isEmpty
            ? <AppRole>[activeRole]
            : availableRoles,
        permissions: permissions,
        customerId: _resolveEntityId(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
          keys: const ['customerId', 'customer_id', 'clientId', 'client_id'],
        ),
        merchantId: _resolveEntityId(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
          keys: const ['merchantId', 'merchant_id', 'commerceId', 'storeId'],
        ),
        courierId: _resolveEntityId(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
          keys: const ['courierId', 'courier_id', 'driverId', 'riderId'],
        ),
      ),
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  Future<Response<Object?>> _postLogin({
    required String loginUrl,
    required Map<String, Object?> payload,
  }) async {
    try {
      return await _dio.post<Object?>(
        loginUrl,
        data: payload,
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
    } on DioException catch (error) {
      debugPrint(
        'Login request failed -> '
        'uri: ${error.requestOptions.uri}, '
        'status: ${error.response?.statusCode}, '
        'message: ${error.message}, '
        'response: ${error.response?.data}',
      );
      rethrow;
    }
  }

  @override
  Future<void> logout() async {
    final refreshToken = _refreshToken;
    _accessToken = null;
    _refreshToken = null;
    _dio.options.headers.remove('Authorization');

    if (refreshToken == null || refreshToken.isEmpty) {
      return;
    }

    try {
      await _dio.post<Object?>(
        '$baseUrl/auth/logout',
        data: {'refreshToken': refreshToken},
        options: Options(
          headers: const {
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
    } on DioException {
      // Local logout should still succeed even if server call fails.
    }
  }

  Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, dynamic item) => MapEntry(key.toString(), item));
    }
    return null;
  }

  String? _readString(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return null;
    for (final key in keys) {
      final raw = json[key];
      if (raw == null) continue;
      final value = raw.toString().trim();
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  AppRole? _resolvePrimaryRole({
    required Map<String, dynamic> data,
    required Map<String, dynamic>? userData,
    required Map<String, dynamic>? jwtClaims,
  }) {
    return _readRole(userData, const [
          'activeRole',
          'role',
          'userRole',
          'userType',
        ]) ??
        _readRole(data, const ['activeRole', 'role', 'userRole', 'userType']) ??
        _readRole(jwtClaims, const [
          'activeRole',
          'role',
          'userRole',
          'userType',
        ]) ??
        _firstOrNull(
          _resolveAvailableRoles(
            data: data,
            userData: userData,
            jwtClaims: jwtClaims,
          ),
        );
  }

  List<AppRole> _resolveAvailableRoles({
    required Map<String, dynamic> data,
    required Map<String, dynamic>? userData,
    required Map<String, dynamic>? jwtClaims,
  }) {
    final roles = <AppRole>[];

    void addRole(AppRole? role) {
      if (role == null || roles.contains(role)) return;
      roles.add(role);
    }

    void addRoles(List<AppRole> values) {
      for (final role in values) {
        addRole(role);
      }
    }

    addRole(
      _readRole(userData, const ['activeRole', 'role', 'userRole', 'userType']),
    );
    addRoles(
      _readRoles(userData, const [
        'roles',
        'roleNames',
        'availableRoles',
        'allowedRoles',
      ]),
    );
    addRole(
      _readRole(data, const ['activeRole', 'role', 'userRole', 'userType']),
    );
    addRoles(
      _readRoles(data, const [
        'roles',
        'roleNames',
        'availableRoles',
        'allowedRoles',
      ]),
    );
    addRole(
      _readRole(jwtClaims, const [
        'activeRole',
        'role',
        'userRole',
        'userType',
      ]),
    );
    addRoles(
      _readRoles(jwtClaims, const [
        'roles',
        'roleNames',
        'availableRoles',
        'allowedRoles',
      ]),
    );

    final realmAccess = _asMap(jwtClaims?['realm_access']);
    addRoles(_rolesFromValue(realmAccess?['roles']));

    final resourceAccess = _asMap(jwtClaims?['resource_access']);
    if (resourceAccess != null) {
      for (final value in resourceAccess.values) {
        final scopedAccess = _asMap(value);
        addRoles(_rolesFromValue(scopedAccess?['roles']));
      }
    }

    return List<AppRole>.unmodifiable(roles);
  }

  List<String> _resolvePermissions({
    required Map<String, dynamic> data,
    required Map<String, dynamic>? userData,
    required Map<String, dynamic>? jwtClaims,
  }) {
    final permissions = <String>{};

    void addPermissions(List<String> values) {
      permissions.addAll(values.where((value) => value.trim().isNotEmpty));
    }

    addPermissions(
      _readStringList(userData, const [
        'permissions',
        'scopes',
        'scope',
        'authorities',
      ]),
    );
    addPermissions(
      _readStringList(data, const [
        'permissions',
        'scopes',
        'scope',
        'authorities',
      ]),
    );
    addPermissions(
      _readStringList(jwtClaims, const [
        'permissions',
        'scopes',
        'scope',
        'scp',
        'authorities',
      ]),
    );

    return List<String>.unmodifiable(permissions);
  }

  String? _resolveEntityId({
    required Map<String, dynamic> data,
    required Map<String, dynamic>? userData,
    required Map<String, dynamic>? jwtClaims,
    required List<String> keys,
  }) {
    return _readString(userData, keys) ??
        _readString(data, keys) ??
        _readString(jwtClaims, keys);
  }

  AppRole? _readRole(Map<String, dynamic>? json, List<String> keys) {
    final value = _readString(json, keys);
    return appRoleFromRaw(value);
  }

  List<AppRole> _readRoles(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return const <AppRole>[];

    for (final key in keys) {
      final roles = _rolesFromValue(json[key]);
      if (roles.isNotEmpty) return roles;
    }

    return const <AppRole>[];
  }

  List<AppRole> _rolesFromValue(Object? value) {
    return appRolesFromRawValues(_stringValuesFromObject(value));
  }

  List<String> _readStringList(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return const <String>[];

    for (final key in keys) {
      final values = _stringValuesFromObject(json[key]);
      if (values.isNotEmpty) return values;
    }

    return const <String>[];
  }

  List<String> _stringValuesFromObject(Object? value) {
    if (value == null) return const <String>[];

    if (value is String) {
      return value
          .split(RegExp(r'[\s,]+'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    if (value is Iterable) {
      return value
          .where((item) => item != null)
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }

    final singleValue = value.toString().trim();
    if (singleValue.isEmpty) return const <String>[];
    return <String>[singleValue];
  }

  Map<String, dynamic>? _decodeJwtPayload(String accessToken) {
    final segments = accessToken.split('.');
    if (segments.length < 2) return null;

    try {
      final normalizedPayload = base64Url.normalize(segments[1]);
      final payloadBytes = base64Url.decode(normalizedPayload);
      final payloadJson = jsonDecode(utf8.decode(payloadBytes));
      return _asMap(payloadJson);
    } catch (_) {
      return null;
    }
  }

  T? _firstOrNull<T>(List<T> values) {
    if (values.isEmpty) return null;
    return values.first;
  }
}
