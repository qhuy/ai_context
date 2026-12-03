import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:app/core/auth/authorization_agent.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/core/config/app_config.dart';
import 'package:app/core/logging/logger.dart';
import 'package:app/core/storage/secure_store.dart';

const issuer = 'https://id.example.test/realms/app';
const clientId = 'app';

AppConfig testConfig({
  String profile = 'production',
  String api = 'https://api.example.test',
  String oidcIssuer = issuer,
  String client = clientId,
}) => AppConfig.parse({
  'APP_PROFILE': profile,
  'API_BASE_URL': api,
  'OIDC_ISSUER': oidcIssuer,
  'OIDC_CLIENT_ID': client,
  'REDIRECT_SCHEME': 'com.example.app',
});

/// Secure storage in memory; [failWrites], [failDeletes] and [hang] simulate a
/// device that refuses or does not answer.
final class MemoryStore implements SecureStore {
  final Map<String, String> values = {};
  bool failWrites = false;
  bool failDeletes = false;
  bool failReads = false;
  Completer<void>? hang;

  Future<void> _wait() async {
    final pending = hang;
    if (pending != null) await pending.future;
  }

  @override
  Future<String?> read(String key) async {
    await _wait();
    if (failReads) throw Exception('keychain locked');
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    await _wait();
    if (failWrites) throw Exception('keychain refused');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    await _wait();
    if (failDeletes) throw Exception('keychain refused');
    values.remove(key);
  }
}

/// System browser that grants a code at once, or the outcome given.
final class FakeAgent implements AuthorizationAgent {
  FakeAgent([
    this.outcome = const AuthorizationGranted(
      code: 'code-1',
      codeVerifier: 'verifier-1',
    ),
  ]);

  AuthorizationOutcome outcome;
  final List<AuthorizationAsk> asks = [];

  @override
  Future<AuthorizationOutcome> authorize(AuthorizationAsk ask) async {
    asks.add(ask);
    return outcome;
  }
}

/// A request as the network received it.
final class SentRequest {
  SentRequest(this.method, this.uri, this.headers, this.body);

  final String method;
  final Uri uri;
  final Map<String, Object?> headers;
  final String body;

  Map<String, String> get form => Uri.splitQueryString(body);
  Object? get json => body.isEmpty ? null : jsonDecode(body);
}

/// An answer of the fake network.
final class Reply {
  const Reply(this.status, [this.body, this.headers = const {}]);

  Reply.json(
    this.status,
    Object? json, {
    Map<String, String> headers = const {},
  }) : body = jsonEncode(json),
       headers = {'content-type': 'application/json', ...headers};

  Reply.problem(
    this.status,
    String code, {
    String requestId = 'req-1',
    List<Map<String, String>> errors = const [],
  }) : body = jsonEncode({
         'type': 'about:blank',
         'title': code,
         'status': status,
         'code': code,
         if (errors.isNotEmpty) 'errors': errors,
       }),
       headers = {
         'content-type': 'application/problem+json',
         'x-request-id': requestId,
       };

  final int status;
  final String? body;
  final Map<String, String> headers;
}

typedef Handler = FutureOr<Reply> Function(SentRequest request);

/// Network of the tests, at the level of the HTTP adapter: the generated
/// client, the session transport and the OpenID Connect requests are the real
/// ones. [handler] answers; throwing simulates an unreachable server.
final class FakeNetwork implements HttpClientAdapter {
  FakeNetwork(this.handler);

  Handler handler;
  final List<SentRequest> requests = [];

  /// Requests the app cancelled before their answer.
  final List<Uri> cancelled = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    if (requestStream != null) await requestStream.forEach(bytes.addAll);
    final sent = SentRequest(
      options.method,
      options.uri,
      Map.of(options.headers),
      utf8.decode(bytes),
    );
    requests.add(sent);
    unawaited(cancelFuture?.then((_) => cancelled.add(options.uri)));
    final reply = await handler(sent);
    return ResponseBody.fromString(
      reply.body ?? '',
      reply.status,
      headers: {
        for (final entry in reply.headers.entries) entry.key: [entry.value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A signed-looking JWT carrying [claims] (the app never checks a signature:
/// the back does).
String jwt(Map<String, Object?> claims) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'RS256'})}.${part(claims)}.c2lnbmF0dXJl';
}

/// Identity provider of the tests: discovery, code exchange, refresh with
/// rotation and revocation, all counted.
final class FakeProvider {
  FakeProvider({
    this.base = issuer,
    this.nonce = 'nonce-1',
    this.client = clientId,
  });

