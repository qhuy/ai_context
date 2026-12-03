import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'package:app/core/auth/authorization_agent.dart';

/// Scripted system browser of the scenario (CTR-5): it opens the authorization
/// page of the development provider with PKCE (S256) and a state, follows its
/// cookies, posts the credentials of the test user, checks the state and stops
/// at the redirect to the scheme of the app. Everything else is the real
/// session of the app.
final class FormBrowser implements AuthorizationAgent {
  FormBrowser({required this.user, required this.password});

  final String user;
  final String password;

  @override
  Future<AuthorizationOutcome> authorize(AuthorizationAsk ask) async {
    final verifier = _random(32);
    final state = _random(16);
    final challenge = base64Url
        .encode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
    final url = ask.authorizationEndpoint.replace(
      queryParameters: {
        'response_type': 'code',
        'client_id': ask.clientId,
        'redirect_uri': ask.redirectUri,
        'scope': ask.scopes.join(' '),
        'state': state,
        'nonce': ask.nonce,
        'prompt': 'login',
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );
    final client = HttpClient();
    final cookies = <String, String>{};
    try {
      final page = await _send(client, 'GET', url, cookies);
      final action = RegExp(
        r'<form[^>]*id="kc-form-login"[^>]*action="([^"]+)"',
      ).firstMatch(page.body)?[1];
      if (action == null) {
        return const AuthorizationFailed('sign_in_form_not_found');
      }
      final posted = await _send(
        client,
        'POST',
        Uri.parse(action.replaceAll('&amp;', '&')),
        cookies,
        form: {'username': user, 'password': password, 'credentialId': ''},
      );
      final location = posted.location;
      if (location == null || !location.startsWith(ask.redirectUri)) {
        return const AuthorizationFailed('no_redirect_to_the_app');
      }
      final back = Uri.parse(location);
      if (back.queryParameters['state'] != state) {
        return const AuthorizationFailed('state_mismatch');
      }
      final code = back.queryParameters['code'];
      if (code == null) return const AuthorizationFailed('code_missing');
      return AuthorizationGranted(code: code, codeVerifier: verifier);
    } finally {
      client.close(force: true);
    }
  }

  static Future<({String body, String? location})> _send(
    HttpClient client,
    String method,
    Uri url,
    Map<String, String> cookies, {
    Map<String, String>? form,
  }) async {
    final request = await client.openUrl(method, url);
    request.followRedirects = false;
    if (cookies.isNotEmpty) {
      request.headers.set(
        'Cookie',
        cookies.entries.map((c) => '${c.key}=${c.value}').join('; '),
      );
    }
    if (form != null) {
      request.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
      );
      request.write(Uri(queryParameters: form).query);
    }
    final response = await request.close();
    for (final cookie in response.cookies) {
      cookies[cookie.name] = cookie.value;
    }
    final body = await response.transform(utf8.decoder).join();
    return (body: body, location: response.headers.value('location'));
  }

  static String _random(int bytes) {
    final random = Random.secure();
    return base64Url
        .encode(List<int>.generate(bytes, (_) => random.nextInt(256)))
        .replaceAll('=', '');
  }
}
