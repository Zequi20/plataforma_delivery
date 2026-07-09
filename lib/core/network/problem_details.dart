import 'package:dio/dio.dart';

const String apiJsonMediaType = 'application/json';
const String problemJsonMediaType = 'application/problem+json';
const String apiAcceptHeader = '$apiJsonMediaType, $problemJsonMediaType';

class ProblemViolation {
  const ProblemViolation({this.path, this.message, this.code});

  final String? path;
  final String? message;
  final String? code;
}

class ProblemDetails {
  const ProblemDetails({
    this.type,
    this.title,
    this.status,
    this.detail,
    this.instance,
    this.violations = const <ProblemViolation>[],
    this.extensions = const <String, dynamic>{},
  });

  final String? type;
  final String? title;
  final int? status;
  final String? detail;
  final String? instance;
  final List<ProblemViolation> violations;
  final Map<String, dynamic> extensions;

  bool get hasProblemShape {
    return type != null ||
        title != null ||
        status != null ||
        detail != null ||
        instance != null ||
        violations.isNotEmpty;
  }

  String? get firstViolationMessage {
    for (final violation in violations) {
      final message = _normalizeText(violation.message);
      if (message != null) return message;
    }
    return null;
  }

  String? message({bool preferViolation = false}) {
    if (preferViolation) {
      final violationMessage = firstViolationMessage;
      if (violationMessage != null) return violationMessage;
    }
    return _normalizeText(detail) ??
        _normalizeText(title) ??
        (preferViolation ? null : firstViolationMessage);
  }
}

ProblemDetails? tryParseProblemDetails(Object? payload) {
  final map = _asMap(payload);
  if (map == null) return null;

  final details = ProblemDetails(
    type: _readString(map, const ['type']),
    title: _readString(map, const ['title']),
    status: _readInt(map, const ['status']),
    detail: _readString(map, const ['detail']),
    instance: _readString(map, const ['instance']),
    violations: _readViolations(map),
    extensions: _extractExtensions(map),
  );
  if (!details.hasProblemShape) return null;
  return details;
}

int? resolveErrorStatusCode(DioException error, {ProblemDetails? details}) {
  return error.response?.statusCode ?? details?.status;
}

extension DioProblemDetailsX on DioException {
  ProblemDetails? get problemDetails => tryParseProblemDetails(response?.data);
}

Map<String, dynamic> _extractExtensions(Map<String, dynamic> json) {
  const standardKeys = <String>{
    'type',
    'title',
    'status',
    'detail',
    'instance',
    'violations',
  };
  final extensions = <String, dynamic>{};
  for (final entry in json.entries) {
    if (standardKeys.contains(entry.key)) continue;
    extensions[entry.key] = entry.value;
  }
  return Map.unmodifiable(extensions);
}

List<ProblemViolation> _readViolations(Map<String, dynamic> json) {
  final rawViolations = _asList(json['violations']);
  if (rawViolations == null || rawViolations.isEmpty) {
    return const <ProblemViolation>[];
  }

  final violations = <ProblemViolation>[];
  for (final rawViolation in rawViolations) {
    final violationMap = _asMap(rawViolation);
    if (violationMap == null) continue;
    violations.add(
      ProblemViolation(
        path: _readString(violationMap, const ['path', 'field', 'property']),
        message: _readString(violationMap, const [
          'message',
          'detail',
          'error',
        ]),
        code: _readString(violationMap, const ['code', 'type']),
      ),
    );
  }
  return List.unmodifiable(violations);
}

Map<String, dynamic>? _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, dynamic item) => MapEntry(key.toString(), item));
  }
  return null;
}

List<Object?>? _asList(Object? value) {
  if (value is List<Object?>) return value;
  if (value is List) return value.cast<Object?>();
  return null;
}

String? _readString(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = _normalizeText(json[key]);
    if (value != null) return value;
  }
  return null;
}

int? _readInt(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final raw = json[key];
    if (raw == null) continue;
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final parsed = int.tryParse(trimmed);
      if (parsed != null) return parsed;
      final doubleValue = double.tryParse(trimmed);
      if (doubleValue != null) return doubleValue.round();
    }
  }
  return null;
}

String? _normalizeText(Object? value) {
  if (value == null) return null;
  if (value is String) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }
  if (value is List) {
    final parts = value
        .map(_normalizeText)
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return null;
    return parts.join(', ');
  }
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
