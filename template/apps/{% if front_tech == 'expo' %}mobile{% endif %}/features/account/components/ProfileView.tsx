import { useState } from 'react';
import { ScrollView, View } from 'react-native';
import { useTranslation } from 'react-i18next';

import { describeError } from '@/lib/i18n/errors';
import { AsyncContent } from '@/ui/partials/AsyncContent';
import { Button } from '@/ui/primitives/button';
import { Separator } from '@/ui/primitives/separator';
import { Text } from '@/ui/primitives/text';

import { isRefusal, useDeleteAccount, useMe, useSignOut } from '../hooks/useAccount';

// Profile: only what the account needs (PRV-1), sign-out and account deletion
// from inside the app (store rules).
export function ProfileView() {
  const { t, i18n } = useTranslation('account');
  const me = useMe();
  const signOut = useSignOut();
  const deleteAccount = useDeleteAccount();
  // One at a time: neither a sign-out during a deletion, nor the other way round.
  const busy = signOut.isPending || deleteAccount.isPending;
  const [confirming, setConfirming] = useState(false);
  const loadFailure = me.status === 'error' ? describeError(t, me.error) : undefined;
  // Out of the profile itself: whoever cannot read it must still be able to leave.
  return (
    <View className="flex-1">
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
        <ScrollView contentContainerClassName="gap-4 p-4">
          <View className="gap-1">
            <Text className="text-muted-foreground text-sm">{t('profile.subject')}</Text>
            <Text selectable>{me.data?.subject}</Text>
          </View>
          <View className="gap-1">
            <Text className="text-muted-foreground text-sm">{t('profile.roles')}</Text>
            <Text>{me.data?.roles.length ? me.data.roles.join(', ') : t('profile.noRole')}</Text>
          </View>
          {me.data ? (
            <Text className="text-muted-foreground text-sm">
              {t('profile.since', { date: new Date(me.data.createdAt).toLocaleDateString(i18n.language) })}
            </Text>
          ) : null}
          <Separator />
          {confirming ? (
            <View className="gap-2">
              <Text className="text-destructive">{t('profile.deleteWarning')}</Text>
              <Button variant="destructive" onPress={() => deleteAccount.mutate()} disabled={busy}>
                <Text>{t('profile.confirmDelete')}</Text>
              </Button>
              <Button variant="ghost" onPress={() => setConfirming(false)}>
                <Text>{t('cancel', { ns: 'common' })}</Text>
              </Button>
            </View>
          ) : (
            <Button variant="destructive" onPress={() => setConfirming(true)}>
              <Text>{t('profile.deleteAccount')}</Text>
            </Button>
          )}
          {deleteAccount.isError ? (
            <Text className="text-destructive" role="alert">
              {isRefusal(deleteAccount.error)
                ? describeError(t, deleteAccount.error).message
                : t('profile.deleteUnknown')}
            </Text>
          ) : null}
        </ScrollView>
      </AsyncContent>
      <View className="gap-2 p-4">
        <Button variant="outline" onPress={() => signOut.mutate()} disabled={busy}>
          <Text>{t('profile.signOut')}</Text>
        </Button>
        {signOut.isError ? (
          <Text className="text-destructive" role="alert">
            {t('profile.signOutFailed')}
          </Text>
        ) : null}
      </View>
    </View>
  );
}
