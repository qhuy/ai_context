import 'dart:async';

import 'package:app/core/api/api_error.dart';

/// Gate of [AuthTransport.hold]: while closed, only the account deletion goes
/// through. Requests already sent are counted, since cancelling them does not
/// stop the back from serving them, and the back registers an account again at
/// any request of a live session.
final class RequestGate {
  RequestGate({this.timeout = const Duration(seconds: 10)});

  /// How long an account deletion waits for the requests already sent.
  final Duration timeout;

  // The last one to close the gate; an earlier one never reopens it.
  Object? _closedBy;
  final Set<Future<Object?>> _pending = {};

  bool get isClosed => _closedBy != null;

  void open() => _closedBy = null;

  void check({required bool deletion}) {
    if (_closedBy != null && !deletion) throw const ApiError.sessionEnded();
  }

  Future<T> track<T>(Future<T> work) {
    _pending.add(work);
    void done() => _pending.remove(work);
    unawaited(work.then<void>((_) => done(), onError: (Object _) => done()));
    return work;
  }

  Future<void Function()> hold() async {
    final holder = Object();
    void release() {
      if (identical(_closedBy, holder)) _closedBy = null;
    }

    _closedBy = holder;
    final waiting = [
      for (final work in _pending)
        work.then<void>((_) {}, onError: (Object _) {}),
    ];
    try {
      await Future.wait(waiting).timeout(timeout);
    } on TimeoutException {
      release();
      throw const ApiError.network();
    }
    return release;
  }
}
