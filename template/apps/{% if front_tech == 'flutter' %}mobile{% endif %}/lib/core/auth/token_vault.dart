import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:app/core/auth/oidc.dart';
import 'package:app/core/storage/secure_store.dart';

/// The secure storage did not answer in time.
final class KeychainTimeout implements Exception {
  const KeychainTimeout();
}

/// What the device holds: nothing, a session, or something that is not one.
sealed class StoredSession {
  const StoredSession();
}

final class NoStoredSession extends StoredSession {
  const NoStoredSession();
}

final class UnreadableSession extends StoredSession {
  const UnreadableSession();
}

final class StoredTokens extends StoredSession {
  const StoredTokens(this.tokens);

  final Tokens tokens;
}

/// The tokens of the session on the device. One operation at a time, in the
/// order asked: the erasure of a session never falls on the tokens of the next
/// one. The caller waits [timeout] at most, whatever the keychain does.
final class TokenVault extends ChangeNotifier {
  TokenVault(
    this._store,
    this._key, {
    this.timeout = const Duration(seconds: 5),
  });

  final SecureStore _store;
  final String _key;
  final Duration timeout;
  Future<void> _queue = Future<void>.value();
  bool _erasurePending = false;

  /// The device refused to erase the session: the user is signed out all the
  /// same, is told so, and can ask for it again.
  bool get erasurePending => _erasurePending;

  void _setPending(bool value) {
    if (value == _erasurePending) return;
    _erasurePending = value;
    notifyListeners();
  }

  Future<T> _next<T>(Future<T> Function() operation) {
    final run = _queue.then((_) => operation());
    _queue = run.then<void>((_) {}, onError: (Object _) {});
    return run.timeout(timeout, onTimeout: () => throw const KeychainTimeout());
  }

  Future<StoredSession> read() async {
    final raw = await _next(() => _store.read(_key));
    if (raw == null || raw.isEmpty) return const NoStoredSession();
    final tokens = Tokens.decode(raw);
    return tokens == null ? const UnreadableSession() : StoredTokens(tokens);
  }

  /// Fails when the device refuses or does not answer in time; what it writes
  /// after that is erased like any ended session ([erase]: overwritten when
  /// the device refuses to remove it, told by [erasurePending]), so that a
  /// refused session leaves nothing behind unnoticed.
  Future<void> write(Tokens tokens) async {
    var refused = false;
    try {
      await _next(() async {
        if (refused) return;
        await _store.write(_key, tokens.encode());
        if (refused) {
          await _eraseNow();
          return;
        }
        _setPending(false);
      });
    } on Exception {
      refused = true;
      rethrow;
    }
  }

  /// Never fails: what the device did not erase is told by [erasurePending].
  /// When it refuses to remove, the value is overwritten with nothing.
  Future<void> erase() async {
    try {
      await _next(_eraseNow);
    } on Exception {
      _setPending(true);
    }
  }

  /// Removes the session; when the device refuses, overwrites it with nothing,
  /// sets [erasurePending] and throws.
  Future<void> _eraseNow() async {
    try {
      await _store.delete(_key);
      _setPending(false);
    } on Exception {
      try {
        await _store.write(_key, '');
      } on Exception {
        // The flag below tells it.
      }
      _setPending(true);
      rethrow;
    }
  }
}
