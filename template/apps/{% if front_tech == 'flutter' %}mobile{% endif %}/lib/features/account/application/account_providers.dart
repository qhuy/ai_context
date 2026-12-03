import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/api/request_cancel.dart';
import 'package:app/core/auth/auth_providers.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/features/account/data/account_repository.dart';
import 'package:app/features/account/domain/account.dart';

/// The profile of the user of one session ([sessionEpochProvider]): never
/// shown under another session, not even while it loads; its read is
/// cancelled when the profile is no longer shown.
final profileProvider = FutureProvider.autoDispose.family<Account, int>(
  (ref, epoch) =>
      ref.watch(accountRepositoryProvider).me(cancel: RequestCancel.of(ref)),
);

/// What the account actions are doing.
sealed class AccountAction {
  const AccountAction();
}

final class AccountIdle extends AccountAction {
  const AccountIdle();
}

final class AccountSigningIn extends AccountAction {
  const AccountSigningIn();
}

final class AccountSigningOut extends AccountAction {
  const AccountSigningOut();
}

final class AccountDeleting extends AccountAction {
  const AccountDeleting();
}

/// [error] is a [SignInError], a [ProviderUnavailable] or an [ApiError].
final class AccountFailed extends AccountAction {
  const AccountFailed(this.error);

  final Object error;
}

/// The deletion was sent but its result is unknown: the session was ended
/// all the same, since the account may be gone.
final class AccountDeletionUnknown extends AccountAction {
  const AccountDeletionUnknown();
}

final accountActionProvider =
    NotifierProvider<AccountController, AccountAction>(AccountController.new);

/// Sign-in, sign-out and account deletion. The screens call it; it never
/// touches a token.
final class AccountController extends Notifier<AccountAction> {
  @override
  AccountAction build() => const AccountIdle();

  Session get _session => ref.read(sessionProvider);

  bool get _busy =>
      state is AccountSigningIn ||
      state is AccountSigningOut ||
      state is AccountDeleting;

  // Every change of state after a wait checks that the controller is still
  // there (the app may have been closed meanwhile).
  void _set(AccountAction next) {
    if (ref.mounted) state = next;
  }

  Future<void> signIn() async {
    if (_busy) return;
    state = const AccountSigningIn();
    try {
      await _session.signIn();
      _set(const AccountIdle());
    } on SignInError catch (error) {
      _set(AccountFailed(error));
    } on ProviderUnavailable catch (error) {
      _set(AccountFailed(error));
    } on Exception catch (error) {
      // Any other failure ends the attempt too: the button is usable again.
      _set(AccountFailed(error));
    }
  }

  Future<void> signOut() async {
    if (_busy) return;
    state = const AccountSigningOut();
    await _session.signOut();
    _set(const AccountIdle());
  }

  /// `DELETE /v1/me`, then sign-out and purge (PRV-1). From the deletion to
  /// the end of the session every other request is refused here, since the
  /// back registers an account again at any request of a live session. A
  /// refusal (4xx) keeps the session; any other failure ends it without
  /// reading anything, since the account may be gone.
  Future<void> deleteAccount() async {
    if (_busy) return;
    state = const AccountDeleting();
    final void Function() release;
    try {
      release = await _session.hold();
    } on ApiError catch (error) {
      _set(AccountFailed(error));
      return;
    }
    try {
      await ref.read(accountRepositoryProvider).deleteMe();
    } on ApiError catch (error) {
      if (error.isRefusal) {
        release();
        _set(AccountFailed(error));
        return;
      }
      release();
      await _session.signOut();
      _set(const AccountDeletionUnknown());
      return;
    }
    release();
    await _session.signOut();
    _set(const AccountIdle());
  }

  /// Asks the device again to erase the ended session.
  Future<void> retryPurge() => _session.retryPurge();
}
