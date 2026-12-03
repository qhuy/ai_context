import 'package:app/core/api/api_error.dart';
import 'package:app/l10n/app_localizations.dart';

/// The text of an API error, from its stable code only (rule tech-flutter.md:
/// no screen reads a body nor an HTTP status), and the support reference of
/// the server when it answered.
({String message, String? reference}) apiErrorText(
  AppLocalizations l10n,
  Object error,
) {
  if (error is! ApiError) {
    return (message: l10n.commonErrorGeneric, reference: null);
  }
  final message = switch (error.code) {
    ApiErrorCode.network => l10n.commonErrorNetwork,
    ApiErrorCode.unauthenticated => l10n.commonErrorSessionExpired,
    ApiErrorCode.forbidden ||
    ApiErrorCode.csrfFailed => l10n.commonErrorForbidden,
    ApiErrorCode.notFound => l10n.commonErrorNotFound,
    ApiErrorCode.rateLimited => l10n.commonErrorRateLimited,
    ApiErrorCode.unavailable => l10n.commonErrorUnavailable,
    ApiErrorCode.validationFailed ||
    ApiErrorCode.badRequest ||
    ApiErrorCode.invalidCursor => l10n.commonErrorInvalid,
    ApiErrorCode.payloadTooLarge => l10n.commonErrorTooLarge,
    ApiErrorCode.methodNotAllowed ||
    ApiErrorCode.unsupportedMediaType ||
    ApiErrorCode.internalError => l10n.commonErrorGeneric,
  };
  return (message: message, reference: error.requestId);
}
