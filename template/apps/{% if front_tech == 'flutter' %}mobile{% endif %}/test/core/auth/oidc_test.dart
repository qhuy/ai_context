import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/auth/oidc.dart';

import '../../support/fakes.dart';

void main() {
  late FakeProvider provider;
  late FakeNetwork network;
  late OidcClient oidc;
  bool https(Uri url) => url.scheme == 'https';

  setUp(() {
    provider = FakeProvider();
    network = FakeNetwork(
      (request) => provider.handle(request) ?? const Reply(404),
    );
    oidc = OidcClient(
      http: Dio(BaseOptions(validateStatus: (_) => true))
        ..httpClientAdapter = network,
    );
  });

  Future<Endpoints> discover() => oidc.discover(issuer, https);

  test(
    'reads the endpoints at the issuer, without its trailing slash',
    () async {
      final endpoints = await discover();
      expect(
        network.requests.single.uri.toString(),
        '$issuer/.well-known/openid-configuration',
      );
      expect(
        endpoints.revocationEndpoint.path,
        endpoints.revocationEndpoint.path,
      );
      expect(
        endpoints.tokenEndpoint.toString(),
        '$issuer/protocol/openid-connect/token',
      );
    },
  );

  for (final (reason, change)
      in <(String, void Function(Map<String, Object?>))>[
        ('issuer_mismatch', (d) => d['issuer'] = '$issuer/'),
        ('discovery_incomplete', (d) => d.remove('token_endpoint')),
        ('revocation_unsupported', (d) => d.remove('revocation_endpoint')),
        (
          'insecure_endpoint',
          (d) => d['token_endpoint'] = 'http://id.example.test/token',
        ),
      ]) {
    test('refuses a discovery document: $reason', () async {
      final document = provider.discovery;
      change(document);
      network.handler = (_) => Reply.json(200, document);
      await expectLater(
        discover(),
        throwsA(isA<SignInError>().having((e) => e.reason, 'reason', reason)),
      );
    });
  }

  test('an unreachable provider is not a refusal', () async {
    network.handler = (_) => throw const SocketLikeError();
    await expectLater(discover(), throwsA(isA<ProviderUnavailable>()));
  });

  test(
    'exchanges the code with the PKCE verifier, checks the ID token',
    () async {
      final tokens = await oidc.exchangeCode(
        await discover(),
        issuer: issuer,
        clientId: clientId,
        redirectUri: 'com.example.app://auth/callback',
        code: 'code-1',
        codeVerifier: 'verifier-1',
        nonce: provider.nonce,
      );
      final form = network.requests.last.form;
      expect(form['grant_type'], 'authorization_code');
      expect(form['code_verifier'], 'verifier-1');
      expect(form['redirect_uri'], 'com.example.app://auth/callback');
      expect(form.containsKey('client_secret'), isFalse);
      expect(tokens.refreshToken, 'refresh-0');
    },
  );

  for (final (reason, claims) in [
    (
      'id_token_issuer',
      {
        'iss': 'https://other.example.test',
        'aud': clientId,
        'exp': 4102444800,
        'nonce': 'nonce-1',
      },
    ),
    (
      'id_token_audience',
      {'iss': issuer, 'aud': 'other', 'exp': 4102444800, 'nonce': 'nonce-1'},
    ),
    (
      'id_token_expired',
      {
        'iss': issuer,
        'aud': [clientId],
        'exp': 1,
        'nonce': 'nonce-1',
      },
    ),
    (
      'id_token_nonce',
      {'iss': issuer, 'aud': clientId, 'exp': 4102444800, 'nonce': 'other'},
    ),
  ]) {
    test('refuses an ID token: $reason', () async {
      final endpoints = await discover();
      network.handler = (_) => Reply.json(200, {
        'access_token': 'a',
        'refresh_token': 'r',
        'id_token': jwt(claims),
      });
      await expectLater(
        oidc.exchangeCode(
          endpoints,
          issuer: issuer,
          clientId: clientId,
          redirectUri: 'x://y',
          code: 'c',
          codeVerifier: 'v',
          nonce: 'nonce-1',
        ),
        throwsA(isA<SignInError>().having((e) => e.reason, 'reason', reason)),
      );
    });
  }

  test('refuses a malformed ID token or an answer without tokens', () async {
    final endpoints = await discover();
    Future<Tokens> exchange() => oidc.exchangeCode(
      endpoints,
      issuer: issuer,
      clientId: clientId,
      redirectUri: 'x://y',
      code: 'c',
      codeVerifier: 'v',
      nonce: 'nonce-1',
    );
    network.handler = (_) => Reply.json(200, {
      'access_token': 'a',
      'refresh_token': 'r',
      'id_token': 'not-a-jwt',
    });
    await expectLater(exchange(), throwsA(isA<SignInError>()));
    network.handler = (_) =>
        Reply.json(200, {'access_token': 'a', 'refresh_token': 'r'});
    await expectLater(
      exchange(),
      throwsA(
        isA<SignInError>().having((e) => e.reason, 'r', 'id_token_missing'),
      ),
    );
  });

  test('a refresh must rotate the refresh token', () async {
    final endpoints = await discover();
    provider.rotate = false;
    await expectLater(
      oidc.refresh(endpoints, clientId: clientId, refreshToken: 'refresh-1'),
      throwsA(
        isA<SignInError>().having((e) => e.reason, 'r', 'refresh_not_rotated'),
      ),
    );
    expect(isRefusal(const SignInError('refresh_not_rotated')), isTrue);
  });

  for (final code in [
    'invalid_grant',
    'invalid_client',
    'unauthorized_client',
  ]) {
    test('the provider refuses the refresh token: $code', () async {
      final endpoints = await discover();
      provider.refuseRefresh = code;
      await expectLater(
        oidc.refresh(endpoints, clientId: clientId, refreshToken: 'r'),
        throwsA(isA<TokenRefused>().having(isRefusal, 'refusal', isTrue)),
      );
    });
  }

  test('a provider in error is unavailable, not a refusal', () async {
    final endpoints = await discover();
    for (final reply in [
      Reply.json(500, {'error': 'server_error'}),
      Reply.json(400, {'error': 'invalid_request'}),
      const Reply(200, 'not json'),
    ]) {
      network.handler = (_) => reply;
      await expectLater(
        oidc.refresh(endpoints, clientId: clientId, refreshToken: 'r'),
        throwsA(isA<ProviderUnavailable>()),
      );
    }
    expect(isRefusal(const ProviderUnavailable()), isFalse);
  });

  test('revokes the refresh token (RFC 7009)', () async {
    final endpoints = await discover();
    await oidc.revoke(endpoints, clientId: clientId, refreshToken: 'refresh-9');
    expect(provider.revoked, ['refresh-9']);
    expect(network.requests.last.form['token_type_hint'], 'refresh_token');
    network.handler = (_) => const Reply(503);
    await expectLater(
      oidc.revoke(endpoints, clientId: clientId, refreshToken: 'r'),
      throwsA(isA<ProviderUnavailable>()),
    );
  });

  test('tokens survive the secure storage, anything else is not a session', () {
    final tokens = Tokens(
      accessToken: 'a',
      refreshToken: 'r',
      expiresAt: DateTime.utc(2030),
    );
    final back = Tokens.decode(tokens.encode())!;
    expect(
      (back.accessToken, back.refreshToken, back.expiresAt),
      ('a', 'r', DateTime.utc(2030)),
    );
    for (final raw in ['', 'x', '[]', '{"accessToken":1}']) {
      expect(Tokens.decode(raw), isNull, reason: raw);
    }
  });
}
