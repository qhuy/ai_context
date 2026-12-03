import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:app/core/auth/authorization_agent.dart';

final class MockAppAuth extends Mock implements FlutterAppAuth {}

void main() {
  setUpAll(
    () => registerFallbackValue(AuthorizationRequest('c', 'r', issuer: 'i')),
  );

  final ask = AuthorizationAsk(
    authorizationEndpoint: Uri.parse('https://id.example.test/auth'),
    tokenEndpoint: Uri.parse('https://id.example.test/token'),
    clientId: 'app',
    redirectUri: 'com.example.app://auth/callback',
    scopes: const ['openid'],
    nonce: 'nonce-1',
  );

  test('opens the system browser, without shared cookies, with the nonce and prompt=login', () async {
    final appAuth = MockAppAuth();
    when(() => appAuth.authorize(any())).thenAnswer(
      (_) async => const AuthorizationResponse(
        authorizationCode: 'code',
        codeVerifier: 'verifier',
      ),
    );
    final outcome = await SystemBrowserAgent(appAuth).authorize(ask);
    expect(
      outcome,
      isA<AuthorizationGranted>().having(
        (g) => g.codeVerifier,
        'verifier',
        'verifier',
      ),
    );
    final request =
        verify(() => appAuth.authorize(captureAny())).captured.single
            as AuthorizationRequest;
    expect(request.nonce, 'nonce-1');
    expect(request.promptValues, ['login']);
    expect(
      request.externalUserAgent,
      ExternalUserAgent.ephemeralAsWebAuthenticationSession,
    );
    expect(request.allowInsecureConnections, isFalse);
    expect(
      request.serviceConfiguration?.authorizationEndpoint,
      'https://id.example.test/auth',
    );
  });

  test('a cancelled browser, an error, an incomplete answer', () async {
    final appAuth = MockAppAuth();
    final agent = SystemBrowserAgent(appAuth);
    when(() => appAuth.authorize(any())).thenThrow(
      FlutterAppAuthUserCancelledException(
        code: 'user_cancelled',
        platformErrorDetails: FlutterAppAuthPlatformErrorDetails(),
      ),
    );
    expect(await agent.authorize(ask), isA<AuthorizationCancelled>());
    when(() => appAuth.authorize(any())).thenThrow(
      FlutterAppAuthPlatformException(
        code: 'x',
        platformErrorDetails: FlutterAppAuthPlatformErrorDetails(
          error: 'access_denied',
        ),
      ),
    );
    expect(
      await agent.authorize(ask),
      isA<AuthorizationFailed>().having((f) => f.reason, 'r', 'access_denied'),
    );
    when(() => appAuth.authorize(any()))
        .thenThrow(PlatformException(code: 'other'));
    expect(await agent.authorize(ask), isA<AuthorizationFailed>());
    when(() => appAuth.authorize(any())).thenAnswer(
      (_) async => const AuthorizationResponse(authorizationCode: 'c'),
    );
    expect(
      await agent.authorize(ask),
      isA<AuthorizationFailed>().having(
        (f) => f.reason,
        'r',
        'authorization_incomplete',
      ),
    );
  });
}
