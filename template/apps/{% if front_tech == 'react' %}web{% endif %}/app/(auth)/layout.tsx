'use client';

import { useRouter } from 'next/navigation';
import { useEffect, type ReactNode } from 'react';
import { useTranslation } from 'react-i18next';

import { SessionUnavailable } from '@/features/account/components/SessionUnavailable';
import { useAccountStatus } from '@/features/account/hooks/useAccount';
import { LoadingState } from '@/ui/common/StateView';
import { PageFrame } from '@/ui/partials/PageFrame';

// Public zone: shown to a visitor who is not signed in; a signed-in user goes home.
// A guard for comfort only: the back checks every request.
export default function PublicLayout({ children }: { children: ReactNode }) {
  const { t } = useTranslation();
  const status = useAccountStatus();
  const router = useRouter();
  useEffect(() => {
    if (status === 'signed-in') router.replace('/');
  }, [status, router]);
  return (
    <PageFrame brand={t('appName')}>
      {status === 'signed-out' ? (
        children
      ) : status === 'unavailable' ? (
        <SessionUnavailable />
      ) : (
        <LoadingState label={t('loading')} />
      )}
    </PageFrame>
  );
}
