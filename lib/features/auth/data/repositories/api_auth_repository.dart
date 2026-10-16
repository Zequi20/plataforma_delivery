import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/network/problem_details.dart';
import '../../domain/entities/app_role.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/profile_update.dart';
import '../../domain/repositories/auth_repository.dart';
import '../storage/auth_session_storage.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required Dio dio,
    AuthSessionStorage? storage,
    this.baseUrl = AppEnv.authBaseUrl,
  }) : _dio = dio,
       _storage = storage ?? SecureAuthSessionStorage() {
    _authInterceptor = InterceptorsWrapper(onError: _handleUnauthorized);
    _dio.interceptors.add(_authInterceptor);
  }

  static const String _retriedAfterRefreshKey = 'auth_retried_after_refresh';

  final Dio _dio;
  final AuthSessionStorage _storage;
  final String baseUrl;
  final StreamController<AuthSession?> _sessionController =
      StreamController<AuthSession?>.broadcast();

  late final Interceptor _authInterceptor;
  Future<void> _sessionMutation = Future<void>.value();
  Future<AuthSession?>? _refreshFuture;
  int _sessionVersion = 0;
  AuthSession? _currentSession;
  String? _accessToken;
  String? _refreshToken;

  @override
  String? get accessToken => _accessToken;

  @override
  Stream<AuthSession?> get sessionChanges => _sessionController.stream;

  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
    required AppRole requestedRole,
  }) async {
    if (requestedRole != AppRole.courier) {
      throw const AuthRoleMismatchException(
        'Esta aplicación sólo admite cuentas de repartidor.',
      );
    }

    if (_accessToken != null || _refreshToken != null) {
      await _invalidateSession(notify: false);
    }
    final sessionVersion = _sessionVersion;

    final response = await _dio.post<Object?>(
      '$baseUrl/auth/login',
      data: <String, Object?>{'email': email.trim(), 'password': password},
      options: Options(
        headers: const <String, String>{
          'Accept': apiAcceptHeader,
          'Content-Type': apiJsonMediaType,
        },
      ),
    );
    final data = _asMap(response.data);
    if (data == null) {
      throw const AuthInvalidResponseException();
    }

    final accessToken = _readAccessToken(data);
    final refreshToken = _readRefreshToken(data);
    if (accessToken == null || refreshToken == null) {
      throw const AuthInvalidResponseException();
    }

    late final AuthSession session;
    try {
      session = _buildSession(
        data: data,
        accessToken: accessToken,
        refreshToken: refreshToken,
        requestedRole: requestedRole,
        fallbackEmail: email.trim(),
        enforceRequestedRole: true,
      );
      final committed = await _commitSession(
        session,
        expectedVersion: sessionVersion,
      );
      if (!committed) {
        await _revokeRefreshTokenBestEffort(refreshToken);
        return null;
      }
    } on AuthRoleMismatchException {
      await _revokeRefreshTokenBestEffort(refreshToken);
      rethrow;
    } catch (_) {
      await _revokeRefreshTokenBestEffort(refreshToken);
      await _invalidateSession(notify: false);
      rethrow;
    }

    return session;
  }

  @override
  Future<AuthSession?> restoreSession() async {
    final stored = await _storage.read();
    if (!stored.hasTokens) return null;

    _accessToken = stored.accessToken;
    _refreshToken = stored.refreshToken;
    _applyAuthorizationHeader(_accessToken);
    final sessionVersion = _sessionVersion;

    try {
      if (_accessToken == null) {
        final refreshed = await refreshSession();
        if (refreshed == null) {
          throw const AuthSessionExpiredException();
        }
      }

      final response = await _dio.get<Object?>(
        '$baseUrl/auth/me',
        queryParameters: const <String, Object?>{'expand': 'merchant,courier'},
        options: Options(
          headers: const <String, String>{'Accept': apiAcceptHeader},
        ),
      );
      final data = _asMap(response.data);
      final accessToken = _accessToken;
      if (data == null || accessToken == null) {
        await _invalidateSession(notify: false);
        throw const AuthInvalidResponseException();
      }

      final session = _buildSession(
        data: data,
        accessToken: accessToken,
        refreshToken: _refreshToken,
        requestedRole: AppRole.courier,
        enforceRequestedRole: true,
      );
      final committed = await _commitSession(
        session,
        expectedVersion: sessionVersion,
      );
      if (!committed) return null;
      return session;
    } on AuthSessionExpiredException {
      rethrow;
    } on DioException catch (error) {
      if (resolveErrorStatusCode(error) == 401) {
        await _invalidateSession(notify: false);
        throw const AuthSessionExpiredException();
      }
      rethrow;
    } on AuthRoleMismatchException {
      await _invalidateSession(notify: false);
      throw const AuthSessionExpiredException();
    }
  }

  @override
  Future<AuthSession?> refreshSession() async {
    final inFlight = _refreshFuture;
    if (inFlight != null) return inFlight;

    final refresh = _performRefresh();
    _refreshFuture = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_refreshFuture, refresh)) {
        _refreshFuture = null;
      }
    }
  }

  Future<AuthSession?> _performRefresh() async {
    final refreshToken = _refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) return null;
    final sessionVersion = _sessionVersion;

    try {
      final response = await _dio.post<Object?>(
        '$baseUrl/auth/refresh',
        data: <String, Object?>{'refreshToken': refreshToken},
        options: Options(
          headers: const <String, String>{
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
      final data = _asMap(response.data);
      final accessToken = _readAccessToken(data);
      final nextRefreshToken = _readRefreshToken(data);
      if (data == null || accessToken == null || nextRefreshToken == null) {
        if (_isCurrentRefresh(sessionVersion, refreshToken)) {
          await _invalidateSession();
        }
        return null;
      }
      if (!_isCurrentRefresh(sessionVersion, refreshToken)) {
        await _revokeRefreshTokenBestEffort(nextRefreshToken);
        return null;
      }

      final session = _buildSession(
        data: data,
        accessToken: accessToken,
        refreshToken: nextRefreshToken,
        requestedRole: AppRole.courier,
        fallbackEmail: _currentSession?.user.email,
        enforceRequestedRole: true,
      );
      final committed = await _commitSession(
        session,
        expectedVersion: sessionVersion,
        expectedRefreshToken: refreshToken,
      );
      if (!committed) {
        await _revokeRefreshTokenBestEffort(nextRefreshToken);
        return null;
      }
      return session;
    } on DioException catch (error) {
      final statusCode = resolveErrorStatusCode(error);
      if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
        if (_isCurrentRefresh(sessionVersion, refreshToken)) {
          await _invalidateSession();
        }
        return null;
      }
      rethrow;
    } on AuthRoleMismatchException {
      if (_isCurrentRefresh(sessionVersion, refreshToken)) {
        await _invalidateSession();
      }
      return null;
    } on AuthInvalidResponseException {
      if (_isCurrentRefresh(sessionVersion, refreshToken)) {
        await _invalidateSession();
      }
      return null;
    } catch (_) {
      if (_isCurrentRefresh(sessionVersion, refreshToken)) {
        await _invalidateSession();
      }
      rethrow;
    }
  }

  bool _isCurrentRefresh(int version, String refreshToken) {
    return _sessionVersion == version && _refreshToken == refreshToken;
  }

  Future<void> _handleUnauthorized(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    if (resolveErrorStatusCode(error) != 401 ||
        _isAuthenticationRequest(error.requestOptions.uri)) {
      handler.next(error);
      return;
    }

    final request = error.requestOptions;
    final currentAuthorization = _accessToken == null
        ? null
        : 'Bearer $_accessToken';
    if (currentAuthorization == null ||
        request.headers['Authorization'] != currentAuthorization) {
      handler.next(error);
      return;
    }

    if (request.extra[_retriedAfterRefreshKey] == true) {
      await _invalidateSession();
      handler.next(error);
      return;
    }

    if (_refreshToken == null || _refreshToken!.isEmpty) {
      await _invalidateSession();
      handler.next(error);
      return;
    }

    try {
      final session = await refreshSession();
      if (session == null) {
        handler.next(error);
        return;
      }

      request.extra[_retriedAfterRefreshKey] = true;
      request.headers['Authorization'] = 'Bearer ${session.accessToken}';
      final response = await _dio.fetch<Object?>(request);
      handler.resolve(response);
    } on DioException catch (retryError) {
      if (resolveErrorStatusCode(retryError) == 401) {
        await _invalidateSession();
      }
      handler.next(retryError);
    } catch (_) {
      await _invalidateSession();
      handler.next(error);
    }
  }

  bool _isAuthenticationRequest(Uri uri) {
    final path = uri.path.toLowerCase();
    return path.endsWith('/auth/login') ||
        path.endsWith('/auth/register') ||
        path.endsWith('/auth/refresh') ||
        path.endsWith('/auth/logout') ||
        path.contains('/auth/password/reset/');
  }

  @override
  Future<AppUser> updateProfile(ProfileUpdate update) async {
    final previousSession = _currentSession;
    if (previousSession == null || _accessToken == null) {
      throw const AuthSessionExpiredException();
    }
    final sessionVersion = _sessionVersion;

    final response = await _dio.patch<Object?>(
      '$baseUrl/auth/me',
      data: update.toJson(),
      options: Options(
        headers: const <String, String>{
          'Accept': apiAcceptHeader,
          'Content-Type': apiJsonMediaType,
        },
      ),
    );
    final data = _asMap(response.data);
    if (data == null) {
      throw const AuthInvalidResponseException();
    }

    // The request may have gone through a token refresh, so read the tokens
    // again instead of reusing the ones captured before the call.
    final accessToken = _accessToken;
    if (accessToken == null || _sessionVersion != sessionVersion) {
      throw const AuthSessionExpiredException();
    }

    final rebuilt = _buildSession(
      data: data,
      accessToken: accessToken,
      refreshToken: _refreshToken,
      requestedRole: AppRole.courier,
      fallbackEmail: previousSession.user.email,
      enforceRequestedRole: true,
    );
    final previousUser = previousSession.user;
    final session = AuthSession(
      // `PATCH /auth/me` does not expand merchant or courier data.
      user: rebuilt.user.copyWith(
        customerId: rebuilt.user.customerId ?? previousUser.customerId,
        merchantId: rebuilt.user.merchantId ?? previousUser.merchantId,
        courierId: rebuilt.user.courierId ?? previousUser.courierId,
      ),
      accessToken: rebuilt.accessToken,
      refreshToken: rebuilt.refreshToken,
    );
    final committed = await _commitSession(
      session,
      expectedVersion: sessionVersion,
    );
    if (!committed) {
      throw const AuthSessionExpiredException();
    }
    return session.user;
  }

  @override
  Future<void> logout() async {
    final refreshToken = _refreshToken;
    await _invalidateSession();
    await _revokeRefreshTokenBestEffort(refreshToken);
  }

  Future<void> _revokeRefreshTokenBestEffort(String? refreshToken) async {
    if (refreshToken == null || refreshToken.isEmpty) return;

    try {
      await _dio.post<Object?>(
        '$baseUrl/auth/logout',
        data: <String, Object?>{'refreshToken': refreshToken},
        options: Options(
          headers: const <String, String>{
            'Accept': apiAcceptHeader,
            'Content-Type': apiJsonMediaType,
          },
        ),
      );
    } on DioException {
      // The local session is already gone, so logout remains best-effort.
    }
  }

  Future<bool> _commitSession(
    AuthSession session, {
    int? expectedVersion,
    String? expectedRefreshToken,
  }) {
    return _runSessionMutation<bool>(() async {
      if (!_matchesExpectedSession(
        expectedVersion: expectedVersion,
        expectedRefreshToken: expectedRefreshToken,
      )) {
        return false;
      }

      await _storage.save(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        role: session.user.role,
      );
      if (!_matchesExpectedSession(
        expectedVersion: expectedVersion,
        expectedRefreshToken: expectedRefreshToken,
      )) {
        await _clearStoredSession();
        return false;
      }

      _currentSession = session;
      _accessToken = session.accessToken;
      _refreshToken = session.refreshToken;
      _applyAuthorizationHeader(session.accessToken);
      _emitSession(session);
      return true;
    });
  }

  bool _matchesExpectedSession({
    required int? expectedVersion,
    required String? expectedRefreshToken,
  }) {
    if (expectedVersion != null && _sessionVersion != expectedVersion) {
      return false;
    }
    if (expectedRefreshToken != null && _refreshToken != expectedRefreshToken) {
      return false;
    }
    return true;
  }

  Future<void> _invalidateSession({bool notify = true}) {
    _sessionVersion += 1;
    _currentSession = null;
    _accessToken = null;
    _refreshToken = null;
    _applyAuthorizationHeader(null);

    return _runSessionMutation<void>(() async {
      await _clearStoredSession();
      if (notify) _emitSession(null);
    });
  }

  Future<void> _clearStoredSession() async {
    try {
      await _storage.clear();
    } catch (error) {
      debugPrint('No se pudo limpiar el almacenamiento seguro: $error');
    }
  }

  Future<T> _runSessionMutation<T>(Future<T> Function() mutation) {
    final operation = _sessionMutation.then<T>((_) => mutation());
    _sessionMutation = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  void _applyAuthorizationHeader(String? accessToken) {
    if (accessToken == null || accessToken.isEmpty) {
      _dio.options.headers.remove('Authorization');
      return;
    }
    _dio.options.headers['Authorization'] = 'Bearer $accessToken';
  }

  void _emitSession(AuthSession? session) {
    if (_sessionController.isClosed) return;
    _sessionController.add(session);
  }

  AuthSession _buildSession({
    required Map<String, dynamic> data,
    required String accessToken,
    required String? refreshToken,
    AppRole? requestedRole,
    String? fallbackEmail,
    required bool enforceRequestedRole,
  }) {
    final nestedUser = _asMap(data['user']);
    final userData = nestedUser ?? data;
    final jwtClaims = _decodeJwtPayload(accessToken);
    final availableRoles = _resolveAvailableRoles(
      data: data,
      userData: userData,
      jwtClaims: jwtClaims,
    );
    if (availableRoles.isEmpty) {
      throw const AuthRoleMismatchException(
        'Tu cuenta no tiene un rol habilitado para esta aplicación.',
      );
    }
    if (enforceRequestedRole &&
        requestedRole != null &&
        !availableRoles.contains(requestedRole)) {
      throw AuthRoleMismatchException(
        'Tu cuenta no tiene acceso al portal de ${requestedRole.label.toLowerCase()}.',
      );
    }

    final primaryRole = _resolvePrimaryRole(
      data: data,
      userData: userData,
      jwtClaims: jwtClaims,
    );
    final activeRole =
        requestedRole != null && availableRoles.contains(requestedRole)
        ? requestedRole
        : primaryRole ?? availableRoles.first;
    final email =
        _readString(userData, const <String>['email']) ??
        _readString(data, const <String>['email']) ??
        _readString(jwtClaims, const <String>['email']) ??
        fallbackEmail;
    if (email == null || email.trim().isEmpty) {
      throw const AuthInvalidResponseException();
    }

    return AuthSession(
      user: AppUser(
        email: email.trim(),
        role: activeRole,
        id: _readString(userData, const <String>['id', 'userId']),
        nickname: _readString(userData, const <String>['nickname']),
        phone: _readString(userData, const <String>['phone']),
        availableRoles: availableRoles,
        permissions: _resolvePermissions(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
        ),
        customerId: _resolveEntityId(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
          keys: const <String>[
            'customerId',
            'customer_id',
            'clientId',
            'client_id',
          ],
        ),
        merchantId: _resolveEntityId(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
          keys: const <String>[
            'merchantId',
            'merchant_id',
            'commerceId',
            'storeId',
          ],
          nestedKey: 'merchant',
        ),
        courierId: _resolveEntityId(
          data: data,
          userData: userData,
          jwtClaims: jwtClaims,
          keys: const <String>[
            'courierId',
            'courier_id',
            'driverId',
            'riderId',
          ],
          nestedKey: 'courier',
        ),
      ),
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  String? _readAccessToken(Map<String, dynamic>? data) {
    final tokens = _asMap(data?['tokens']);
    return _readString(tokens, const <String>[
          'accessToken',
          'access_token',
          'token',
        ]) ??
        _readString(data, const <String>[
          'accessToken',
          'access_token',
          'token',
        ]);
  }

  String? _readRefreshToken(Map<String, dynamic>? data) {
    final tokens = _asMap(data?['tokens']);
    return _readString(tokens, const <String>[
          'refreshToken',
          'refresh_token',
        ]) ??
        _readString(data, const <String>['refreshToken', 'refresh_token']);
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
      if (raw == null || raw is Map || raw is Iterable) continue;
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
    return _readRole(userData, const <String>[
          'activeRole',
          'role',
          'userRole',
          'userType',
        ]) ??
        _readRole(data, const <String>[
          'activeRole',
          'role',
          'userRole',
          'userType',
        ]) ??
        _readRole(jwtClaims, const <String>[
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

    for (final source in <Map<String, dynamic>?>[userData, data, jwtClaims]) {
      addRole(
        _readRole(source, const <String>[
          'activeRole',
          'role',
          'userRole',
          'userType',
        ]),
      );
      addRoles(
        _readRoles(source, const <String>[
          'roles',
          'roleNames',
          'availableRoles',
          'allowedRoles',
        ]),
      );
    }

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
    for (final source in <Map<String, dynamic>?>[userData, data, jwtClaims]) {
      permissions.addAll(
        _readStringList(source, const <String>[
          'permissions',
          'scopes',
          'scope',
          'scp',
          'authorities',
        ]),
      );
    }
    return List<String>.unmodifiable(permissions);
  }

  String? _resolveEntityId({
    required Map<String, dynamic> data,
    required Map<String, dynamic>? userData,
    required Map<String, dynamic>? jwtClaims,
    required List<String> keys,
    String? nestedKey,
  }) {
    final direct =
        _readString(userData, keys) ??
        _readString(data, keys) ??
        _readString(jwtClaims, keys);
    if (direct != null || nestedKey == null) return direct;

    final nested = _asMap(userData?[nestedKey]) ?? _asMap(data[nestedKey]);
    return _readString(nested, <String>['id', ...keys]);
  }

  AppRole? _readRole(Map<String, dynamic>? json, List<String> keys) {
    if (json == null) return null;
    for (final key in keys) {
      final roles = _rolesFromValue(json[key]);
      if (roles.isNotEmpty) return roles.first;
    }
    return null;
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
    if (value is Map) {
      final map = _asMap(value);
      if (map == null) return const <String>[];
      for (final key in const <String>[
        'name',
        'slug',
        'role',
        'permission',
        'scope',
      ]) {
        final values = _stringValuesFromObject(map[key]);
        if (values.isNotEmpty) return values;
      }
      return const <String>[];
    }
    if (value is Iterable) {
      return value
          .expand<String>(_stringValuesFromObject)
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

  void dispose() {
    _dio.interceptors.remove(_authInterceptor);
    unawaited(_sessionController.close());
  }
}
