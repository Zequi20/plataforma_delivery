import 'package:dio/dio.dart';

import '../../../core/network/problem_details.dart';
import '../domain/repositories/deliveries_repository.dart';

OperationalMessageException operationalMessageExceptionFrom(Object error) {
  if (error is OperationalMessageException) return error;
  if (error is DioException) return operationalMessageExceptionFromDio(error);
  return const OperationalMessageException(
    'No pudimos enviar el mensaje. Intenta nuevamente.',
    failure: OperationalMessageFailure.unknown,
  );
}

OperationalMessageException operationalMessageExceptionFromDio(
  DioException error,
) {
  final details = error.problemDetails;
  final statusCode = resolveErrorStatusCode(error, details: details);
  final code = _readCode(details);
  final detail = details?.message(preferViolation: true);

  if (statusCode == 400 || statusCode == 422) {
    return OperationalMessageException(
      detail ?? 'Revisa el tipo y el texto del mensaje.',
      failure: OperationalMessageFailure.validation,
      statusCode: statusCode,
      code: code,
    );
  }
  if (statusCode == 401) {
    return OperationalMessageException(
      'Tu sesión venció. Vuelve a iniciar sesión para continuar.',
      failure: OperationalMessageFailure.unauthorized,
      statusCode: statusCode,
      code: code,
    );
  }
  if (statusCode == 403) {
    return OperationalMessageException(
      'No tienes permiso para enviar mensajes en este pedido.',
      failure: OperationalMessageFailure.forbidden,
      statusCode: statusCode,
      code: code,
    );
  }
  if (statusCode == 404) {
    return OperationalMessageException(
      'No se encontró el pedido solicitado.',
      failure: OperationalMessageFailure.notFound,
      statusCode: statusCode,
      code: code,
    );
  }
  if (statusCode == 409) {
    return OperationalMessageException(
      'El pedido ya no permite enviar mensajes.',
      failure: OperationalMessageFailure.orderStateConflict,
      statusCode: statusCode,
      code: code,
    );
  }
  if (statusCode == 429) {
    return OperationalMessageException(
      'Realizaste demasiados intentos. Espera un momento y vuelve a intentar.',
      failure: OperationalMessageFailure.rateLimited,
      statusCode: statusCode,
      code: code,
    );
  }

  final isNetwork =
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout;
  if (isNetwork || statusCode == null) {
    return OperationalMessageException(
      'No pudimos conectarnos. Revisa tu conexión e intenta nuevamente.',
      failure: OperationalMessageFailure.network,
      statusCode: statusCode,
      code: code,
    );
  }
  if (statusCode >= 500) {
    return OperationalMessageException(
      'El servicio no está disponible por el momento. Intenta más tarde.',
      failure: OperationalMessageFailure.server,
      statusCode: statusCode,
      code: code,
    );
  }
  return OperationalMessageException(
    'No pudimos enviar el mensaje. Intenta nuevamente.',
    failure: OperationalMessageFailure.unknown,
    statusCode: statusCode,
    code: code,
  );
}

String? _readCode(ProblemDetails? details) {
  final direct = details?.extensions['code'];
  if (direct != null && direct.toString().trim().isNotEmpty) {
    return direct.toString().trim();
  }
  for (final violation in details?.violations ?? const <ProblemViolation>[]) {
    final code = violation.code?.trim();
    if (code != null && code.isNotEmpty) return code;
  }
  return null;
}
