import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/repositories/logistics_repository.dart';

/// A delivery attempt registered on the device that has not reached the
/// server yet. It is resent with the same operation id until the server
/// answers, so it is recorded once even if the first send did arrive.
@immutable
class PendingAttempt {
  const PendingAttempt({
    required this.shipmentId,
    required this.request,
    this.lastError,
  });

  final int shipmentId;
  final AttemptRequest request;
  final String? lastError;

  String get id => request.clientOperationId;

  PendingAttempt withError(String? error) => PendingAttempt(
    shipmentId: shipmentId,
    request: request,
    lastError: error,
  );

  Map<String, Object?> toJson() => {
    'shipmentId': shipmentId,
    'request': request.toJson(),
    if (lastError != null) 'lastError': lastError,
  };

  static PendingAttempt? fromJson(Object? json) {
    if (json is! Map) return null;
    final request = json['request'];
    final shipmentId = json['shipmentId'];
    if (request is! Map || shipmentId is! int) return null;
    try {
      return PendingAttempt(
        shipmentId: shipmentId,
        request: AttemptRequest.fromJson(Map<String, Object?>.from(request)),
        lastError: json['lastError'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Pending attempts per account, so another courier on the same phone never
/// sends them.
abstract interface class PendingAttemptStore {
  Future<List<PendingAttempt>> read(String accountId);

  Future<void> write(String accountId, List<PendingAttempt> attempts);
}

class SecurePendingAttemptStore implements PendingAttemptStore {
  SecurePendingAttemptStore({
    FlutterSecureStorage? storage,
    this.operationTimeout = const Duration(seconds: 3),
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const String _keyPrefix = 'logistics_pending_attempts_v1_';

  final FlutterSecureStorage _storage;
  final Duration operationTimeout;
  final InMemoryPendingAttemptStore _fallback = InMemoryPendingAttemptStore();
  bool _useFallback = false;

  String _key(String accountId) =>
      '$_keyPrefix${base64Url.encode(utf8.encode(accountId))}';

  @override
  Future<List<PendingAttempt>> read(String accountId) async {
    if (_useFallback) return _fallback.read(accountId);
    try {
      final raw = await _storage
          .read(key: _key(accountId))
          .timeout(operationTimeout);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(PendingAttempt.fromJson)
          .whereType<PendingAttempt>()
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TimeoutException catch (error) {
      return _degrade(error, () => _fallback.read(accountId));
    } on PlatformException catch (error) {
      return _degrade(error, () => _fallback.read(accountId));
    } on MissingPluginException catch (error) {
      return _degrade(error, () => _fallback.read(accountId));
    }
  }

  @override
  Future<void> write(String accountId, List<PendingAttempt> attempts) async {
    if (_useFallback) return _fallback.write(accountId, attempts);
    try {
      if (attempts.isEmpty) {
        await _storage.delete(key: _key(accountId)).timeout(operationTimeout);
      } else {
        await _storage
            .write(
              key: _key(accountId),
              value: jsonEncode(
                attempts.map((attempt) => attempt.toJson()).toList(),
              ),
            )
            .timeout(operationTimeout);
      }
    } on TimeoutException catch (error) {
      await _degrade(error, () => _fallback.write(accountId, attempts));
    } on PlatformException catch (error) {
      await _degrade(error, () => _fallback.write(accountId, attempts));
    } on MissingPluginException catch (error) {
      await _degrade(error, () => _fallback.write(accountId, attempts));
    }
  }

  Future<T> _degrade<T>(Object error, Future<T> Function() action) {
    if (!_useFallback) {
      _useFallback = true;
      debugPrint('Secure storage unavailable for pending attempts: $error');
    }
    return action();
  }
}

class InMemoryPendingAttemptStore implements PendingAttemptStore {
  final Map<String, String> _entries = <String, String>{};

  @override
  Future<List<PendingAttempt>> read(String accountId) async {
    final raw = _entries[accountId];
    if (raw == null) return const [];
    return (jsonDecode(raw) as List)
        .map(PendingAttempt.fromJson)
        .whereType<PendingAttempt>()
        .toList(growable: false);
  }

  @override
  Future<void> write(String accountId, List<PendingAttempt> attempts) async {
    // Stored as JSON so tests exercise the same round trip as the device.
    _entries[accountId] = jsonEncode(
      attempts.map((attempt) => attempt.toJson()).toList(),
    );
  }
}
