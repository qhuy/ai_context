import type { TFunction } from 'i18next';

import { ApiError } from '@/lib/api/errors';

// Message to show for a failed request: the text of its stable error code
// (never a server detail), plus the request id that helps support.
export function describeError(t: TFunction, error: unknown): { message: string; detail?: string } {
  const code = error instanceof ApiError ? error.code : 'internal_error';
  const message = t(`errors.${code}`, { ns: 'common' });
  if (error instanceof ApiError && error.requestId) {
    return { message, detail: t('requestId', { ns: 'common', id: error.requestId }) };
  }
  return { message };
}
