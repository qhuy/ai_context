import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';

import { useApi } from '@/lib/api/context';
import { ApiError } from '@/lib/api/errors';
import { useSession, useSessionStatus } from '@/lib/auth/context';
import type { SessionStatus } from '@/lib/auth/types';

import { deleteMe, getMe } from '../api';

// Query key (rule tech-react.md): the absolute HTTP path.
export const meKey = ['/v1/me'] as const;

export function useMe() {
  const api = useApi();
  return useQuery({ queryKey: meKey, queryFn: () => getMe(api) });
}

// The sign-in leaves the page for the back (GET /auth/login), then the identity provider.
export function useSignIn(): () => void {
  const session = useSession();
  return () => session.signIn();
}

// Reads the session again after a failed first reading (status `unavailable`).
export function useRestoreSession(): () => void {
  const session = useSession();
  return () => void session.restore();
}

// Sign-out by the session, then every cached user datum is dropped; a sign-out
// that failed leaves the user signed in, and the screen says so.
export function useSignOut() {
  const session = useSession();
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async () => {
      await queryClient.cancelQueries();
      await session.signOut();
    },
    onSuccess: () => queryClient.clear(),
  });
}

// The deletion did not take place: refused by the back, or not sent at all (status 0
// before the request is let through, see AuthTransport.hold).
export class DeletionNotSent extends ApiError {}

export function isRefusal(error: unknown): boolean {
  return error instanceof DeletionNotSent || (error instanceof ApiError && error.status >= 400 && error.status < 500);
}

// DELETE /v1/me, then sign-out and purge of everything kept in the page. From
// the deletion to the end of the session every other request is held, and those
// already sent have ended: the back
// registers an account again at any request of a session still open (PRV-1).
export function useDeleteAccount() {
  const api = useApi();
  const session = useSession();
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async () => {
      // Confirmed by this user: nothing of it applies to another session.
      const confirmed = session.transport.generation();
      const same = () => session.transport.generation() === confirmed;
      await queryClient.cancelQueries();
      const release = await session.transport.hold().catch(() => {
        throw new DeletionNotSent(0, 'network_error', undefined);
      });
      if (!same()) {
        release();
        throw ApiError.sessionEnded();
      }
      try {
        await deleteMe(api);
      } catch (error) {
        // Refused: the account is still there. Anything else (failure, no answer) says
        // nothing of it: the session ends without reading anything again.
        if (isRefusal(error)) {
          release();
          throw error;
        }
        await session.signOut();
        throw error;
      }
      // The client delivers nothing of another session: still this one.
      await session.signOut();
    },
    onSuccess: () => queryClient.clear(),
  });
}

// Where the visitor stands (restoring, signed out, signed in): the layouts of app/
// show the public or the signed-in zone with it, for comfort only; the back checks
// every request.
export function useAccountStatus(): SessionStatus {
  return useSessionStatus();
}
