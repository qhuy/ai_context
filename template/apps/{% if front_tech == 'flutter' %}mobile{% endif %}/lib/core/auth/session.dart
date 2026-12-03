import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:app/core/api/auth_transport.dart';
import 'package:app/core/auth/authorization_agent.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/request_gate.dart';
import 'package:app/core/auth/token_vault.dart';
import 'package:app/core/config/app_config.dart';
import 'package:app/core/logging/logger.dart';
import 'package:app/core/storage/secure_store.dart';

enum SessionStatus { restoring, signedOut, signedIn }

enum SignInResult { signedIn, cancelled }

/// Session of iOS and Android (AUT-5): Authorization Code + PKCE in the system
/// browser, tokens in the secure storage only, one shared refresh at a time,
/// revocation and purge at sign-out.
///
/// Three rules hold it together. The end of a session is local and immediate:
/// nothing is waited for before the user is signed out. A result belongs to the
/// session that asked for it ([generation]): late, it is revoked, never kept.
/// No wait is unbounded.
final class Session extends ChangeNotifier implements AuthTransport {
  Session({
    required this._config,
    required this._agent,
    required SecureStore store,
    required this._oidc,
    String Function()? nonce,
    DateTime Function()? now,
    RequestGate? gate,
    this._logger = const AppLogger(),
  }) : _nonce = nonce ?? _randomToken,
       _now = now ?? DateTime.now,
       _gate = gate ?? RequestGate(),
       _vault = TokenVault(store, storageKey) {
    _vault.addListener(notifyListeners);
  }

  static const storageKey = 'auth.tokens';
  static const refreshMargin = Duration(seconds: 30);
  static const providerTimeout = Duration(seconds: 15);
  static const revocationTimeout = Duration(seconds: 5);

  final AppConfig _config;
  final AuthorizationAgent _agent;
  final OidcClient _oidc;
  final String Function() _nonce;
  final DateTime Function() _now;
  final RequestGate _gate;
  final TokenVault _vault;
  final AppLogger _logger;

  SessionStatus _status = SessionStatus.restoring;
  Tokens? _tokens;
  int _generation = 0;
  Future<bool>? _refreshing;
  Endpoints? _endpoints;

  SessionStatus get status => _status;

  /// The device refused to erase the ended session (see [retryPurge]).
  bool get purgePending => _vault.erasurePending;

  @override
  int get generation => _generation;

  void _setStatus(SessionStatus next) {
    if (next == _status) return;
    _status = next;
    notifyListeners();
  }

  Future<Endpoints> _getEndpoints() async {
    final known = _endpoints;
    if (known != null) return known;
    final found = await _oidc
        .discover(_config.oidcIssuer, _config.allowsAddress)
        .timeout(
          providerTimeout,
          onTimeout: () => throw const ProviderUnavailable(),
        );
    return _endpoints = found;
  }

  // Best effort: a token that cannot be revoked expires at the provider
  // (docs/security-baseline.md, MASVS-AUTH-1).
  Future<void> _revokeQuietly(String refreshToken) async {
    try {
      await _oidc.revoke(
        await _getEndpoints(),
        clientId: _config.oidcClientId,
        refreshToken: refreshToken,
      );
    } on Exception {
      // Unreachable provider.
    }
  }

  // Ends the session here and now; returns what is left to revoke.
  Tokens? _close() {
    final ended = _tokens;
    _generation += 1;
    _tokens = null;
    _refreshing = null;
    _gate.open();
    _setStatus(SessionStatus.signedOut);
    notifyListeners();
    return ended;
  }

  // true: new tokens. false: refresh refused or not rotated (signed out and
  // erased), session ended meanwhile, or provider unreachable or failing
  // (session kept: the screen offers to try again). Rule stack-auth.md.
  Future<bool> _refreshTokens(Tokens current) async {
    final started = _generation;
    bool same() => started == _generation;
    try {
      final next = await _oidc.refresh(
        await _getEndpoints(),
        clientId: _config.oidcClientId,
        refreshToken: current.refreshToken,
      );
      if (!same()) {
        await _revokeQuietly(next.refreshToken);
        return false;
      }
      // In memory first: the provider has already consumed the previous
      // tokens, which the device must not keep either.
      _tokens = next;
      try {
        await _vault.write(_bound(next));
      } on Exception {
        if (same()) await _vault.erase();
      }
      return same();
    } on Exception catch (error) {
      _logger.event('refresh_failed', code: _codeOf(error));
      if (isRefusal(error) && same()) {
        _close();
        await _vault.erase();
      }
      return false;
    }
  }

  // One refresh at a time, shared. A caller stops waiting after a while; the
  // refresh goes on, and the next caller shares it.
  Future<bool> _refreshOnce() {
    final current = _tokens;
    if (current == null) return Future.value(false);
    var run = _refreshing;
    if (run == null) {
      late final Future<bool> created;
      created = _refreshTokens(current).whenComplete(() {
        if (identical(_refreshing, created)) _refreshing = null;
      });
      _refreshing = run = created;
    }
    return run.timeout(providerTimeout, onTimeout: () => false);
  }

