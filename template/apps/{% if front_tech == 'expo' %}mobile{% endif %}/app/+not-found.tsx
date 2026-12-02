import { Link, Stack } from 'expo-router';
import { useTranslation } from 'react-i18next';

import { EmptyState } from '@/ui/common/StateView';
import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';
import { Screen } from '@/ui/partials/Screen';

export default function NotFoundRoute() {
  const { t } = useTranslation();
  return (
    <Screen>
      <Stack.Screen options={{ title: t('notFound.title') }} />
      <EmptyState
        title={t('notFound.title')}
        action={
          <Link href="/" asChild>
            <Button variant="outline">
              <Text>{t('notFound.back')}</Text>
            </Button>
          </Link>
        }
      />
    </Screen>
  );
}
