import 'package:dio/dio.dart';

/// How the session carries its credentials (rule stack-auth.md). Only
/// lib/core/auth implements it; [SessionAdapter] is its only user.
abstract interface class AuthTransport {
  /// Changes at every end and start of a session: nothing of a request is sent,
  /// replayed or delivered under a session other than the one that created it.
  int get generation;

  /// Throws [ApiError.sessionEnded] while the account deletion holds every
  /// other request.
  void check(RequestOptions request);

  /// The `Authorization` header of the session (refreshed first when the
  /// access token is about to expire), or null without a session.
  Future<String?> authorization();

  /// Called once on a 401 with the header that was sent: true when the request
  /// may be replayed (credentials renewed, by this call or by another request
  /// meanwhile), false otherwise.
  Future<bool> renew(String? sent);

  /// The server refused credentials just renewed for the session [generation]:
  /// that session is over (signed out, revoked and erased), so that the user is
  /// sent back to the sign-in instead of staying in the signed-in zone.
  Future<void> reject(int generation);

  /// Declares a request under way, for [hold] to wait for it.
  Future<T> track<T>(Future<T> work);

  /// Refuses every request but the account deletion and waits for those
  /// already sent, so that nothing re-creates the deleted account (the back
  /// registers an account at any request of a live session); the result lets
  /// requests through again. Throws [ApiError.network] if they do not end in
  /// time.
  Future<void Function()> hold();
}

/// The account deletion is the only request [AuthTransport.hold] lets through.
bool isAccountDeletion(RequestOptions request) =>
    request.method.toUpperCase() == 'DELETE' &&
    request.uri.path.endsWith('/v1/me');