  final String base;
  final String nonce;
  final String client;
  int refreshes = 0;
  int exchanges = 0;
  final List<String> revoked = [];
  bool rotate = true;
  String? refuseRefresh;
  String? refuseCode;
  bool unreachable = false;
  Completer<void>? holdRefresh;
  int expiresIn = 300;

  Map<String, Object?> get discovery => {
    'issuer': base,
    'authorization_endpoint': '$base/protocol/openid-connect/auth',
    'token_endpoint': '$base/protocol/openid-connect/token',
    'revocation_endpoint': '$base/protocol/openid-connect/revoke',
  };

  FutureOr<Reply>? handle(SentRequest request) {
    final path = request.uri.toString();
    if (!path.startsWith(base)) return null;
    if (unreachable) throw const SocketLikeError();
    if (path.endsWith('/.well-known/openid-configuration')) {
      return Reply.json(200, discovery);
    }
    if (path.endsWith('/token')) return _token(request);
    if (path.endsWith('/revoke')) {
      revoked.add(request.form['token'] ?? '');
      return const Reply(200);
    }
    return const Reply(404);
  }

  Future<Reply> _token(SentRequest request) async {
    final form = request.form;
    if (form['grant_type'] == 'authorization_code') {
      exchanges += 1;
      final refusal = refuseCode;
      if (refusal != null) return Reply.json(400, {'error': refusal});
      return Reply.json(200, {
        'access_token': 'access-0',
        'refresh_token': 'refresh-0',
        'expires_in': expiresIn,
        'id_token': jwt({
          'iss': base,
          'aud': client,
          'exp':
              DateTime.now()
                  .add(const Duration(minutes: 5))
                  .millisecondsSinceEpoch ~/
              1000,
          'nonce': nonce,
        }),
      });
    }
    refreshes += 1;
    final hold = holdRefresh;
    if (hold != null) await hold.future;
    final refusal = refuseRefresh;
    if (refusal != null) return Reply.json(400, {'error': refusal});
    return Reply.json(200, {
      'access_token': 'access-$refreshes',
      'refresh_token': rotate ? 'refresh-$refreshes' : form['refresh_token'],
      'expires_in': expiresIn,
    });
  }
}

/// What a socket failure looks like to the adapter.
final class SocketLikeError implements Exception {
  const SocketLikeError();
}

/// A session wired to fakes, as lib/app/composition.dart wires the real one.
({
  Session session,
  FakeNetwork network,
  FakeProvider provider,
  MemoryStore store,
  FakeAgent agent,
  List<String> logs,
})
fakeSession({
  AppConfig? config,
  Handler? api,
  DateTime Function()? now,
  AuthorizationAgent? agent,
}) {
  final provider = FakeProvider();
  final logs = <String>[];
  late final FakeNetwork network;
  network = FakeNetwork((request) {
    final fromProvider = provider.handle(request);
    if (fromProvider != null) return fromProvider;
    return api?.call(request) ?? const Reply(404);
  });
  final identity = Dio(BaseOptions(validateStatus: (_) => true))
    ..httpClientAdapter = network;
  final store = MemoryStore();
  final fakeAgent = FakeAgent();
  final session = Session(
    config: config ?? testConfig(),
    agent: agent ?? fakeAgent,
    store: store,
    oidc: OidcClient(http: identity, now: now),
    nonce: () => provider.nonce,
    now: now,
    logger: AppLogger(logs.add),
  );
  return (
    session: session,
    network: network,
    provider: provider,
    store: store,
    agent: fakeAgent,
    logs: logs,
  );
}
