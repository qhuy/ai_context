'use client';

import Link from 'next/link';
import { useTranslation } from 'react-i18next';

import { EmptyState } from '@/ui/common/StateView';
import { PageFrame } from '@/ui/partials/PageFrame';
import { Button } from '@/ui/primitives/button';

export default function NotFound() {
  const { t } = useTranslation();
  return (
    <PageFrame brand={t('appName')}>
      <h1 className="sr-only">{t('notFound.title')}</h1>
      <EmptyState
        title={t('notFound.title')}
        action={
          <Button asChild>
            <Link href="/">{t('notFound.back')}</Link>
          </Button>
        }
      />
    </PageFrame>
  );
}