  @override
  void check(RequestOptions request) =>
      _gate.check(deletion: isAccountDeletion(request));

  @override
  Future<String?> authorization() async {
    final current = _tokens;
    if (current != null &&
        !current.expiresAt.subtract(refreshMargin).isAfter(_now().toUtc())) {
      await _refreshOnce();
    }
    final tokens = _tokens;
    return tokens == null ? null : 'Bearer ${tokens.accessToken}';
  }

  @override
  Future<bool> renew(String? sent) async {
    final tokens = _tokens;
    if (tokens == null) return false;
    // Another request refreshed while this one was on its way: replay only.
    if (sent != 'Bearer ${tokens.accessToken}') return true;
    return _refreshOnce();
  }

  @override
  Future<void> reject(int generation) async {
    if (generation != _generation || _tokens == null) return;
    _logger.event('session_rejected');
    await signOut();
  }

  @override
  Future<T> track<T>(Future<T> work) => _gate.track(work);

  @override
  Future<void Function()> hold() => _gate.hold();

  /// [tokens] bound to the provider of the configuration, as they are kept.
  Tokens _bound(Tokens tokens) => tokens.boundTo(
    issuer: _config.oidcIssuer,
    clientId: _config.oidcClientId,
  );

  /// Reads the session kept on the device at start-up.
  Future<void> restore() async {
    try {
      final stored = await _vault.read();
      switch (stored) {
        case StoredTokens(:final tokens)
            when tokens.isFrom(
              issuer: _config.oidcIssuer,
              clientId: _config.oidcClientId,
            ):
          _tokens = tokens;
        case StoredTokens():
          // Kept for another provider or client (the configuration changed):
          // never sent to this one, erased before any request.
          _logger.event('session_other_provider');
          _tokens = null;
          await _vault.erase();
        case UnreadableSession():
          _tokens = null;
          await _vault.erase();
        case NoStoredSession():
          _tokens = null;
      }
    } on Exception {
      // Unreadable keychain: the user signs in again.
      _tokens = null;
    }
    _setStatus(
      _tokens == null ? SessionStatus.signedOut : SessionStatus.signedIn,
    );
  }

  /// Sign-in in the system browser; throws [SignInError] or
  /// [ProviderUnavailable] when it fails.
  Future<SignInResult> signIn() async {
    final found = await _getEndpoints();
    final expected = _nonce();
    final outcome = await _agent.authorize(
      AuthorizationAsk(
        authorizationEndpoint: found.authorizationEndpoint,
        tokenEndpoint: found.tokenEndpoint,
        clientId: _config.oidcClientId,
        redirectUri: _config.redirectUri,
        scopes: const ['openid'],
        nonce: expected,
      ),
    );
    final AuthorizationGranted granted;
    switch (outcome) {
      case AuthorizationCancelled():
        return SignInResult.cancelled;
      case AuthorizationFailed(:final reason):
        _logger.event('sign_in_failed', code: 'authorization');
        throw SignInError(reason);
      case final AuthorizationGranted value:
        granted = value;
    }
    final exchange = _oidc.exchangeCode(
      found,
      issuer: _config.oidcIssuer,
      clientId: _config.oidcClientId,
      redirectUri: _config.redirectUri,
      code: granted.code,
      codeVerifier: granted.codeVerifier,
      nonce: expected,
    );
    final Tokens next;
    try {
      next = await exchange.timeout(providerTimeout);
    } on TokenRefused {
      // The provider refused the code (expired, already used): sign in again.
      _logger.event('sign_in_failed', code: 'code_refused');
      throw const SignInError('code_refused');
    } on TimeoutException {
      // Late tokens are revoked, never kept.
      unawaited(
        exchange.then<void>(
          (late) => _revokeQuietly(late.refreshToken),
          onError: (Object _) {},
        ),
      );
      throw const ProviderUnavailable();
    }
    try {
      await _vault.write(_bound(next));
    } on Exception {
      await _revokeQuietly(next.refreshToken)
          .timeout(revocationTimeout, onTimeout: () {});
      throw const SignInError('storage');
    }
    _generation += 1;
    _tokens = next;
    _logger.event('signed_in');
    _setStatus(SessionStatus.signedIn);
    notifyListeners();
    return SignInResult.signedIn;
  }

  /// Signed out first, whatever the device and the provider do; then the
  /// refresh token is revoked and the device erased (rule stack-auth.md).
  Future<void> signOut() async {
    final ended = _close();
    _logger.event('signed_out');
    final erased = _vault.erase();
    if (ended != null) {
      await _revokeQuietly(ended.refreshToken)
          .timeout(revocationTimeout, onTimeout: () {});
    }
    await erased;
  }

  /// Asks the device again to erase an ended session; true once erased.
  Future<bool> retryPurge() async {
    if (_tokens == null) await _vault.erase();
    return !_vault.erasurePending;
  }

  @override
  void dispose() {
    _vault
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }

  static String _codeOf(Object error) => switch (error) {
    TokenRefused(:final code) => code,
    SignInError(:final reason) => reason,
    _ => 'provider_unavailable',
  };

  static String _randomToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
