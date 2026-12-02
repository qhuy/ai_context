import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { render, type RenderResult } from '@testing-library/react';
import type { ReactElement } from 'react';
import { I18nextProvider } from 'react-i18next';
import type { Mock } from 'vitest';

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
// The colour scheme of the system: theme/global.css switches its tokens with
// prefers-color-scheme; the tests render each screen under both.
export const THEME_CASES = ['light', 'dark'] as const;
export type Theme = (typeof THEME_CASES)[number];

export interface FakeSession extends Session {
  signIn: Mock<() => void>;
  signOut: Mock<() => Promise<void>>;
  setStatus(status: SessionStatus): void;
  // Another user is now signed in.
  nextUser(): void;
}

export function createFakeSession(status: SessionStatus = 'signed-in'): FakeSession {
  const holder = createStatus(status);
  const gate = createGate();
  let generation = 0;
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
    signIn: vi.fn(() => undefined),
    signOut: vi.fn(async () => holder.set('signed-out')),
    setStatus: holder.set,
    nextUser: () => {
      generation += 1;
    },
  };
}

// The system colour scheme seen by the page (matchMedia, absent from jsdom), as a
// browser reports it.
export function emulateColourScheme(theme: Theme) {
  Object.defineProperty(window, 'matchMedia', {
    configurable: true,
    value: (query: string) =>
      ({
        matches: query.includes('prefers-color-scheme: dark') ? theme === 'dark' : false,
        media: query,
        onchange: null,
        addEventListener: () => undefined,
        removeEventListener: () => undefined,
        addListener: () => undefined,
        removeListener: () => undefined,
        dispatchEvent: () => false,
      }) as MediaQueryList,
  });
  document.documentElement.style.colorScheme = theme;
}

export interface RenderOptions {
  back?: FakeBack;
  session?: FakeSession;
  language?: Language;
  theme?: Theme;
  // Mounts the screen like the signed-in zone of app/(app)/layout.tsx.
  guarded?: boolean;
}

function SignedIn({ children }: { children: ReactElement }) {
  return useSessionStatus() === 'signed-in' ? children : null;
}

export function renderWithApp(
  ui: ReactElement,
  {
    back = createFakeBack(),
    session = createFakeSession(),
    language = 'en',
    theme = 'light',
    guarded = false,
  }: RenderOptions = {},
): RenderResult & { back: FakeBack; session: FakeSession; queryClient: QueryClient } {
  emulateColourScheme(theme);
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
  const result = render(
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

export { press, type } from './events';
