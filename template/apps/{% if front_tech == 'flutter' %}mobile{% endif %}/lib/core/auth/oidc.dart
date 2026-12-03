import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Addresses of the identity provider, read from its discovery document.
@immutable
final class Endpoints {
  const Endpoints({
    required this.authorizationEndpoint,
    required this.tokenEndpoint,
    required this.revocationEndpoint,
  });

  final Uri authorizationEndpoint;
  final Uri tokenEndpoint;
  final Uri revocationEndpoint;
}

/// Tokens of a session; kept in the secure storage only, with the issuer and
/// the client they were given to ([issuer], [clientId]).
@immutable
final class Tokens {
  const Tokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    this.issuer,
    this.clientId,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  /// Issuer and client the tokens come from; null until the session binds
  /// them, and in a session kept by an earlier version of the app.
  final String? issuer;
  final String? clientId;

  /// The same tokens, bound to the provider that gave them.
  Tokens boundTo({required String issuer, required String clientId}) => Tokens(
    accessToken: accessToken,
    refreshToken: refreshToken,
    expiresAt: expiresAt,
    issuer: issuer,
    clientId: clientId,
  );

  /// True when the tokens come from [issuer] for [clientId].
  bool isFrom({required String issuer, required String clientId}) =>
      this.issuer == issuer && this.clientId == clientId;

  String encode() => jsonEncode({
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'expiresAt': expiresAt.toUtc().millisecondsSinceEpoch,
    'issuer': ?issuer,
    'clientId': ?clientId,
  });

  /// Null when [raw] is not a session.
  static Tokens? decode(String raw) {
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, Object?>) return null;
      final access = value['accessToken'];
      final refresh = value['refreshToken'];
      final expires = value['expiresAt'];
      final issuer = value['issuer'];
      final client = value['clientId'];
      if (access is! String || refresh is! String || expires is! int) {
        return null;
      }
      return Tokens(
        accessToken: access,
        refreshToken: refresh,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(expires, isUtc: true),
        issuer: issuer is String ? issuer : null,
        clientId: client is String ? client : null,
      );
    } on FormatException {
      return null;
    }
  }
}

/// The sign-in or a renewal failed; [reason] is a stable code, never shown as
/// is nor logged with a value.
final class SignInError implements Exception {
  const SignInError(this.reason);

  final String reason;

  @override
  String toString() => 'SignInError($reason)';
}

/// The provider refused the token itself (RFC 6749 § 5.2).
final class TokenRefused implements Exception {
  const TokenRefused(this.code);

  final String code;

  @override
  String toString() => 'TokenRefused($code)';
}

/// The provider is unreachable or answered with an error that is not a
/// refusal: the session is kept and the screen offers to try again.
final class ProviderUnavailable implements Exception {
  const ProviderUnavailable();

  @override
  String toString() => 'ProviderUnavailable';
}

/// True when the provider refused the refresh token, or did not rotate it
/// (rule stack-auth.md): the session is then over.
bool isRefusal(Object error) =>
    error is TokenRefused ||
    (error is SignInError && error.reason == 'refresh_not_rotated');

