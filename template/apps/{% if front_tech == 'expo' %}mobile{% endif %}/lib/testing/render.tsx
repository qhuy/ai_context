import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { render, type RenderResult } from '@testing-library/react-native';
import { colorScheme } from 'nativewind';
import type { ReactElement } from 'react';
import { I18nextProvider } from 'react-i18next';

import { accountTexts } from '@/features/account/i18n';
// example:begin
import { notesTexts } from '@/features/notes/i18n';
// example:end
import { ApiProvider, createApiClient, type AuthTransport } from '@/lib/api';
import { SessionProvider, useSessionStatus, type Session, type SessionStatus } from '@/lib/auth';
import { createGate, createStatus } from '@/lib/auth/types';
import { createI18n, type Language } from '@/lib/i18n';

import { createFakeBack, type FakeBack } from './fakeBack';

export const LANGUAGE_CASES: Language[] = ['fr', 'en'];
export const THEME_CASES = ['light', 'dark'] as const;

export interface FakeSession extends Session {
  signIn: jest.Mock;
  signOut: jest.Mock;
  purgePending: jest.Mock;
  retryPurge: jest.Mock;
  notifyPurge(): void;
  setStatus(status: SessionStatus): void;
  // Another user is now signed in.
  nextUser(): void;
}

export function createFakeSession(status: SessionStatus = 'signed-in'): FakeSession {
  const holder = createStatus(status);
  const gate = createGate();
  let generation = 0;
  const purgeListeners = new Set<() => void>();
  const transport: AuthTransport = {
    credentials: 'omit',
    authorize: async (request) => {
      gate.check(request);
      return request;
    },
    renew: async () => false,
    hold: gate.hold,
    track: gate.track,
    generation: () => generation,
  };
  return {
    transport,
    getStatus: holder.get,
    subscribe: holder.subscribe,
    restore: async () => undefined,
    signIn: jest.fn(async () => 'signed-in' as const),
    signOut: jest.fn(async () => holder.set('signed-out')),
    purgePending: jest.fn(() => false),
    retryPurge: jest.fn(async () => true),
    subscribePurge: (listener) => {
      purgeListeners.add(listener);
      return () => purgeListeners.delete(listener);
    },
    notifyPurge: () => purgeListeners.forEach((listener) => listener()),
    setStatus: holder.set,
    nextUser: () => {
      generation += 1;
    },
  };
}

export interface RenderOptions {
  back?: FakeBack;
  session?: FakeSession;
  language?: Language;
  theme?: (typeof THEME_CASES)[number];
  // Mounts the screen like the signed-in zone of app/_layout.tsx.
  guarded?: boolean;
}

function SignedIn({ children }: { children: ReactElement }) {
  return useSessionStatus() === 'signed-in' ? children : null;
}

export async function renderWithApp(
  ui: ReactElement,
  {
    back = createFakeBack(),
    session = createFakeSession(),
    language = 'en',
    theme = 'light',
    guarded = false,
  }: RenderOptions = {},
): Promise<RenderResult & { back: FakeBack; session: FakeSession; queryClient: QueryClient }> {
  colorScheme.set(theme);
  const queryClient = new QueryClient({
    defaultOptions: { queries: { retry: false, gcTime: Infinity }, mutations: { retry: false, gcTime: Infinity } },
  });
  const api = createApiClient({ baseUrl: 'https://api.test', transport: session.transport, fetch: back.fetch });
  const i18n = createI18n(
    {
      account: accountTexts,
      // example:begin
      notes: notesTexts,
      // example:end
    },
    language,
  );
  const result = await render(
    <I18nextProvider i18n={i18n}>
      <SessionProvider session={session}>
        <ApiProvider client={api}>
          <QueryClientProvider client={queryClient}>{guarded ? <SignedIn>{ui}</SignedIn> : ui}</QueryClientProvider>
        </ApiProvider>
      </SessionProvider>
    </I18nextProvider>,
  );
  return { ...result, back, session, queryClient };
}
