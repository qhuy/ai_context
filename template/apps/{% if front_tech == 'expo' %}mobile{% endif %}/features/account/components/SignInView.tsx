import { View } from 'react-native';
import { useTranslation } from 'react-i18next';

import { usePurgePending } from '@/lib/auth/context';
import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';

import { useRetryPurge, useSignIn } from '../hooks/useAccount';

// Public zone: the only screen before sign-in. The sign-in itself happens in the
// system browser (mobile) or on the back (web).
export function SignInView() {
  const { t } = useTranslation('account');
  const signIn = useSignIn();
  const purgePending = usePurgePending();
  const retryPurge = useRetryPurge();
  return (
    <View className="flex-1 items-center justify-center gap-4 p-6">
      <Text variant="h1" role="heading">
        {t('signIn.title')}
      </Text>
      <Text className="text-muted-foreground text-center">{t('signIn.message')}</Text>
      <Button onPress={() => signIn.mutate()} disabled={signIn.isPending} accessibilityLabel={t('signIn.action')}>
        <Text>{t('signIn.action')}</Text>
      </Button>
      {purgePending ? (
        <View className="items-center gap-2">
          <Text className="text-destructive text-center" role="alert">
            {t('signIn.purgePending')}
          </Text>
          <Button variant="outline" onPress={() => retryPurge.mutate()} disabled={retryPurge.isPending}>
            <Text>{t('signIn.purgeRetry')}</Text>
          </Button>
        </View>
      ) : null}
      {signIn.isError ? (
        <Text className="text-destructive" role="alert">
          {t('signIn.failed')}
        </Text>
      ) : null}
      {signIn.data === 'cancelled' ? <Text className="text-muted-foreground">{t('signIn.cancelled')}</Text> : null}
    </View>
  );
}