/// OpenID Connect requests of the public client, over the HTTP client given
/// (the system browser only opens the authorization page).
final class OidcClient {
  OidcClient({required this._http, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Dio _http;
  final DateTime Function() _now;

  static const _refusals = {
    'invalid_grant',
    'invalid_client',
    'unauthorized_client',
  };

  /// Discovery document (OpenID Connect Discovery § 4), read at the issuer
  /// without its trailing slash; the issuer it declares must be exactly the
  /// configured one. Every announced address must be allowed by
  /// [allowsAddress] (https, MASVS-NETWORK-1), and a provider that cannot
  /// revoke is refused: sign-out revokes (rule stack-auth.md).
  Future<Endpoints> discover(
    String issuer,
    bool Function(Uri) allowsAddress,
  ) async {
    final base = issuer.replaceFirst(RegExp(r'/+$'), '');
    final document = await _json(
      () => _http.get<Object?>('$base/.well-known/openid-configuration'),
    );
    if (document['issuer'] != issuer) {
      throw const SignInError('issuer_mismatch');
    }
    final authorization = _uri(document['authorization_endpoint']);
    final token = _uri(document['token_endpoint']);
    if (authorization == null || token == null) {
      throw const SignInError('discovery_incomplete');
    }
    final revocation = _uri(document['revocation_endpoint']);
    if (revocation == null) throw const SignInError('revocation_unsupported');
    if (![authorization, token, revocation].every(allowsAddress)) {
      throw const SignInError('insecure_endpoint');
    }
    return Endpoints(
      authorizationEndpoint: authorization,
      tokenEndpoint: token,
      revocationEndpoint: revocation,
    );
  }

  /// Authorization code + PKCE verifier exchanged for tokens; the ID token
  /// received from the token endpoint over TLS (OpenID Connect Core § 3.1.3.7)
  /// is checked: issuer, audience, expiry and nonce.
  Future<Tokens> exchangeCode(
    Endpoints endpoints, {
    required String issuer,
    required String clientId,
    required String redirectUri,
    required String code,
    required String codeVerifier,
    required String nonce,
  }) async {
    final body = await _token(endpoints, {
      'grant_type': 'authorization_code',
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'code': code,
      'code_verifier': codeVerifier,
    });
    final idToken = body['id_token'];
    if (idToken is! String) throw const SignInError('id_token_missing');
    _checkIdToken(idToken, issuer: issuer, clientId: clientId, nonce: nonce);
    return _tokens(body);
  }

  /// One renewal; the refresh token must be rotated (rule stack-auth.md).
  Future<Tokens> refresh(
    Endpoints endpoints, {
    required String clientId,
    required String refreshToken,
  }) async {
    final body = await _token(endpoints, {
      'grant_type': 'refresh_token',
      'client_id': clientId,
      'refresh_token': refreshToken,
    });
    final next = body['refresh_token'];
    if (next is! String || next == refreshToken) {
      throw const SignInError('refresh_not_rotated');
    }
    return _tokens(body);
  }

  /// Token revocation (RFC 7009) of the refresh token.
  Future<void> revoke(
    Endpoints endpoints, {
    required String clientId,
    required String refreshToken,
  }) async {
    final Response<Object?> response;
    try {
      response = await _http.postUri<Object?>(
        endpoints.revocationEndpoint,
        data: {
          'client_id': clientId,
          'token': refreshToken,
          'token_type_hint': 'refresh_token',
        },
        options: _form,
      );
    } on DioException {
      throw const ProviderUnavailable();
    }
    if (response.statusCode != 200) throw const ProviderUnavailable();
  }

  static Options get _form => Options(
    contentType: Headers.formUrlEncodedContentType,
    responseType: ResponseType.plain,
    validateStatus: (_) => true,
    followRedirects: false,
  );

  Future<Map<String, Object?>> _token(
    Endpoints endpoints,
    Map<String, String> form,
  ) async {
    final Response<Object?> response;
    try {
      response = await _http.postUri<Object?>(
        endpoints.tokenEndpoint,
        data: form,
        options: _form,
      );
    } on DioException {
      throw const ProviderUnavailable();
    }
    final body = _decode(response.data);
    final status = response.statusCode ?? 0;
    if (status == 200 && body != null) return body;
    final error = body?['error'];
    if ((status == 400 || status == 401) &&
        error is String &&
        _refusals.contains(error)) {
      throw TokenRefused(error);
    }
    throw const ProviderUnavailable();
  }

  Future<Map<String, Object?>> _json(
    Future<Response<Object?>> Function() request,
  ) async {
    final Response<Object?> response;
    try {
      response = await request();
    } on DioException {
      throw const ProviderUnavailable();
    }
    final body = _decode(response.data);
    if (response.statusCode != 200 || body == null) {
      throw const ProviderUnavailable();
    }
    return body;
  }

  Tokens _tokens(Map<String, Object?> body) {
    final access = body['access_token'];
    final refresh = body['refresh_token'];
    if (access is! String) throw const SignInError('access_token_missing');
    if (refresh is! String) throw const SignInError('refresh_token_missing');
    final expiresIn = body['expires_in'];
    final seconds = expiresIn is int ? expiresIn : 60;
    return Tokens(
      accessToken: access,
      refreshToken: refresh,
      expiresAt: _now().toUtc().add(Duration(seconds: seconds)),
    );
  }

  void _checkIdToken(
    String idToken, {
    required String issuer,
    required String clientId,
    required String nonce,
  }) {
    final claims = _payload(idToken);
    final audience = claims['aud'];
    final audiences = audience is List<Object?> ? audience : [audience];
    final expiry = claims['exp'];
    if (claims['iss'] != issuer) throw const SignInError('id_token_issuer');
    if (!audiences.contains(clientId)) {
      throw const SignInError('id_token_audience');
    }
    if (expiry is! int ||
        !DateTime.fromMillisecondsSinceEpoch(
          expiry * 1000,
          isUtc: true,
        ).isAfter(_now().toUtc())) {
      throw const SignInError('id_token_expired');
    }
    if (claims['nonce'] != nonce) throw const SignInError('id_token_nonce');
  }

  static Map<String, Object?> _payload(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) throw const SignInError('id_token_malformed');
    try {
      final json = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final claims = jsonDecode(json);
      if (claims is Map<String, Object?>) return claims;
    } on FormatException {
      // Falls through.
    }
    throw const SignInError('id_token_malformed');
  }

  static Map<String, Object?>? _decode(Object? data) {
    Object? value = data;
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return null;
      }
    }
    return value is Map<String, Object?> ? value : null;
  }

  static Uri? _uri(Object? value) {
    if (value is! String) return null;
    final url = Uri.tryParse(value);
    return url != null && url.hasScheme && url.host.isNotEmpty ? url : null;
  }
}
