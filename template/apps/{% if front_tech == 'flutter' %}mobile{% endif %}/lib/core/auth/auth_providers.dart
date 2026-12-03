import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/core/auth/session.dart';

/// The session of the app, built once by lib/app/composition.dart (ARC-3).
final sessionProvider = Provider<Session>(
  (ref) => throw UnimplementedError('wired by lib/app/composition.dart'),
);

/// What screens may know of the session: never a token.
@immutable
final class SessionState {
  const SessionState({
    required this.status,
    required this.epoch,
    required this.purgePending,
  });

  final SessionStatus status;

  /// Changes at every start and end of a session: data cached under one
  /// session is never shown under another.
  final int epoch;
  final bool purgePending;

  @override
  bool operator ==(Object other) =>
      other is SessionState &&
      other.status == status &&
      other.epoch == epoch &&
      other.purgePending == purgePending;

  @override
  int get hashCode => Object.hash(status, epoch, purgePending);
}

final sessionStateProvider =
    NotifierProvider<SessionStateNotifier, SessionState>(
      SessionStateNotifier.new,
    );

final class SessionStateNotifier extends Notifier<SessionState> {
  @override
  SessionState build() {
    final session = ref.watch(sessionProvider);
    void sync() => state = _read(session);
    session.addListener(sync);
    ref.onDispose(() => session.removeListener(sync));
    return _read(session);
  }

  static SessionState _read(Session session) => SessionState(
    status: session.status,
    epoch: session.generation,
    purgePending: session.purgePending,
  );
}

/// Every provider of user data watches it: its cache is dropped at every end
/// of session (rule stack-auth.md, purge of all the caches of the user).
final sessionEpochProvider = Provider<int>(
  (ref) => ref.watch(sessionStateProvider.select((s) => s.epoch)),
);
