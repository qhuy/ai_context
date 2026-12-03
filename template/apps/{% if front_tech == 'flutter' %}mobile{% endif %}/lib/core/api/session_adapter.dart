import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/api/auth_transport.dart';
import 'package:app/core/logging/logger.dart';

/// The single HTTP transport of the API (rule stack-auth.md): every request of
/// the generated client goes through it. It adds the credentials of the
/// session, and sends nothing without one; a 401 triggers one shared renewal, then a single replay; a second
/// 401 is returned to the caller. An answer is read whole, and delivered only
/// to the session that sent the request. Every request ends within [timeout]:
/// past it, its exchange is cancelled and nothing of it is sent again, even
/// when the shared renewal it waited for ends later (the renewal itself goes
/// on, for the other requests).
final class SessionAdapter implements HttpClientAdapter {
  SessionAdapter({
    required this._inner,
    required this._transport,
    this.timeout = const Duration(seconds: 30),
    this._logger = const AppLogger(),
  });

  final HttpClientAdapter _inner;
  final AuthTransport _transport;
  final Duration timeout;
  final AppLogger _logger;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    final expired = Completer<void>();
    final cancel = cancelFuture == null
        ? expired.future
        : Future.any([cancelFuture, expired.future]);
    final work = _exchange(
      options,
      requestStream,
      cancel,
      () => expired.isCompleted,
    );
    // The deletion is the request that `hold` lets through: never waited for.
    final tracked = isAccountDeletion(options) ? work : _transport.track(work);
    return tracked
        .timeout(
          timeout,
          onTimeout: () {
            expired.complete();
            throw const ApiError.network();
          },
        )
        .then(_log, onError: _logFailure);
  }

  ResponseBody _log(ResponseBody response) {
    if (response.statusCode >= 400) {
      _logger.event(
        'api_error',
        code: '${response.statusCode}',
        requestId: ApiError.requestIdOf(
          response.headers['x-request-id']?.firstOrNull,
        ),
      );
    }
    return response;
  }

  Never _logFailure(Object error, StackTrace stack) {
    if (error is ApiError) _logger.event('api_error', code: error.code.wire);
    Error.throwWithStackTrace(error, stack);
  }

  Future<ResponseBody> _exchange(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void> cancelFuture,
    bool Function() expired,
  ) async {
    final started = _transport.generation;
    bool sameSession() => _transport.generation == started;
    final body = requestStream == null ? null : await _collect(requestStream);

    Future<String?> prepare() async {
      _transport.check(options);
      return _transport.authorization();
    }

    final sent = await prepare();
    // Every route the app calls needs a session: without one, nothing leaves.
    if (sent == null || !sameSession()) throw const ApiError.sessionEnded();
    if (expired()) throw const ApiError.network();
    final first = await _send(options, body, sent, cancelFuture);
    if (first.statusCode != 401) {
      if (!sameSession()) throw const ApiError.sessionEnded();
      return first;
    }
    if (!await _transport.renew(sent)) return first;
    final again = await prepare();
    if (again == null || !sameSession()) return first;
    // Past its time, a request is never sent again: the person was told it
    // failed, and may already have tried again.
    if (expired()) throw const ApiError.network();
    final second = await _send(options, body, again, cancelFuture);
    if (!sameSession()) throw const ApiError.sessionEnded();
    if (second.statusCode == 401) await _transport.reject(started);
    return second;
  }

  Future<ResponseBody> _send(
    RequestOptions options,
    Uint8List? body,
    String? authorization,
    Future<void>? cancelFuture,
  ) async {
    if (authorization == null) {
      options.headers.remove('Authorization');
    } else {
      options.headers['Authorization'] = authorization;
    }
    try {
      final response = await _inner.fetch(
        options,
        body == null ? null : Stream<Uint8List>.value(body),
        cancelFuture,
      );
      // Read whole before the session is checked again: nothing of it arrives
      // later.
      final bytes = await _collect(response.stream);
      return ResponseBody.fromBytes(
        bytes,
        response.statusCode,
        statusMessage: response.statusMessage,
        headers: response.headers,
        isRedirect: response.isRedirect,
      );
    } on ApiError {
      rethrow;
    } on Exception {
      throw const ApiError.network();
    }
  }

  static Future<Uint8List> _collect(Stream<Uint8List> stream) async {
    final builder = BytesBuilder(copy: false);
    await stream.forEach(builder.add);
    return builder.takeBytes();
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}
