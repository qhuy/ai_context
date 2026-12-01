'use client';

import { useState } from 'react';
import { useTranslation } from 'react-i18next';

import { describeError } from '@/lib/i18n/errors';
import { AsyncContent } from '@/ui/partials/AsyncContent';
import { Alert, AlertDescription, AlertTitle } from '@/ui/primitives/alert';
import { Button } from '@/ui/primitives/button';
import { Separator } from '@/ui/primitives/separator';

import { isRefusal, useDeleteAccount, useMe, useSignOut } from '../hooks/useAccount';

// Profile: only what the account needs (PRV-1), sign-out and account deletion.
export function ProfileView() {
  const { t, i18n } = useTranslation('account');
  const me = useMe();
  const signOut = useSignOut();
  const deleteAccount = useDeleteAccount();
  // One at a time: neither a sign-out during a deletion, nor the other way round.
  const busy = signOut.isPending || deleteAccount.isPending;
  const [confirming, setConfirming] = useState(false);
  const loadFailure = me.status === 'error' ? describeError(t, me.error) : undefined;
  // A refused deletion gives its reason and the support reference; an unknown result,
  // what to do next.
  const deleteFailure = deleteAccount.isError
    ? isRefusal(deleteAccount.error)
      ? describeError(t, deleteAccount.error)
      : { message: t('profile.deleteUnknown') }
    : undefined;
  // Out of the profile itself: whoever cannot read it must still be able to leave.
  return (
    <section aria-labelledby="profile-title" className="flex flex-col gap-4 p-4">
      <h1 id="profile-title" className="font-heading text-2xl font-medium">
        {t('profile.title')}
      </h1>
      <AsyncContent
        status={me.status}
        texts={{
          loading: t('loading', { ns: 'common' }),
          error: loadFailure ? `${t('profile.loadError')} ${loadFailure.message}` : '',
          ...(loadFailure?.detail ? { errorDetail: loadFailure.detail } : {}),
          retry: t('retry', { ns: 'common' }),
        }}
        onRetry={() => void me.refetch()}
      >
        <dl className="flex flex-col gap-3">
          <div className="flex flex-col gap-1">
            <dt className="text-sm text-muted-foreground">{t('profile.subject')}</dt>
            <dd className="break-all">{me.data?.subject}</dd>
          </div>
          <div className="flex flex-col gap-1">
            <dt className="text-sm text-muted-foreground">{t('profile.roles')}</dt>
            <dd>{me.data?.roles.length ? me.data.roles.join(', ') : t('profile.noRole')}</dd>
          </div>
        </dl>
        {me.data ? (
          <p className="text-sm text-muted-foreground">
            {t('profile.since', { date: new Date(me.data.createdAt).toLocaleDateString(i18n.language) })}
          </p>
        ) : null}
        <Separator />
        {confirming ? (
          <div className="flex flex-col items-start gap-2">
            <p className="text-destructive">{t('profile.deleteWarning')}</p>
            <div className="flex flex-wrap gap-2">
              <Button variant="destructive" onClick={() => deleteAccount.mutate()} disabled={busy}>
                {t('profile.confirmDelete')}
              </Button>
              <Button variant="ghost" onClick={() => setConfirming(false)}>
                {t('cancel', { ns: 'common' })}
              </Button>
            </div>
          </div>
        ) : (
          <Button variant="destructive" className="self-start" onClick={() => setConfirming(true)}>
            {t('profile.deleteAccount')}
          </Button>
        )}
        {deleteFailure ? (
          <Alert variant="destructive">
            <AlertTitle>{deleteFailure.message}</AlertTitle>
            {deleteFailure.detail ? <AlertDescription>{deleteFailure.detail}</AlertDescription> : null}
          </Alert>
        ) : null}
      </AsyncContent>
      <Separator />
      <div className="flex flex-col items-start gap-2">
        <Button variant="outline" onClick={() => signOut.mutate()} disabled={busy}>
          {t('profile.signOut')}
        </Button>
        {signOut.isError ? (
          <Alert variant="destructive">
            <AlertTitle>{t('profile.signOutFailed')}</AlertTitle>
          </Alert>
        ) : null}
      </div>
    </section>
  );
}
