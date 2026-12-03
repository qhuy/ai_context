import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/api/session_adapter.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/core/logging/logger.dart';

import '../../support/fakes.dart';

void main() {
  Future<
    ({Dio dio, FakeNetwork network, FakeProvider provider, List<String> logs})
  >
  client({Handler? api, Duration timeout = const Duration(seconds: 30)}) async {
    final f = fakeSession(api: api);
    await f.session.restore();
    await f.session.signIn();
    final logs = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = SessionAdapter(
        inner: f.network,
        transport: f.session,
        timeout: timeout,
        logger: AppLogger(logs.add),
      );
    return (dio: dio, network: f.network, provider: f.provider, logs: logs);
  }

  List<SentRequest> apiRequests(FakeNetwork n) =>
      n.requests.where((r) => r.uri.host == 'api.example.test').toList();

  test('adds the bearer token of the session to every request', () async {
    final c = await client(api: (_) => Reply.json(200, {'ok': true}));
    await c.dio.get<Object?>('/v1/me');
    expect(
      apiRequests(c.network).single.headers['Authorization'],
      'Bearer access-0',
    );
  });

  test('on a 401: one shared refresh, then a single replay', () async {
    final c = await client(
      api: (r) => r.headers['Authorization'] == 'Bearer access-0'
          ? Reply.problem(401, 'unauthenticated')
          : Reply.json(200, {'ok': true}),
    );
    final answers = await Future.wait([
      for (var i = 0; i < 3; i++) c.dio.get<Object?>('/v1/notes'),
    ]);
    expect(answers.map((a) => a.statusCode), [200, 200, 200]);
    expect(c.provider.refreshes, 1);
    expect(apiRequests(c.network).length, 6);
  });

  test('a second 401 is given to the caller: no refresh loop', () async {
    final c = await client(api: (_) => Reply.problem(401, 'unauthenticated'));
    await expectLater(
      c.dio.get<Object?>('/v1/notes'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
    expect(c.provider.refreshes, 1);
    expect(apiRequests(c.network).length, 2);
  });

  test('replays the body of a modifying request', () async {
    final bodies = <String>[];
    final c = await client(
      api: (r) {
        bodies.add(r.body);
        return bodies.length == 1
            ? Reply.problem(401, 'unauthenticated')
            : Reply.json(201, {'ok': true});
      },
    );
    await c.dio.post<Object?>('/v1/notes', data: {'title': 'A'});
    expect(bodies, ['{"title":"A"}', '{"title":"A"}']);
  });

  test('a 403 is given as is, without refresh nor sign-out', () async {
    final c = await client(api: (_) => Reply.problem(403, 'forbidden'));
    await expectLater(
      c.dio.get<Object?>('/v1/notes'),
      throwsA(isA<DioException>()),
    );
    expect(c.provider.refreshes, 0);
  });

  test(
    'the answer of a session that ended meanwhile is never delivered',
    () async {
      final gate = Completer<void>();
      final f = fakeSession(
        api: (_) async {
          await gate.future;
          return Reply.json(200, {'secret': 'of the previous account'});
        },
      );
      await f.session.restore();
      await f.session.signIn();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = SessionAdapter(
          inner: f.network,
          transport: f.session,
        );
      final pending = dio.get<Object?>('/v1/notes');
      await pumpEventQueue();
      await f.session.signOut();
      gate.complete();
      await expectLater(
        pending,
        throwsA(
          isA<DioException>().having(
            (e) => ApiError.fromDio(e).code,
            'code',
            ApiErrorCode.unauthenticated,
          ),
        ),
      );
    },
  );

  test(
    'a request that does not end in time fails as a network error',
    () async {
      final c = await client(
        api: (_) => Completer<Reply>().future,
        timeout: const Duration(milliseconds: 50),
      );
      await expectLater(
        c.dio.get<Object?>('/v1/notes'),
        throwsA(
          isA<DioException>().having(
            (e) => ApiError.fromDio(e).code,
            'code',
            ApiErrorCode.network,
          ),
        ),
      );
    },
  );

  test(
    'an unreachable server is a network error, logged by its code only',
    () async {
      final c = await client(api: (_) => throw const SocketLikeError());
      await expectLater(
        c.dio.get<Object?>('/v1/notes'),
        throwsA(
          isA<DioException>().having(
            (e) => ApiError.fromDio(e).code,
            'code',
            ApiErrorCode.network,
          ),
        ),
      );
      expect(c.logs, ['api_error code=network_error']);
    },
  );

  test(
    'an error answer is logged with its status and request id, never its body',
    () async {
      final c = await client(
        api: (_) => Reply.problem(503, 'unavailable', requestId: 'req-9'),
      );
      await expectLater(
        c.dio.get<Object?>('/v1/notes'),
        throwsA(isA<DioException>()),
      );
      expect(c.logs, ['api_error code=503 request=req-9']);
    },
  );

  test('past its time, a request is never sent again, even when the renewal ends later', () async {
    final c = await client(
      api: (r) => r.headers['Authorization'] == 'Bearer access-0'
          ? Reply.problem(401, 'unauthenticated')
          : Reply.json(201, {'ok': true}),
      timeout: const Duration(milliseconds: 100),
    );
    final held = Completer<void>();
    c.provider.holdRefresh = held;
    await expectLater(
      c.dio.post<Object?>('/v1/notes', data: {'title': 'A', 'body': ''}),
      throwsA(
        isA<DioException>().having(
          (e) => ApiError.fromDio(e).code,
          'code',
          ApiErrorCode.network,
        ),
      ),
    );
    held.complete();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(c.provider.refreshes, 1);
    expect(
      apiRequests(c.network).where((r) => r.method == 'POST'),
      hasLength(1),
    );
  });

  test('a request past its time has its exchange cancelled', () async {
    final c = await client(
      api: (_) => Completer<Reply>().future,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(c.dio.get<Object?>('/v1/notes'), throwsA(anything));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.network.cancelled.map((u) => u.path), ['/v1/notes']);
  });

  test('without a session, nothing is sent to the back', () async {
    final f = fakeSession(api: (_) => Reply.json(200, {'ok': true}));
    await f.session.restore();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = SessionAdapter(
        inner: f.network,
        transport: f.session,
      );
    await expectLater(
      dio.get<Object?>('/v1/me'),
      throwsA(
        isA<DioException>().having(
          (e) => ApiError.fromDio(e).code,
          'code',
          ApiErrorCode.unauthenticated,
        ),
      ),
    );
    expect(apiRequests(f.network), isEmpty);
  });

  test('a 401 again after a successful renewal ends the session', () async {
    final f = fakeSession(api: (_) => Reply.problem(401, 'unauthenticated'));
    await f.session.restore();
    await f.session.signIn();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = SessionAdapter(
        inner: f.network,
        transport: f.session,
      );
    await expectLater(dio.get<Object?>('/v1/me'), throwsA(isA<DioException>()));
    expect(f.provider.refreshes, 1);
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.store.values, isEmpty);
    expect(f.provider.revoked, isNotEmpty);
  });
}
