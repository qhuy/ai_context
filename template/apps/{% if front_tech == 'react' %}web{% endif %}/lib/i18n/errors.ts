import type { TFunction } from 'i18next';

import { ApiError, type ErrorCode } from '@/lib/api/errors';

// Complete translation key of each error code (rule tech-react.md: never a key
// built by concatenation).
const ERROR_KEYS = {
  bad_request: 'errors.bad_request',
  invalid_cursor: 'errors.invalid_cursor',
  unauthenticated: 'errors.unauthenticated',
  forbidden: 'errors.forbidden',
  csrf_failed: 'errors.csrf_failed',
  not_found: 'errors.not_found',
  method_not_allowed: 'errors.method_not_allowed',
  payload_too_large: 'errors.payload_too_large',
  unsupported_media_type: 'errors.unsupported_media_type',
  validation_failed: 'errors.validation_failed',
  rate_limited: 'errors.rate_limited',
  internal_error: 'errors.internal_error',
  unavailable: 'errors.unavailable',
  network_error: 'errors.network_error',
} as const satisfies Record<ErrorCode | 'network_error', string>;

// Message to show for a failed request: the text of its stable error code
// (never a server detail), plus the request id that helps support.
export function describeError(t: TFunction, error: unknown): { message: string; detail?: string } {
  const code = error instanceof ApiError ? error.code : 'internal_error';
  const message = t(ERROR_KEYS[code], { ns: 'common' });
  if (error instanceof ApiError && error.requestId) {
    return { message, detail: t('requestId', { ns: 'common', id: error.requestId }) };
  }
  return { message };
}
