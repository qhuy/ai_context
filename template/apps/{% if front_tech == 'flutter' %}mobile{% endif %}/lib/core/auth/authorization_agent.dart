import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';

/// What the session asks the system browser for: an authorization code with
/// PKCE (S256), `state` checked by AppAuth, the nonce of the session.
@immutable
final class AuthorizationAsk {
  const AuthorizationAsk({
    required this.authorizationEndpoint,
    required this.tokenEndpoint,
    required this.clientId,
    required this.redirectUri,
    required this.scopes,
    required this.nonce,
  });

  final Uri authorizationEndpoint;
  final Uri tokenEndpoint;
  final String clientId;
  final String redirectUri;
  final List<String> scopes;
  final String nonce;
}

sealed class AuthorizationOutcome {
  const AuthorizationOutcome();
}

final class AuthorizationGranted extends AuthorizationOutcome {
  const AuthorizationGranted({required this.code, required this.codeVerifier});

  final String code;
  final String codeVerifier;
}

final class AuthorizationCancelled extends AuthorizationOutcome {
  const AuthorizationCancelled();
}

final class AuthorizationFailed extends AuthorizationOutcome {
  const AuthorizationFailed(this.reason);

  final String reason;
}

/// Opens the sign-in page of the provider and returns the authorization code.
/// The session depends on this interface only: the scenario of the pair
/// replaces the system browser by HTTP requests (e2e/).
abstract interface class AuthorizationAgent {
  Future<AuthorizationOutcome> authorize(AuthorizationAsk ask);
}

/// [AuthorizationAgent] of iOS and Android: `flutter_appauth` in the system
/// browser (ASWebAuthenticationSession without shared cookies on iOS, Custom
/// Tabs on Android), never an embedded web view (MASVS-PLATFORM-2). The code
/// is exchanged by the session, not here.
final class SystemBrowserAgent implements AuthorizationAgent {
  SystemBrowserAgent([FlutterAppAuth? appAuth])
    : _appAuth = appAuth ?? const FlutterAppAuth();

  final FlutterAppAuth _appAuth;

  @override
  Future<AuthorizationOutcome> authorize(AuthorizationAsk ask) async {
    try {
      final response = await _appAuth.authorize(
        AuthorizationRequest(
          ask.clientId,
          ask.redirectUri,
          serviceConfiguration: AuthorizationServiceConfiguration(
            authorizationEndpoint: ask.authorizationEndpoint.toString(),
            tokenEndpoint: ask.tokenEndpoint.toString(),
          ),
          scopes: ask.scopes,
          nonce: ask.nonce,
          promptValues: const ['login'],
          externalUserAgent:
              ExternalUserAgent.ephemeralAsWebAuthenticationSession,
          // Only reachable in development towards this machine: the
          // configuration refuses plain http otherwise.
          allowInsecureConnections: ask.authorizationEndpoint.scheme == 'http',
        ),
      );
      final code = response.authorizationCode;
      final verifier = response.codeVerifier;
      if (code == null || verifier == null) {
        return const AuthorizationFailed('authorization_incomplete');
      }
      return AuthorizationGranted(code: code, codeVerifier: verifier);
    } on FlutterAppAuthUserCancelledException {
      return const AuthorizationCancelled();
    } on FlutterAppAuthPlatformException catch (error) {
      return AuthorizationFailed(
        error.platformErrorDetails.error ?? 'authorization_failed',
      );
    } on PlatformException {
      return const AuthorizationFailed('authorization_failed');
    }
  }
}
