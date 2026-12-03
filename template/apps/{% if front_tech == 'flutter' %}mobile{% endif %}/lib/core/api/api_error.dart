import 'dart:convert';

import 'package:dio/dio.dart';

/// Stable error codes of the contract (`ErrorCode` of apps/api/openapi.yaml),
/// plus [network] when no answer arrived.
enum ApiErrorCode {
  badRequest('bad_request'),
  invalidCursor('invalid_cursor'),
  unauthenticated('unauthenticated'),
  forbidden('forbidden'),
  csrfFailed('csrf_failed'),
  notFound('not_found'),
  methodNotAllowed('method_not_allowed'),
  payloadTooLarge('payload_too_large'),
  unsupportedMediaType('unsupported_media_type'),
  validationFailed('validation_failed'),
  rateLimited('rate_limited'),
  internalError('internal_error'),
  unavailable('unavailable'),
  network('network_error');

  const ApiErrorCode(this.wire);

  final String wire;

  static ApiErrorCode? fromWire(Object? value) {
    for (final code in values) {
      if (code != network && code.wire == value) return code;
    }
    return null;
  }

  static ApiErrorCode fromStatus(int status) => switch (status) {
    401 => unauthenticated,
    403 => forbidden,
    404 => notFound,
    413 => payloadTooLarge,
    429 => rateLimited,
    503 => unavailable,
    >= 400 && < 500 => badRequest,
    _ => internalError,
  };
}

/// Error of an API call, built from the `application/problem+json` body of
/// the contract (RFC 9457) by this module only (rule tech-flutter.md). Screens
/// translate [code]; [requestId] is the support reference shown with every
/// error the server answered; [fields] names the invalid fields, never with
/// the English text of the server.
final class ApiError implements Exception {
  const ApiError({
    required this.status,
    required this.code,
    this.requestId,
    this.fields = const {},
  });

  /// The session that sent the request has ended: its answer is not delivered.
  const ApiError.sessionEnded()
    : status = 401,
      code = ApiErrorCode.unauthenticated,
      requestId = null,
      fields = const {};

  /// No answer: network failure or timeout.
  const ApiError.network()
    : status = 0,
      code = ApiErrorCode.network,
      requestId = null,
      fields = const {};

  /// Reads the status, the `X-Request-Id` header and the problem body.
  factory ApiError.fromResponse(Response<Object?> response) {
    final status = response.statusCode ?? 0;
    final requestId = requestIdOf(response.headers.value('x-request-id'));
    final problem = _asMap(response.data);
    final code =
        ApiErrorCode.fromWire(problem?['code']) ??
        ApiErrorCode.fromStatus(status);
    return ApiError(
      status: status,
      code: code,
      requestId: requestId,
      fields: _fields(problem?['errors']),
    );
  }

  /// The `X-Request-Id` of an answer, kept only when it looks like one (letters,
  /// digits, `.`, `_`, `:` and `-`, 128 characters at most): it is shown to the
  /// person and written to the log, so anything else from the network is
  /// dropped (MASVS-CODE-4).
  static String? requestIdOf(String? raw) =>
      raw != null && _requestId.hasMatch(raw) ? raw : null;

  static final _requestId = RegExp(r'^[A-Za-z0-9._:-]{1,128}$');

  /// Converts what the HTTP client threw.
  factory ApiError.fromDio(DioException error) {
    final cause = error.error;
    if (cause is ApiError) return cause;
    final response = error.response;
    if (response != null && error.type == DioExceptionType.badResponse) {
      return ApiError.fromResponse(response);
    }
    return const ApiError.network();
  }

  final int status;
  final ApiErrorCode code;
  final String? requestId;
  final Map<String, String> fields;

  /// A 4xx the server answered: the request was refused, nothing changed.
  bool get isRefusal => status >= 400 && status < 500;

  @override
  String toString() => 'ApiError($status ${code.wire})';

  static Map<String, Object?>? _asMap(Object? data) {
    Object? value = data;
    if (value is List<int>) value = utf8.decode(value, allowMalformed: true);
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return null;
      }
    }
    return value is Map<String, Object?> ? value : null;
  }

  static Map<String, String> _fields(Object? errors) {
    if (errors is! List<Object?>) return const {};
    return {
      for (final item in errors)
        if (item is Map<String, Object?> && item['field'] is String)
          item['field']! as String: 'invalid',
    };
  }
}

/// Result of a call of the generated client: its data, or an [ApiError].
Future<T> apiData<T>(Future<Response<T>> call) async {
  try {
    final response = await call;
    final data = response.data;
    if (data == null) {
      throw ApiError(
        status: response.statusCode ?? 0,
        code: ApiErrorCode.internalError,
        requestId: ApiError.requestIdOf(response.headers.value('x-request-id')),
      );
    }
    return data;
  } on DioException catch (error) {
    throw ApiError.fromDio(error);
  }
}

/// A call of the generated client that answers no body (204).
Future<void> apiDone(Future<Response<void>> call) async {
  try {
    await call;
  } on DioException catch (error) {
    throw ApiError.fromDio(error);
  }
}
