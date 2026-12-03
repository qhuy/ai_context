import 'package:app/core/api/error_text.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/l10n/app_localizations.dart';

/// Texts of the errors of the account screens.
({String message, String? reference}) accountErrorText(
  AppLocalizations l10n,
  Object error,
) => switch (error) {
  ProviderUnavailable() => (
    message: l10n.accountSignInUnavailable,
    reference: null,
  ),
  SignInError(reason: 'storage') => (
    message: l10n.accountSignInStorage,
    reference: null,
  ),
  SignInError() => (message: l10n.accountSignInFailed, reference: null),
  _ => apiErrorText(l10n, error),
};
