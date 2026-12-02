import { Link, Stack, useRouter } from 'expo-router';
import { useTranslation } from 'react-i18next';

import { BackButton } from '@/ui/common/BackButton';
import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';

export default function SignedInLayout() {
  const { t } = useTranslation(['account', 'notes']);
  const router = useRouter();
  return (
    <Stack
      screenOptions={{
        headerBackVisible: false,
        headerLeft: ({ canGoBack }) =>
          canGoBack ? <BackButton label={t('common:back')} onPress={() => router.back()} /> : null,
      }}
    >
      <Stack.Screen
        name="index"
        options={{
          // example:begin
          title: t('notes:title'),
          // example:end
          headerRight: () => (
            <Link href="/profile" asChild>
              <Button variant="ghost" accessibilityLabel={t('account:profile.title')}>
                <Text>{t('account:profile.title')}</Text>
              </Button>
            </Link>
          ),
        }}
      />
      <Stack.Screen name="profile" options={{ title: t('account:profile.title') }} />
      {/* example:begin */}
      <Stack.Screen name="notes/new" options={{ title: t('notes:new') }} />
      <Stack.Screen name="notes/[id]" options={{ title: t('notes:edit') }} />
      {/* example:end */}
    </Stack>
  );
}
