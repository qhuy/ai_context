import { createContext, useContext, useSyncExternalStore, type ReactNode } from 'react';

import type { Session, SessionStatus } from './types';

const SessionContext = createContext<Session | null>(null);

export function SessionProvider({ session, children }: { session: Session; children: ReactNode }) {
  return <SessionContext.Provider value={session}>{children}</SessionContext.Provider>;
}

export function useSession(): Session {
  const session = useContext(SessionContext);
  if (!session) throw new Error('useSession must be used inside SessionProvider (app/_layout.tsx)');
  return session;
}

export function useSessionStatus(): SessionStatus {
  const session = useSession();
  return useSyncExternalStore(session.subscribe, session.getStatus, session.getStatus);
}

// True when the device could not erase the session of the previous user.
export function usePurgePending(): boolean {
  const session = useSession();
  return useSyncExternalStore(session.subscribePurge, session.purgePending, session.purgePending);
}
