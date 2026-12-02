'use client';

import { useTranslation } from 'react-i18next';

import { Button } from '@/ui/primitives/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/ui/primitives/card';

import { useSignIn } from '../hooks/useAccount';

// Public zone: the only screen before sign-in. The sign-in itself happens on the
// back and at the identity provider; no password is ever typed into this app.
export function SignInView() {
  const { t } = useTranslation('account');
  const signIn = useSignIn();
  return (
    <div className="flex flex-1 items-center justify-center p-4">
      <Card className="w-full max-w-sm">
        <CardHeader>
          <CardTitle>
            <h1 className="font-heading text-2xl font-medium">{t('signIn.title')}</h1>
          </CardTitle>
          <CardDescription>{t('signIn.message')}</CardDescription>
        </CardHeader>
        <CardContent>
          <Button className="w-full" onClick={signIn}>
            {t('signIn.action')}
          </Button>
        </CardContent>
      </Card>
    </div>
  );
}
