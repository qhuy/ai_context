'use client';

import { useEffect, useState, type ReactNode } from 'react';
import { I18nextProvider } from 'react-i18next';

import { accountTexts } from '@/features/account/i18n';
// example:begin
import { notesTexts } from '@/features/notes/i18n';
// example:end
import { ApiProvider, createApiClient } from '@/lib/api';
import { SessionCache } from '@/lib/api/SessionCache';
import { createSession, SessionProvider } from '@/lib/auth';
import { readAppConfig } from '@/lib/config';
import { browserLanguage, createI18n } from '@/lib/i18n';

// Single entry point (ARC-3): every dependency is built here, once, and handed
// down by providers; no module keeps a mutable global. The configuration is read
// here too, so a wrong PUBLIC_BASE_URL stops the build of the pages.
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

export function AppProviders({ children }: { children: ReactNode }) {
  const [deps] = useState(createDependencies);
  useEffect(() => {
    void deps.session.restore();
  }, [deps]);
  // The pages are built in English: the language of the browser applies on start,
  // and the document says which one it is (WCAG 3.1.1).
  useEffect(() => {
    const onChange = (language: string) => {
      document.documentElement.lang = language;
      document.title = deps.i18n.t('appName');
    };
    deps.i18n.on('languageChanged', onChange);
    void deps.i18n.changeLanguage(browserLanguage());
    return () => deps.i18n.off('languageChanged', onChange);
  }, [deps]);
  return (
    <I18nextProvider i18n={deps.i18n}>
      <SessionProvider session={deps.session}>
        <ApiProvider client={deps.api}>
          <SessionCache>{children}</SessionCache>
        </ApiProvider>
      </SessionProvider>
    </I18nextProvider>
  );
}
