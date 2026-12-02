import '@/theme/global.css';

import { Stack } from 'expo-router';
import { ThemeProvider } from 'expo-router/react-navigation';
import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import { useColorScheme } from 'nativewind';
import { useEffect, useState } from 'react';
import { I18nextProvider } from 'react-i18next';

import { accountTexts } from '@/features/account/i18n';
// example:begin
import { notesTexts } from '@/features/notes/i18n';
// example:end
import { ApiProvider, createApiClient } from '@/lib/api';
import { SessionCache } from '@/lib/api/SessionCache';
import { createSession, SessionProvider, useSessionStatus } from '@/lib/auth';
import { readAppConfig } from '@/lib/config';
import { createI18n } from '@/lib/i18n';
import { NAV_THEME } from '@/theme';

void SplashScreen.preventAutoHideAsync();

// Single entry point (ARC-3): every dependency is built here, once, and handed
// down by providers; no module keeps a mutable global.
function createDependencies() {
  const config = readAppConfig();
  const session = createSession({ config });
  const api = createApiClient({ baseUrl: config.apiUrl, transport: session.transport });
  const i18n = createI18n({
    account: accountTexts,
    // example:begin
    notes: notesTexts,
    // example:end
  });
  return { session, api, i18n };
}

export default function RootLayout() {
  const [deps] = useState(createDependencies);
  useEffect(() => {
    void deps.session.restore();
  }, [deps]);
  return (
    <I18nextProvider i18n={deps.i18n}>
      <SessionProvider session={deps.session}>
        <ApiProvider client={deps.api}>
          <SessionCache>
            <Navigation />
          </SessionCache>
        </ApiProvider>
      </SessionProvider>
    </I18nextProvider>
  );
}

// Public zone (auth) and signed-in zone (app): a guard only for comfort, the
// back checks every request.
function Navigation() {
  const status = useSessionStatus();
  const { colorScheme } = useColorScheme();
  const scheme = colorScheme === 'dark' ? 'dark' : 'light';
  useEffect(() => {
    if (status !== 'restoring') void SplashScreen.hideAsync();
  }, [status]);
  if (status === 'restoring') return null;
  return (
    <ThemeProvider value={NAV_THEME[scheme]}>
      <StatusBar style={scheme === 'dark' ? 'light' : 'dark'} />
      <Stack screenOptions={{ headerShown: false }}>
        <Stack.Protected guard={status === 'signed-in'}>
          <Stack.Screen name="(app)" />
        </Stack.Protected>
        <Stack.Protected guard={status === 'signed-out'}>
          <Stack.Screen name="(auth)" />
        </Stack.Protected>
      </Stack>
    </ThemeProvider>
  );
}
