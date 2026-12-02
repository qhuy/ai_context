'use client';

import { useTranslation } from 'react-i18next';

import { ErrorState } from '@/ui/common/StateView';

import { useRestoreSession } from '../hooks/useAccount';

// The first reading of the session failed: the visitor is neither signed in nor signed
// out. Shown by the layouts of app/ instead of their zone, with a new attempt.
export function SessionUnavailable() {
  const { t } = useTranslation('account');
  const restore = useRestoreSession();
  return <ErrorState message={t('session.unavailable')} retryLabel={t('retry', { ns: 'common' })} onRetry={restore} />;
}
