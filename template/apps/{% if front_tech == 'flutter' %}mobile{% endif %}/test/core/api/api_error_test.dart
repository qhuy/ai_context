import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';

Response<Object?> response(int status, Object? data, {String? requestId}) =>
    Response<Object?>(
      requestOptions: RequestOptions(path: '/v1/notes'),
      statusCode: status,
      data: data,
      headers: Headers.fromMap({
        if (requestId != null) 'x-request-id': [requestId],
      }),
    );

void main() {
  test(
    'reads the code, the request id and the invalid fields of a problem',
    () {
      final error = ApiError.fromResponse(
        response(422, {
          'type': 'about:blank',
          'title': 'Validation failed',
          'status': 422,
          'code': 'validation_failed',
          'errors': [
            {'field': 'title', 'message': 'must not be empty'},
          ],
        }, requestId: 'req-42'),
      );
      expect(error.code, ApiErrorCode.validationFailed);
      expect(error.requestId, 'req-42');
      expect(error.fields, {'title': 'invalid'});
      expect(error.isRefusal, isTrue);
    },
  );

  test('drops a request id that is not one, before it is shown or logged (MASVS-CODE-4)', () {
    for (final hostile in [
      'req-42\nlevel=error token=x',
      '<script>alert(1)</script>',
      'a' * 129,
      '',
      'id with spaces',
    ]) {
      final error = ApiError.fromResponse(
        response(503, {'code': 'unavailable'}, requestId: hostile),
      );
      expect(error.requestId, isNull, reason: hostile);
    }
    expect(
      ApiError.fromResponse(
        response(503, null, requestId: '0b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f'),
      ).requestId,
      '0b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f',
    );
  });

  test('reads a problem body given as text', () {
    final error = ApiError.fromResponse(
      response(403, jsonEncode({'code': 'forbidden', 'status': 403})),
    );
    expect(error.code, ApiErrorCode.forbidden);
  });

  for (final (status, code) in [
    (401, ApiErrorCode.unauthenticated),
    (403, ApiErrorCode.forbidden),
    (404, ApiErrorCode.notFound),
    (413, ApiErrorCode.payloadTooLarge),
    (429, ApiErrorCode.rateLimited),
    (503, ApiErrorCode.unavailable),
    (400, ApiErrorCode.badRequest),
    (500, ApiErrorCode.internalError),
  ]) {
    test('falls back on the status $status without a known code', () {
      final error = ApiError.fromResponse(
        response(status, {'code': 'something_else'}, requestId: 'r'),
      );
      expect(error.code, code);
      expect(error.requestId, 'r');
    });
  }

  test('a failure without answer is a network error', () {
    final error = ApiError.fromDio(
      DioException.connectionError(
        requestOptions: RequestOptions(path: '/'),
        reason: 'refused',
      ),
    );
    expect(error.code, ApiErrorCode.network);
    expect(error.status, 0);
  });

  test('an error thrown by the session transport is given back as is', () {
    final error = ApiError.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/'),
        error: const ApiError.sessionEnded(),
      ),
    );
    expect(error.code, ApiErrorCode.unauthenticated);
  });

  test('a success without body is an internal error, not data', () async {
    await expectLater(
      apiData<String>(
        Future.value(
          Response<String>(
            requestOptions: RequestOptions(path: '/'),
            statusCode: 200,
          ),
        ),
      ),
      throwsA(isA<ApiError>()),
    );
    // Its request id is filtered like the one of any other answer.
    for (final (raw, kept) in [
      ('req-7', 'req-7'),
      ('req-7\nlevel=error', null),
      ('<b>x</b>', null),
    ]) {
      await expectLater(
        apiData<String>(
          Future.value(
            Response<String>(
              requestOptions: RequestOptions(path: '/'),
              statusCode: 200,
              headers: Headers.fromMap({
                'x-request-id': [raw],
              }),
            ),
          ),
        ),
        throwsA(isA<ApiError>().having((e) => e.requestId, 'requestId', kept)),
      );
    }
  });
}
