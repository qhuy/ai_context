import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { useEffect, useState, useSyncExternalStore, type ReactNode } from 'react';

import { useSession } from '@/lib/auth/context';

import { ApiError } from './errors';

function createQueryClient(): QueryClient {
  return new QueryClient({
    defaultOptions: {
      queries: {
        staleTime: 30_000,
        // A refused request (4xx) is never retried; a network or server error is, twice.
        retry: (count, error) => !(error instanceof ApiError && error.status >= 400 && error.status < 500) && count < 2,
      },
    },
  });
}

// One cache per session: at every end of session it is emptied and replaced, so that
// an operation of a user, however late, cannot write in the cache of the next one.
export function SessionCache({ children }: { children: ReactNode }) {
  const session = useSession();
  const generation = useSyncExternalStore(
    session.subscribe,
    session.transport.generation,
    session.transport.generation,
  );
  return <Cache key={generation}>{children}</Cache>;
}

function Cache({ children }: { children: ReactNode }) {
  const [client] = useState(createQueryClient);
  useEffect(() => () => client.clear(), [client]);
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}
