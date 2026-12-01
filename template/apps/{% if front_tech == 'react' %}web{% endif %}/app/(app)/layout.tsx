'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useEffect, type ReactNode } from 'react';
import { useTranslation } from 'react-i18next';

import { SessionUnavailable } from '@/features/account/components/SessionUnavailable';
import { useAccountStatus } from '@/features/account/hooks/useAccount';
import { LoadingState } from '@/ui/common/StateView';
import { PageFrame } from '@/ui/partials/PageFrame';
import { Button } from '@/ui/primitives/button';

// Signed-in zone: a visitor without a session goes to the sign-in page. A guard for
// comfort only: the back checks every request.
export default function SignedInLayout({ children }: { children: ReactNode }) {
  const { t } = useTranslation(['common', 'account']);
  const status = useAccountStatus();
  const router = useRouter();
  useEffect(() => {
    if (status === 'signed-out') router.replace('/sign-in/');
  }, [status, router]);
  const signedIn = status === 'signed-in';
  return (
    <PageFrame
      brand={
        <Button asChild variant="ghost">
          <Link href="/">{t('appName')}</Link>
        </Button>
      }
      actions={
        signedIn ? (
          <Button asChild variant="ghost">
            <Link href="/profile/">{t('account:profile.title')}</Link>
          </Button>
        ) : null
      }
    >
      {signedIn ? children : status === 'unavailable' ? <SessionUnavailable /> : <LoadingState label={t('loading')} />}
    </PageFrame>
  );
}
